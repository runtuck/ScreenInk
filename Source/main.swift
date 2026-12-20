// ScreenInk: menu bar app. Press the global shortcut, drag one arrow or box
// on a transparent overlay; drawings stay until the next click anywhere.

import AppKit
import Carbon
import ServiceManagement

let repoURL = URL(string: "https://github.com/runtuck/ScreenInk")!

// MARK: - Settings (UserDefaults, validated on load)

enum Prefs {
    private static let d = UserDefaults.standard

    static var colorIndex: Int {
        get { Logic.colorIndex(fromStored: d.object(forKey: "colorIndex")) }
        set { d.set(newValue, forKey: "colorIndex") }
    }

    static var width: CGFloat {
        get { Logic.width(fromStored: d.object(forKey: "lineWidth")) }
        set { d.set(Double(newValue), forKey: "lineWidth") }
    }
}

struct Shortcut {
    var keyCode: UInt32
    var modifiers: UInt32   // Carbon modifier mask
    var display: String

    static let fallback = Shortcut(keyCode: UInt32(kVK_ANSI_D),
                                   modifiers: UInt32(controlKey | optionKey | shiftKey),
                                   display: "⌃⌥⇧D")

    static func load() -> Shortcut {
        let d = UserDefaults.standard
        let keyCode = d.object(forKey: "shortcutKeyCode") as? Int
        let modifiers = d.object(forKey: "shortcutModifiers") as? Int
        let display = d.string(forKey: "shortcutDisplay")
        guard Logic.isValidStored(keyCode: keyCode, modifiers: modifiers, display: display),
              let keyCode, let modifiers, let display else { return fallback }
        return Shortcut(keyCode: UInt32(keyCode), modifiers: UInt32(modifiers), display: display)
    }

    func save() {
        let d = UserDefaults.standard
        d.set(Int(keyCode), forKey: "shortcutKeyCode")
        d.set(Int(modifiers), forKey: "shortcutModifiers")
        d.set(display, forKey: "shortcutDisplay")
    }

    static func from(event e: NSEvent) -> Result<Shortcut, Logic.ShortcutProblem> {
        let f = e.modifierFlags
        var mods: UInt32 = 0
        if f.contains(.control) { mods |= UInt32(controlKey) }
        if f.contains(.option) { mods |= UInt32(optionKey) }
        if f.contains(.shift) { mods |= UInt32(shiftKey) }
        if f.contains(.command) { mods |= UInt32(cmdKey) }
        let keyCode = UInt32(e.keyCode)
        if let problem = Logic.problem(keyCode: keyCode, modifiers: mods) { return .failure(problem) }
        let key = Logic.keyName(keyCode: keyCode, unmodifiedCharacters: e.characters(byApplyingModifiers: []))
        return .success(Shortcut(keyCode: keyCode, modifiers: mods, display: Logic.modifierSymbols(mods) + key))
    }
}

// MARK: - Global hotkey (Carbon, no Accessibility permission needed)

final class HotKey {
    static let signature: OSType = 0x494E_4B31 // "INK1"
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: () -> Void

    var isRegistered: Bool { ref != nil && handler != nil }

    init(action: @escaping () -> Void) {
        self.action = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            let err = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                        EventParamType(typeEventHotKeyID), nil,
                                        MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard err == noErr, id.signature == HotKey.signature else { return OSStatus(eventNotHandledErr) }
            let me = Unmanaged<HotKey>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async { me.action() }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
        if status != noErr { handler = nil }
    }

    deinit {
        unregister()
        if let handler { RemoveEventHandler(handler) }
    }

    @discardableResult
    func register(_ s: Shortcut) -> Bool {
        unregister()
        let id = EventHotKeyID(signature: HotKey.signature, id: 1)
        var newRef: EventHotKeyRef?
        guard RegisterEventHotKey(s.keyCode, s.modifiers, id, GetApplicationEventTarget(), 0, &newRef) == noErr,
              newRef != nil else { return false }
        ref = newRef
        return true
    }

    func unregister() {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
    }
}

// MARK: - Overlay

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}

final class OverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class OverlayController: CanvasController {
    var tool: Tool = .arrow
    var colorIndex = Prefs.colorIndex
    var width = Prefs.width

    private struct Layer {
        let displayID: CGDirectDisplayID
        let window: OverlayWindow
        let canvas: Canvas
    }

