// How ScreenInk shows its ordinary windows (the shortcut recorder, About and
// every alert), so they never pop up on top of someone's full-screen app.
//
// ScreenInk is a menu bar app (LSUIElement). macOS lets a menu bar app's
// windows appear inside whatever Space is active, including another app's
// full-screen Space. To avoid that, ScreenInk becomes a regular app (with a
// Dock icon) while one of these windows is open: macOS then shows the window
// on a desktop Space and switches there, like any other app. When the last
// one closes, ScreenInk goes back to being menu-bar-only.
//
// This does NOT apply to the drawing overlay (OverlayWindow in main.swift).
// Drawing over full-screen apps is ScreenInk's core feature, so the overlay
// keeps its .screenSaver level and joins every Space on purpose.

import AppKit

enum Windows {
    /// Normal window level and Space behavior: stays on the desktop Space it opened on.
    static let behavior: NSWindow.CollectionBehavior = [.managed, .participatesInCycle, .fullScreenNone]

    /// Behaviors that would put a window over a full-screen app. Settings windows must have none of them.
    static let floatingBehaviors: NSWindow.CollectionBehavior =
        [.canJoinAllSpaces, .moveToActiveSpace, .fullScreenAuxiliary, .stationary]

    static func isDesktopOnly(_ w: NSWindow) -> Bool {
        w.level == .normal && w.collectionBehavior.intersection(floatingBehaviors).isEmpty
    }

    /// Sets a window up as a normal desktop window.
    static func prepare(_ w: NSWindow) {
        w.level = .normal
        w.collectionBehavior = behavior
    }

    /// Call before showing a window: switches to a regular app so macOS opens it on the desktop.
    static func willShow() {
        if NSApp.activationPolicy() != .regular { NSApp.setActivationPolicy(.regular) }
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Call after a window closes: back to menu-bar-only once none of ours is open.
    static func didClose() {
        DispatchQueue.main.async {
            let open = NSApp.windows.contains { w in
                w.isVisible && !(w is NSPanel && w.styleMask.contains(.nonactivatingPanel))
                    && w.level == .normal && w.className != "NSStatusBarWindow" && w.styleMask.contains(.titled)
            }
            if !open, NSApp.modalWindow == nil, NSApp.activationPolicy() != .accessory {
                NSApp.setActivationPolicy(.accessory)
            }
        }
    }

    /// Shows an alert as a normal desktop window and returns the button pressed.
    @discardableResult
    static func run(_ a: NSAlert) -> NSApplication.ModalResponse {
        willShow()
        prepare(a.window)
        let r = a.runModal()
        didClose()
        return r
    }

    /// Watches for any of our titled windows closing (About, the recorder) to drop the Dock icon again.
    static func startWatching() {
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { n in
            guard let w = n.object as? NSWindow, w.styleMask.contains(.titled) else { return }
            didClose()
        }
    }
}
