// Renders the first-run window's real content offscreen (no window is shown).
// The title bar is drawn as an approximation.
//
//   swiftc -swift-version 5 -o build/render-welcome Source/Windows.swift Source/Welcome.swift tools/render_welcome/main.swift
//   ./build/render-welcome out.png

import AppKit

final class Flipped: NSView { override var isFlipped: Bool { true } }
_ = NSApplication.shared

func panel(dark: Bool) -> NSView {
    let box = NSButton(checkboxWithTitle: "Open ScreenInk at login", target: nil, action: nil)
    let content = WelcomeWindow.content(shortcut: "⌃⌥⇧D", loginBox: box, target: nil)
    let titleH: CGFloat = 28
    let frame = Flipped(frame: NSRect(x: 0, y: 0, width: content.frame.width, height: content.frame.height + titleH))
    frame.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    frame.wantsLayer = true
    frame.layer?.backgroundColor = (dark ? NSColor(white: 0.17, alpha: 1) : NSColor(white: 0.93, alpha: 1)).cgColor
    frame.layer?.cornerRadius = 10
    frame.layer?.borderWidth = 1
    frame.layer?.borderColor = NSColor(white: dark ? 0.35 : 0.75, alpha: 1).cgColor
    let title = NSTextField(labelWithString: "Welcome to ScreenInk")
    title.font = .boldSystemFont(ofSize: 13)
    title.alignment = .center
    title.frame = NSRect(x: 0, y: 6, width: frame.bounds.width, height: 18)
    frame.addSubview(title)
    for (i, c) in [NSColor.systemRed, .systemYellow, .systemGreen].enumerated() {
        let dot = NSView(frame: NSRect(x: 12 + CGFloat(i) * 20, y: 8, width: 12, height: 12))
        dot.wantsLayer = true
        dot.layer?.backgroundColor = c.cgColor
        dot.layer?.cornerRadius = 6
        frame.addSubview(dot)
    }
    content.frame.origin = NSPoint(x: 0, y: titleH)
    frame.addSubview(content)
    content.layoutSubtreeIfNeeded()
    return frame
}

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "welcome.png"
let a = panel(dark: true), b = panel(dark: false)
let pad: CGFloat = 36
let canvas = Flipped(frame: NSRect(x: 0, y: 0, width: a.frame.width * 2 + pad * 3, height: a.frame.height + pad * 2))
canvas.wantsLayer = true
canvas.layer?.backgroundColor = NSColor(white: 0.5, alpha: 1).cgColor
a.frame.origin = NSPoint(x: pad, y: pad)
b.frame.origin = NSPoint(x: pad * 2 + a.frame.width, y: pad)
canvas.addSubview(a)
canvas.addSubview(b)
canvas.layoutSubtreeIfNeeded()
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(canvas.bounds.width * 2), pixelsHigh: Int(canvas.bounds.height * 2),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = canvas.bounds.size
canvas.cacheDisplay(in: canvas.bounds, to: rep)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