    private var layers: [Layer] = []
    private var history: [Canvas] = []   // which canvas got each shape, for undo across screens
    private var keyCanvas: Canvas?
    private var hintTimer: Timer?
    private var clickMonitors: [Any] = []
    private var previousApp: NSRunningApplication?
    private(set) var isDrawing = false
    private var screenObserver: NSObjectProtocol?

    var isShowing: Bool { !layers.isEmpty }

    init() {
        // A display was added, removed or rearranged: the overlay windows no longer match the screens.
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.teardown() }
    }

    deinit {
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
    }

    // Shortcut pressed: overlay takes the mouse for one shape.
    // 1st press = arrow, 2nd = box, 3rd = cancel.
    func begin() {
        if isDrawing {
            if tool == .arrow {
                tool = .box
                flashHint()
                debugSnapshot("box")
            } else {
                // Third press cancels the shape being drawn; earlier shapes stay until the next click.
                layers.forEach { $0.canvas.current = nil }
                end()
            }
            return
        }
        isDrawing = true
        tool = .arrow
        removeClickMonitors()

        if layers.isEmpty { createWindows() }
        for l in layers {
            l.window.ignoresMouseEvents = false
            l.canvas.interactive = true
            l.window.orderFrontRegardless()
        }

        if let front = NSWorkspace.shared.frontmostApplication, front != NSRunningApplication.current {
            previousApp = front
        }
        // Menu-bar-only while drawing, even if the About window is open, so activating
        // ScreenInk never pulls you off a full-screen app's Space (see Windows.swift).
        if NSApp.activationPolicy() != .accessory { NSApp.setActivationPolicy(.accessory) }
        NSApp.activate(ignoringOtherApps: true)

        // Keyboard focus and the hint go to the screen under the mouse.
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
        if let layer = layers.first(where: { $0.displayID == screen?.displayID }) ?? layers.first {
            layer.window.makeKey()
            layer.window.makeFirstResponder(layer.canvas)
            keyCanvas = layer.canvas
        }
        flashHint()
        debugSnapshot(tool == .arrow ? "begin" : "box")
    }

    // Shape finished: drawings stay, overlay goes click-through.
    // The next click anywhere clears them.
    func end(refocus: Bool = true) {
        guard isDrawing else { return }
        isDrawing = false
        layers.forEach { $0.canvas.commitCurrent() }
        hintTimer?.invalidate()
        setHint(false)

        if layers.allSatisfy({ $0.canvas.shapes.isEmpty }) {
            teardown()
        } else {
            for l in layers {
                l.window.ignoresMouseEvents = true
                l.canvas.interactive = false
            }
            // Clicks in other apps, and in ScreenInk's own menu bar icon, both clear the drawings.
            let kinds: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
            if let m = NSEvent.addGlobalMonitorForEvents(matching: kinds, handler: { [weak self] _ in self?.teardown() }) {
                clickMonitors.append(m)
            }
            if let m = NSEvent.addLocalMonitorForEvents(matching: kinds, handler: { [weak self] e in
                self?.teardown()
                return e
            }) {
                clickMonitors.append(m)
            }
        }
        if refocus { restoreFocus() } else { previousApp = nil }
        debugSnapshot("end")
    }

    /// Removes the overlay and every drawing. Cancelling while drawing gives focus back.
    func teardown() {
        let wasDrawing = isDrawing
        isDrawing = false
        removeClickMonitors()
        hintTimer?.invalidate()
        hintTimer = nil
        let old = layers
        layers.removeAll()
        history.removeAll()
        keyCanvas = nil
        old.forEach { $0.window.orderOut(nil) }
        // Let the windows go after the current event finishes (teardown can run from inside their keyDown).
        DispatchQueue.main.async { _ = old }
        if wasDrawing { restoreFocus() }
        debugSnapshot("teardown")
    }

    private func restoreFocus() {
        // If that app has quit, step aside so the next app in line gets the keyboard.
        if let app = previousApp, !app.activate() { NSApp.hide(nil) }
        previousApp = nil
    }

    private func removeClickMonitors() {
        clickMonitors.forEach { NSEvent.removeMonitor($0) }
        clickMonitors.removeAll()
    }

    private func createWindows() {
        for screen in NSScreen.screens {
            guard let id = screen.displayID else { continue }
            let w = OverlayWindow(contentRect: screen.frame, styleMask: .borderless,
                                  backing: .buffered, defer: false)
            w.setFrame(screen.frame, display: false)
            w.isOpaque = false
            w.backgroundColor = .clear
            w.hasShadow = false
            w.level = .screenSaver
            w.ignoresMouseEvents = false
            w.isReleasedWhenClosed = false
            w.animationBehavior = .none
            // The overlay is the one window that DOES go over full-screen apps: that is the
            // point of ScreenInk. Every other window is a normal desktop window (Windows.swift).
            w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

            let canvas = Canvas(frame: NSRect(origin: .zero, size: screen.frame.size), controller: self)
            w.contentView = canvas
            layers.append(Layer(displayID: id, window: w, canvas: canvas))
            w.orderFrontRegardless()
        }
    }

    func didAdd(on canvas: Canvas) { history.append(canvas) }

    func shapeFinished() { end() }

    func handleKey(_ e: NSEvent) {
        if e.keyCode == UInt16(kVK_Escape) { teardown(); return }
        let chars = e.charactersIgnoringModifiers?.lowercased() ?? ""

        if e.modifierFlags.contains(.command) {
            if chars == "z" { undo() }
            return
        }

        switch chars {
        case "a": tool = .arrow
        case "b", "r": tool = .box
        case "c": clear()
        case "[": width = Logic.adjustedWidth(width, by: -1); Prefs.width = width
        case "]": width = Logic.adjustedWidth(width, by: 1); Prefs.width = width
        case "1", "2", "3", "4", "5", "6": colorIndex = Int(chars)! - 1; Prefs.colorIndex = colorIndex
        default: return
        }
        flashHint()
        debugSnapshot("key-\(chars)")
    }

