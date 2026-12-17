// First-run window: shows the shortcut, lets you try it right away and offers
// Open at Login. Shown once, on the desktop (never over a full-screen app, see
// Windows.swift). "How to Use ScreenInk…" in the menu opens it again.

import AppKit

/// ScreenInk's own accent: the red of its default ink.
let inkRed = NSColor.systemRed

final class WelcomeWindow: NSWindow {
    var onTry: (() -> Void)?
    var onLoginChange: ((Bool) -> Void)?

    private let loginBox = NSButton(checkboxWithTitle: "Open ScreenInk at login", target: nil, action: nil)

    init(shortcut: String, loginOn: Bool) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 440, height: 300),
                   styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "Welcome to ScreenInk"
        isReleasedWhenClosed = false
        let content = Self.content(shortcut: shortcut, loginBox: loginBox, target: self)
        contentView = content
        setContentSize(content.frame.size)
        loginBox.state = loginOn ? .on : .off
        loginBox.target = self
        loginBox.action = #selector(loginToggled)
        Windows.prepare(self)
    }

    /// The window's content, also used by tools/render_welcome to draw it offscreen.
    static func content(shortcut: String, loginBox: NSButton, target: AnyObject?) -> NSView {
        let icon = NSImageView(image: NSImage(systemSymbolName: "arrow.up.right.square.fill",
                                              accessibilityDescription: "ScreenInk")!)
        icon.symbolConfiguration = .init(pointSize: 40, weight: .regular)
        icon.contentTintColor = inkRed

        let heading = NSTextField(labelWithString: "Draw an arrow or a box on your screen")
        heading.font = .systemFont(ofSize: 17, weight: .semibold)

        let keys = NSTextField(labelWithString: shortcut)
        keys.font = .monospacedSystemFont(ofSize: 22, weight: .medium)
        keys.alignment = .center
        keys.setAccessibilityLabel("Shortcut \(shortcut)")

        let how = NSTextField(wrappingLabelWithString:
            "Press it once for an arrow, twice for a box, then drag. Your next click anywhere clears the drawing. "
            + "Colors, thickness and settings are in the ScreenInk menu bar icon.")
        how.textColor = .secondaryLabelColor
        how.preferredMaxLayoutWidth = 360

        let tryButton = NSButton(title: "Try It Now", target: target, action: #selector(WelcomeWindow.tryIt))
        tryButton.keyEquivalent = "\r"
        tryButton.bezelColor = inkRed
        let done = NSButton(title: "Done", target: target, action: #selector(NSWindow.performClose(_:)))
        done.keyEquivalent = "\u{1b}"

        let buttons = NSStackView(views: [loginBox, NSView(), done, tryButton])
        buttons.distribution = .fill
        buttons.setHuggingPriority(.defaultLow, for: .horizontal)

        let stack = NSStackView(views: [icon, heading, keys, how, buttons])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 12
        stack.setCustomSpacing(18, after: how)
        stack.edgeInsets = NSEdgeInsets(top: 24, left: 32, bottom: 20, right: 32)
        stack.translatesAutoresizingMaskIntoConstraints = false
        buttons.translatesAutoresizingMaskIntoConstraints = false

        let root = NSView(frame: NSRect(x: 0, y: 0, width: 440, height: 300))
        root.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            stack.topAnchor.constraint(equalTo: root.topAnchor),
            stack.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            buttons.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -64),
            root.widthAnchor.constraint(equalToConstant: 440),
        ])
        root.setFrameSize(root.fittingSize)   // as tall as its content, no empty space
        return root
    }

    @objc func tryIt() {
        close()
        onTry?()
    }

    @objc private func loginToggled() {
        onLoginChange?(loginBox.state == .on)
    }

    func setLogin(_ on: Bool) { loginBox.state = on ? .on : .off }
}
