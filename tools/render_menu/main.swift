// Renders a picture of the ScreenInk menu offscreen (no real menu is opened).
// The Color and Thickness items come from the app's real StyleItems (titles,
// images, checkmarks, keys); the menu chrome is an approximation of macOS.
//
//   swiftc -swift-version 5 -o build/render-menu Source/Logic.swift Source/Canvas.swift \
//     Source/StyleItems.swift Source/Windows.swift Source/Welcome.swift tools/render_menu/main.swift
//   ./build/render-menu out.png

import AppKit

final class Flipped: NSView { override var isFlipped: Bool { true } }

func menuPanel(dark: Bool, color: Int, width w: CGFloat) -> NSView {
    let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)!
    let panelWidth: CGFloat = 350
    var y: CGFloat = 6
    let panel = Flipped(frame: NSRect(x: 0, y: 0, width: panelWidth, height: 10))
    panel.appearance = appearance
    panel.wantsLayer = true

    func text(_ s: String, dim: Bool = false, small: Bool = false, check: Bool = false, key: String? = nil) {
        let f = NSTextField(labelWithString: s)
        f.font = small ? .boldSystemFont(ofSize: 11) : .menuFont(ofSize: 0)
        f.textColor = dim || small ? .secondaryLabelColor : .labelColor
        f.frame = NSRect(x: 22, y: y + 3, width: panelWidth - 40, height: 18)
        panel.addSubview(f)
        if check {
            let c = NSTextField(labelWithString: "✓")
            c.frame = NSRect(x: 8, y: y + 3, width: 14, height: 18)
            c.textColor = .labelColor
            panel.addSubview(c)
        }
        if let key {
            let k = NSTextField(labelWithString: key)
            k.textColor = .tertiaryLabelColor
            k.alignment = .right
            k.frame = NSRect(x: panelWidth - 70, y: y + 3, width: 56, height: 18)
            panel.addSubview(k)
        }
        y += small ? 20 : 24
    }
    func sep() {
        let line = NSBox(frame: NSRect(x: 12, y: y + 5, width: panelWidth - 24, height: 1))
        line.boxType = .separator
        panel.addSubview(line)
        y += 11
    }
    func item(_ m: NSMenuItem) {
        if m.isHidden { return }
        let header = m.action == nil && (m.title == "Color" || m.title == "Thickness")
        if header { text(m.title, small: true); return }
        if let img = m.image {
            let iv = NSImageView(image: img)
            iv.frame = NSRect(x: 22, y: y + 5, width: img.size.width, height: 14)
            iv.contentTintColor = .labelColor
            panel.addSubview(iv)
        }
        let f = NSTextField(labelWithString: m.title)
        f.font = .menuFont(ofSize: 0)
        f.textColor = m.isEnabled ? .labelColor : .secondaryLabelColor
        f.frame = NSRect(x: 52, y: y + 3, width: panelWidth - 110, height: 18)
        panel.addSubview(f)
        if m.state == .on {
            let c = NSTextField(labelWithString: "✓")
            c.frame = NSRect(x: 8, y: y + 3, width: 14, height: 18)
            panel.addSubview(c)
        }
        if !m.keyEquivalent.isEmpty {
            let k = NSTextField(labelWithString: m.keyEquivalent)
            k.textColor = .tertiaryLabelColor
            k.alignment = .right
            k.frame = NSRect(x: panelWidth - 70, y: y + 3, width: 56, height: 18)
            panel.addSubview(k)
        }
        y += 24
    }

    text("⌃⌥⇧D once = arrow, twice = box", dim: true)
    sep()
    let style = StyleItems()
    style.update(colorIndex: color, width: w)
    style.items.forEach(item)
    sep()
    text("Change Shortcut…")
    sep()
    text("Open at Login")
    sep()
    text("Check for Updates…")
    text("Check for Updates Automatically (Once a Day)", check: true)
    text("Up to date (checked Today, 9:41 PM).", dim: true)
    sep()
    text("How to Use ScreenInk…")
    text("About ScreenInk")
    sep()
    text("Quit ScreenInk", key: "⌘Q")
    y += 6
    panel.frame.size.height = y
    panel.layer?.backgroundColor = (dark ? NSColor(white: 0.16, alpha: 1) : NSColor(white: 0.96, alpha: 1)).cgColor
    panel.layer?.cornerRadius = 10
    panel.layer?.borderWidth = 1
    panel.layer?.borderColor = NSColor(white: dark ? 0.35 : 0.8, alpha: 1).cgColor
    return panel
}

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "menu.png"
let a = menuPanel(dark: true, color: 0, width: 5)
let b = menuPanel(dark: false, color: 4, width: 7)
let pad: CGFloat = 40
let canvas = Flipped(frame: NSRect(x: 0, y: 0, width: a.frame.width * 2 + pad * 3, height: max(a.frame.height, b.frame.height) + pad * 2 + 24))
canvas.wantsLayer = true
canvas.layer?.backgroundColor = NSColor(white: 0.5, alpha: 1).cgColor
a.frame.origin = NSPoint(x: pad, y: pad + 24)
b.frame.origin = NSPoint(x: pad * 2 + a.frame.width, y: pad + 24)
canvas.addSubview(a)
canvas.addSubview(b)
for (x, s) in [(pad, "Dark: Red, Medium (5 pt)"), (pad * 2 + a.frame.width, "Light: Blue, custom 7 pt set with ]")] {
    let l = NSTextField(labelWithString: s)
    l.font = .boldSystemFont(ofSize: 12)
    l.textColor = .white
    l.frame = NSRect(x: x, y: pad - 6, width: 340, height: 18)
    canvas.addSubview(l)
}
canvas.layoutSubtreeIfNeeded()
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(canvas.bounds.width * 2), pixelsHigh: Int(canvas.bounds.height * 2),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = canvas.bounds.size
canvas.cacheDisplay(in: canvas.bounds, to: rep)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