#if SNAPSHOT
    // Test builds only (swiftc -D SNAPSHOT): log state and write each overlay to a PNG.
    private var snapCount = 0
    func debugSnapshot(_ label: String) {
        snapCount += 1
        let n = snapCount
        let front = NSWorkspace.shared.frontmostApplication?.localizedName ?? "?"
        print("[snap \(n)] \(label) drawing=\(isDrawing) layers=\(layers.count) tool=\(tool.rawValue) color=\(colorIndex) "
              + "width=\(Int(width)) shapes=\(layers.map { $0.canvas.shapes.count }) monitors=\(clickMonitors.count) "
              + "active=\(NSApp.isActive) front=\(front) hint=\(layers.map { $0.canvas.showsHint })")
        fflush(stdout)
        guard let dir = ProcessInfo.processInfo.environment["SCREENINK_SNAPSHOT_DIR"] else { return }
        for l in layers {
            l.canvas.display()
            guard let rep = l.canvas.bitmapImageRepForCachingDisplay(in: l.canvas.bounds) else { continue }
            l.canvas.cacheDisplay(in: l.canvas.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?
                .write(to: URL(fileURLWithPath: "\(dir)/\(n)-\(label)-d\(l.displayID).png"))
        }
    }
#else
    @inline(__always) func debugSnapshot(_ label: String) {}
#endif

    private func undo() {
        guard let canvas = history.popLast(), !canvas.shapes.isEmpty else { return }
        canvas.shapes.removeLast()
        canvas.needsDisplay = true
        debugSnapshot("undo")
    }

    private func clear() {
        layers.forEach { $0.canvas.shapes.removeAll(); $0.canvas.needsDisplay = true }
        history.removeAll()
    }

    private func flashHint() {
        hintTimer?.invalidate()
        setHint(true)
        hintTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: false) { [weak self] _ in
            self?.setHint(false)
        }
    }

    private func setHint(_ on: Bool) {
        for l in layers {
            l.canvas.showsHint = on && l.canvas === keyCanvas
            l.canvas.needsDisplay = true
        }
    }
}

// MARK: - Shortcut recorder

