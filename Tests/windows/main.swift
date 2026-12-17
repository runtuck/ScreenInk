// Window tests: settings windows stay on the desktop, the drawing overlay does not.
// Run by ./build.sh test (compiled with Source/Windows.swift).

import AppKit

var failures = 0
var passed = 0
func check(_ ok: Bool, _ name: String) { if ok { passed += 1 } else { failures += 1; print("FAIL \(name)") } }

_ = NSApplication.shared

check(Windows.behavior.intersection(Windows.floatingBehaviors).isEmpty, "desktop behavior has no floating flags")
check(Windows.behavior.contains(.managed), "managed by Spaces")
check(Windows.behavior.contains(.fullScreenNone), "never becomes a full-screen window itself")

// The shortcut recorder panel, set up the way main.swift does it.
let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 380, height: 140),
                    styleMask: [.titled, .closable], backing: .buffered, defer: true)
panel.level = .floating
panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
Windows.prepare(panel)
check(panel.level == .normal, "recorder at normal level")
check(Windows.isDesktopOnly(panel), "recorder stays on the desktop")

// Alerts.
let alert = NSAlert()
alert.messageText = "Test"
Windows.prepare(alert.window)
check(Windows.isDesktopOnly(alert.window), "alert stays on the desktop")

// The drawing overlay must keep going over full-screen apps (the core feature).
let overlay = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: true)
overlay.level = .screenSaver
overlay.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
check(!Windows.isDesktopOnly(overlay), "overlay is not a desktop-only window")

// Each floating flag on its own is caught.
for flag in [NSWindow.CollectionBehavior.canJoinAllSpaces, .moveToActiveSpace, .fullScreenAuxiliary, .stationary] {
    let w = NSWindow(contentRect: .zero, styleMask: .titled, backing: .buffered, defer: true)
    w.collectionBehavior = [.managed, flag]
    check(!Windows.isDesktopOnly(w), "floating flag \(flag.rawValue) caught")
}
let high = NSWindow(contentRect: .zero, styleMask: .titled, backing: .buffered, defer: true)
high.level = .floating
check(!Windows.isDesktopOnly(high), "floating level caught")

// The first-run window is a normal desktop window too.
let welcome = WelcomeWindow(shortcut: "⌃⌥⇧D", loginOn: false)
check(Windows.isDesktopOnly(welcome), "welcome window stays on the desktop")
check(welcome.styleMask.contains(.titled) && welcome.styleMask.contains(.closable), "welcome is a normal titled window")

print("\(passed) passed, \(failures) failed")
exit(failures == 0 ? 0 : 1)
