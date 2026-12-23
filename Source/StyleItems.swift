// Color and Thickness choices for the menu bar menu, as plain native menu items
// listed right in the menu (no submenus, so nothing opens sideways).
//
// 1.2.1 to 1.2.3 drew them as custom row views. Those don't survive apps that
// re-show a menu bar menu through Accessibility (menu bar organizers such as
// MenuStack copy only titled items), and their sizing depended on the macOS
// version. Native items work everywhere: keyboard, VoiceOver, highlight,
// dark and light, and any app that mirrors the menu.

import AppKit

final class StyleItems: NSObject {
    /// The items to add to the menu, in order.
    private(set) var items: [NSMenuItem] = []
    private var colorItems: [NSMenuItem] = []
    private var widthItems: [NSMenuItem] = []
    private let customWidthItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    var onColor: ((Int) -> Void)?
    var onWidth: ((CGFloat) -> Void)?

    override init() {
        super.init()
        items.append(Self.header("Color"))
        for (i, name) in Logic.colorNames.enumerated() {
            let m = NSMenuItem(title: name, action: #selector(pickColor(_:)), keyEquivalent: String(i + 1))
            m.keyEquivalentModifierMask = []   // 1 to 6, the same keys as while drawing
            m.target = self
            m.tag = i
            m.image = Self.swatch(palette[i], name: name)
            colorItems.append(m)
        }
        items += colorItems
        items.append(Self.header("Thickness"))
        for w in Logic.widthPresets {
            let m = NSMenuItem(title: Logic.widthLabel(w), action: #selector(pickWidth(_:)), keyEquivalent: "")
            m.target = self
            m.tag = Int(w)
            m.image = Self.lineSample(w)
            widthItems.append(m)
        }
        items += widthItems
        // Shown, checked, only while a size set with [ or ] isn't one of the presets.
        customWidthItem.isEnabled = false
        customWidthItem.isHidden = true
        items.append(customWidthItem)
    }

    /// Sets the checkmarks from the current settings.
    func update(colorIndex: Int, width: CGFloat) {
        for m in colorItems { m.state = m.tag == colorIndex ? .on : .off }
        for m in widthItems { m.state = CGFloat(m.tag) == width ? .on : .off }
        let custom = Logic.widthPresetIndex(width) == nil
        customWidthItem.isHidden = !custom
        customWidthItem.state = custom ? .on : .off
        customWidthItem.title = Logic.widthLabel(width)
        customWidthItem.image = Self.lineSample(width)
    }

    @objc private func pickColor(_ sender: NSMenuItem) { onColor?(sender.tag) }
    @objc private func pickWidth(_ sender: NSMenuItem) { onWidth?(CGFloat(sender.tag)) }

    /// A label that isn't clickable: a section header where macOS has them, otherwise a disabled item.
    static func header(_ title: String) -> NSMenuItem {
        let item: NSMenuItem
        if #available(macOS 14.0, *) {
            item = NSMenuItem.sectionHeader(title: title)
        } else {
            item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        }
        item.isEnabled = false
        return item
    }

    static func swatch(_ color: NSColor, name: String) -> NSImage {
        let img = NSImage(size: NSSize(width: 14, height: 14), flipped: false) { r in
            let path = NSBezierPath(ovalIn: r.insetBy(dx: 1, dy: 1))
            color.setFill()
            path.fill()
            NSColor.separatorColor.setStroke()
            path.lineWidth = 1
            path.stroke()
            return true
        }
        img.accessibilityDescription = name
        return img
    }

    static func lineSample(_ w: CGFloat) -> NSImage {
        let img = NSImage(size: NSSize(width: 24, height: 14), flipped: false) { r in
            let h = Logic.previewHeight(w)
            NSColor.labelColor.setFill()
            NSBezierPath(roundedRect: NSRect(x: 1, y: (r.height - h) / 2, width: r.width - 2, height: h),
                         xRadius: h / 2, yRadius: h / 2).fill()
            return true
        }
        img.isTemplate = true
        return img
    }
}