final class RecorderView: NSView {
    var onKey: ((NSEvent) -> Void)?

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with e: NSEvent) { onKey?(e) }

    override func performKeyEquivalent(with e: NSEvent) -> Bool {
        guard e.modifierFlags.contains(.command) else { return super.performKeyEquivalent(with: e) }
        onKey?(e)
        return true
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let overlay = OverlayController()
    private var hotKey: HotKey!
    private var shortcut = Shortcut.load()
    private var recorderPanel: NSPanel?
    private var statusLine: NSMenuItem!
    private var loginItem: NSMenuItem!
    private let colorRow = StyleRows.colorRow(colors: palette)
    private let widthRow = StyleRows.widthRow()
    private let updater = Updater()
    private var welcome: WelcomeWindow?
    private var updateItem: NSMenuItem!
    private var checkItem: NSMenuItem!
    private var autoItem: NSMenuItem!
    private var updateStatusItem: NSMenuItem!

    func applicationDidFinishLaunching(_ n: Notification) {
        hotKey = HotKey { [weak self] in self?.overlay.begin() }
        if !hotKey.register(shortcut) {
            shortcut = .fallback
            hotKey.register(shortcut)
        }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "arrow.up.right.square", accessibilityDescription: "ScreenInk")
            button.toolTip = "ScreenInk"
        }

        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        updateItem = item("Update Available", #selector(offerUpdate))
        updateItem.isHidden = true
        menu.addItem(updateItem)
        statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        statusLine.isEnabled = false
        menu.addItem(statusLine)
        menu.addItem(.separator())
        for item in StyleRows.menuItems(colorRow: colorRow, widthRow: widthRow) { menu.addItem(item) }
        colorRow.onPick = { [weak self] i in self?.setColor(i) }
        widthRow.onPick = { [weak self] i in self?.setWidth(Logic.widthPresets[i]) }
        menu.addItem(.separator())
        menu.addItem(item("Change Shortcut…", #selector(changeShortcut)))
        menu.addItem(.separator())
        loginItem = item("Open at Login", #selector(toggleOpenAtLogin))
        menu.addItem(loginItem)
        menu.addItem(.separator())
        checkItem = item("Check for Updates…", #selector(checkForUpdates))
        menu.addItem(checkItem)
        autoItem = item("Check for Updates Automatically (Once a Day)", #selector(toggleAutoUpdates))
        menu.addItem(autoItem)
        updateStatusItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        updateStatusItem.isEnabled = false
        menu.addItem(updateStatusItem)
        menu.addItem(.separator())
        menu.addItem(item("How to Use ScreenInk…", #selector(showWelcome)))
        menu.addItem(item("About ScreenInk", #selector(showAbout)))
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit ScreenInk", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
        statusItem.menu = menu
        installMainMenu()
        Windows.startWatching()
        updater.onChange = { [weak self] in self?.refreshMenu() }
        refreshMenu()
        let d = UserDefaults.standard
        let firstRun = Logic.shouldShowWelcome(alreadyShown: d.bool(forKey: "welcomeShown"),
                                               storedKeys: Set(d.dictionaryRepresentation().keys))
        d.set(true, forKey: "welcomeShown")
        updater.start()
        if firstRun { showWelcome() }
        #if SNAPSHOT
        print("[launch] shortcut=\(shortcut.display) registered=\(hotKey.isRegistered) menu=\(statusLine.title)")
        fflush(stdout)
        #endif
    }

    // Never shown (no Dock icon), but gives the About and Shortcut windows ⌘W and ⌘Q.
    private func installMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(item("About ScreenInk", #selector(showAbout)))
        appMenu.addItem(NSMenuItem(title: "Quit ScreenInk", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appItem.submenu = appMenu
        main.addItem(appItem)
        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        windowItem.submenu = windowMenu
        main.addItem(windowItem)
        NSApp.mainMenu = main
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
        i.target = self
        return i
    }

    private func refreshMenu() {
        rebuildStyleMenus()
        statusLine.title = hotKey.isRegistered
            ? "\(shortcut.display) once = arrow, twice = box"
            : "Shortcut unavailable, choose another"
        // Open at Login reflects ScreenInk's own login item (SMAppService). Waiting for approval in
        // System Settings shows as a dash. A login item added by hand in System Settings is a
        // separate, older kind that apps can't see without asking for extra permissions; the
        // README explains how to remove it.
        switch SMAppService.mainApp.status {
        case .enabled:
            loginItem.state = .on
            loginItem.title = "Open at Login"
            loginItem.toolTip = nil
        case .requiresApproval:
            loginItem.state = .mixed
            loginItem.title = "Open at Login (Needs Approval in System Settings)"
            loginItem.toolTip = "Turn ScreenInk on in System Settings > General > Login Items."
        default:
            loginItem.state = .off
            loginItem.title = "Open at Login"
            loginItem.toolTip = nil
        }

        let busy = updater.isChecking || updater.isInstalling
        if let r = updater.available {
            updateItem.title = "Update Available: \(r.version)…"
            // Bold so it stands out at the top of the menu.
            updateItem.attributedTitle = NSAttributedString(string: updateItem.title,
                                                            attributes: [.font: NSFont.boldSystemFont(ofSize: NSFont.systemFontSize)])
            updateItem.isHidden = false
            updateItem.isEnabled = !busy
        } else {
            updateItem.isHidden = true
        }
        checkItem.isEnabled = !busy
        autoItem.state = updater.auto ? .on : .off
        updateStatusItem.title = updater.statusText
        // Tint the menu bar icon while an update is waiting, like Desk Deck.
        statusItem.button?.contentTintColor = updater.available == nil ? nil : inkRed
    }

    // MARK: Color and thickness

    private func rebuildStyleMenus() {
        colorRow.selected = overlay.colorIndex
        widthRow.selected = Logic.widthPresetIndex(overlay.width)
        widthRow.trailingNote = widthRow.selected == nil ? "\(Int(overlay.width)) pt" : nil
    }

    private func setColor(_ i: Int) {
        guard Logic.colorNames.indices.contains(i) else { return }
        overlay.colorIndex = i
        Prefs.colorIndex = i
        rebuildStyleMenus()
    }

    private func setWidth(_ w: CGFloat) {
        let w = Logic.width(fromStored: Double(w))
        overlay.width = w
        Prefs.width = w
        rebuildStyleMenus()
    }

    // MARK: Updates

    @objc private func toggleAutoUpdates() {
        updater.auto.toggle()
    }

    @objc private func checkForUpdates() {
        updater.check { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let r?):
                self.confirmUpdate(r)
            case .success(nil):
                self.alert("ScreenInk is up to date", "You have version \(self.updater.current?.description ?? "?"), the latest.")
            case .failure(let f):
                self.alert("Couldn't check for updates", f.message)
            }
        }
    }

    @objc private func offerUpdate() {
        if let r = updater.available { confirmUpdate(r) }
    }

    private func confirmUpdate(_ r: Release) {
        let a = NSAlert()
        a.messageText = "Update ScreenInk to \(r.version)?"
        let inPlace = updater.canInstallInPlace
        if inPlace {
            a.informativeText = "ScreenInk downloads version \(r.version) from GitHub, checks it against the release checksum, replaces this copy and reopens. You have \(updater.current?.description ?? "an older version")."
            a.addButton(withTitle: "Update")
        } else {
            a.informativeText = "ScreenInk can't replace itself where it is now. Download version \(r.version) from GitHub and drag it into your Applications folder."
            a.addButton(withTitle: "Download")
        }
        a.addButton(withTitle: "What's New")
        a.addButton(withTitle: "Cancel")
        switch Windows.run(a) {
        case .alertFirstButtonReturn:
            if inPlace {
                updater.install(r) { [weak self] why in
                    self?.updateFailed(why, r)
                }
            } else {
                NSWorkspace.shared.open(r.pageURL)
            }
        case .alertSecondButtonReturn:
            NSWorkspace.shared.open(r.pageURL)
        default:
            break
        }
    }

    private func updateFailed(_ why: String, _ r: Release) {
        let a = NSAlert()
        a.messageText = "Couldn't update ScreenInk"
        a.informativeText = "\(why)\n\nNothing was changed. You can download the update from GitHub instead."
        a.addButton(withTitle: "Open Release Page")
        a.addButton(withTitle: "Cancel")
        if Windows.run(a) == .alertFirstButtonReturn { NSWorkspace.shared.open(r.pageURL) }
    }

    // Opening the menu clears any drawings still on screen.
    func menuWillOpen(_ menu: NSMenu) {
        overlay.teardown()
        refreshMenu()
    }

    // Switched to another app mid-drawing (for example with ⌘Tab): stop taking the mouse.
    func applicationDidResignActive(_ n: Notification) {
        if overlay.isDrawing { overlay.end(refocus: false) }
        recorderPanel?.close()
    }

    // MARK: Open at Login

    @objc private func toggleOpenAtLogin() {
        let service = SMAppService.mainApp
        if service.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
            return
        }
        if service.status != .enabled, Bundle.main.bundlePath.contains("/AppTranslocation/") {
            alert("Move ScreenInk to Applications first",
                  "macOS is running ScreenInk from a temporary location. Drag it into your Applications folder, open it from there, then turn on Open at Login.")
            return
        }
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            alert("Couldn't change Open at Login",
                  "\(error.localizedDescription)\n\nYou can also add ScreenInk in System Settings > General > Login Items.")
        }
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        refreshMenu()
    }

    private func alert(_ title: String, _ text: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        Windows.run(a)
    }

    // MARK: Welcome (first launch, and "How to Use ScreenInk…")

    @objc private func showWelcome() {
        if let welcome {
            Windows.willShow()
            welcome.makeKeyAndOrderFront(nil)
            return
        }
        let w = WelcomeWindow(shortcut: hotKey.isRegistered ? shortcut.display : Shortcut.load().display,
                              loginOn: SMAppService.mainApp.status == .enabled)
        w.onTry = { [weak self] in
            // Let the window close and macOS settle before the overlay takes the screen.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self?.overlay.begin() }
        }
        w.onLoginChange = { [weak self, weak w] on in
            guard let self else { return }
            if on != (SMAppService.mainApp.status == .enabled) { self.toggleOpenAtLogin() }
            w?.setLogin(SMAppService.mainApp.status == .enabled)
        }
        w.delegate = self
        welcome = w
        Windows.willShow()
        w.center()
        w.makeKeyAndOrderFront(nil)
    }

    // MARK: About

    @objc private func showAbout() {
        let center = NSMutableParagraphStyle()
        center.alignment = .center
        let small: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.labelColor, .paragraphStyle: center,
        ]
        let credits = NSMutableAttributedString(string: "Draw arrows and boxes on your screen.\nFree and open source.\n\n",
                                                attributes: small)
        var link = small
        link[.link] = repoURL
        credits.append(NSAttributedString(string: "github.com/runtuck/ScreenInk", attributes: link))
        Windows.willShow()
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
        for w in NSApp.windows where w.isVisible && w.styleMask.contains(.titled) { Windows.prepare(w) }
    }

    // MARK: Shortcut recorder

    @objc private func changeShortcut() {
        Windows.willShow()
        if let recorderPanel { recorderPanel.makeKeyAndOrderFront(nil); return }
        let current = hotKey.isRegistered ? shortcut.display : "none"
        hotKey.unregister()   // so the current combo can be re-recorded

        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 380, height: 140),
                            styleMask: [.titled, .closable], backing: .buffered, defer: false)
        panel.title = "ScreenInk Shortcut"
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.delegate = self
        Windows.prepare(panel)

        let recorder = RecorderView(frame: panel.contentView!.bounds)
        let label = NSTextField(labelWithString: "")
        label.alignment = .center
        label.font = .systemFont(ofSize: 14)
        label.maximumNumberOfLines = 0
        label.frame = recorder.bounds.insetBy(dx: 20, dy: 15)
        recorder.addSubview(label)
        recorder.setAccessibilityElement(true)
        recorder.setAccessibilityRole(.group)
        panel.contentView = recorder

        let say: (String) -> Void = { [weak recorder, weak label] first in
            guard let recorder, let label else { return }
            label.stringValue = "\(first)\n\nPress the new shortcut.\nEsc to cancel."
            recorder.setAccessibilityLabel(label.stringValue)
        }
        say("Current: \(current)")

        recorder.onKey = { [weak self, weak panel] e in
            guard let self else { return }
            if e.keyCode == UInt16(kVK_Escape) && e.modifierFlags.intersection([.control, .option, .shift, .command]).isEmpty {
                panel?.close()
                return
            }
            switch Shortcut.from(event: e) {
            case .failure(.needsModifier):
                say("Include Control, or Option with Command, or use a function key.")
                NSSound.beep()
            case .failure(.unknownKey):
                say("That key can't be used. Try another.")
                NSSound.beep()
            case .success(let s):
                if self.hotKey.register(s) {
                    self.shortcut = s
                    s.save()
                    panel?.close()
                } else {
                    say("\(s.display) couldn't be registered. Try another.")
                    NSSound.beep()
                }
            }
        }

        recorderPanel = panel
        panel.center()
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(recorder)
    }

    func windowWillClose(_ n: Notification) {
        if (n.object as? NSWindow) === welcome { welcome = nil; return }
        guard (n.object as? NSPanel) === recorderPanel else { return }
        recorderPanel = nil
        hotKey.register(shortcut)   // restore if cancelled; re-registers the same combo if just saved
        refreshMenu()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
