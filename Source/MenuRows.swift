// Inline rows for the menu bar menu: a row of color dots and a row of line
// thicknesses. They sit inside the menu itself, so nothing opens sideways.

import AppKit

/// One horizontal row of choices drawn inside an NSMenuItem.
final class ChoiceRow: NSView {
    struct Choice {
        let name: String          // for tooltips and VoiceOver
        let draw: (NSRect, Bool) -> Void   // cell rect, selected
    }

    let choices: [Choice]
    var selected: Int? { didSet { needsDisplay = true; updateAccessibility() } }
    var trailingNote: String? { didSet { needsDisplay = true } }
    var onPick: ((Int) -> Void)?

    private let cell: CGFloat
    private let inset: CGFloat = 20   // lines the first dot up with the menu's text
    private var hover: Int? { didSet { if hover != oldValue { needsDisplay = true } } }
    private var elements: [ChoiceElement] = []

    init(choices: [Choice], cellWidth: CGFloat, height: CGFloat = 30) {
        self.choices = choices
        self.cell = cellWidth
        super.init(frame: NSRect(x: 0, y: 0, width: inset * 2 + cellWidth * CGFloat(choices.count) + 44, height: height))
        autoresizingMask = [.width]
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        elements = choices.indices.map { ChoiceElement(row: self, index: $0) }
        updateAccessibility()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func cellRect(_ i: Int) -> NSRect {
        NSRect(x: inset + CGFloat(i) * cell, y: 3, width: cell, height: bounds.height - 6)
    }

    private func index(at p: NSPoint) -> Int? {
        choices.indices.first { cellRect($0).contains(p) }
    }

    override func draw(_ dirtyRect: NSRect) {
        for i in choices.indices {
            let r = cellRect(i)
            if i == hover {
                NSColor.quaternaryLabelColor.setFill()
                NSBezierPath(roundedRect: r.insetBy(dx: 1, dy: 0), xRadius: 6, yRadius: 6).fill()
            }
            choices[i].draw(r, i == selected)
        }
        if let note = trailingNote {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.menuFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor,
            ]
            let size = note.size(withAttributes: attrs)
            let x = cellRect(choices.count - 1).maxX + 8
            note.draw(at: NSPoint(x: x, y: (bounds.height - size.height) / 2), withAttributes: attrs)
        }
    }

    // MARK: Mouse (menus deliver these to item views while tracking)

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseMoved(with e: NSEvent) {
        let i = index(at: convert(e.locationInWindow, from: nil))
        hover = i
        toolTip = i.map { choices[$0].name }
    }

    override func mouseExited(with e: NSEvent) { hover = nil }

    override func mouseUp(with e: NSEvent) {
        guard let i = index(at: convert(e.locationInWindow, from: nil)) else { return }
        pick(i)
    }

    /// Keeps the menu open, so you can pick a color and a thickness in one go.
    func pick(_ i: Int) {
        guard choices.indices.contains(i) else { return }
        selected = i
        onPick?(i)
    }

    // MARK: Accessibility: each choice is a button VoiceOver can press

    private func updateAccessibility() {
        setAccessibilityChildren(elements)
        for e in elements { e.setAccessibilityFrameInParentSpace(cellRect(e.index)) }
    }

    fileprivate func label(_ i: Int) -> String {
        choices[i].name + (i == selected ? ", selected" : "")
    }
}

private final class ChoiceElement: NSAccessibilityElement {
    weak var row: ChoiceRow?
    let index: Int

    init(row: ChoiceRow, index: Int) {
        self.row = row
        self.index = index
        super.init()
        setAccessibilityRole(.button)
        setAccessibilityParent(row)
    }

    override func accessibilityLabel() -> String? { row?.label(index) }
    override func accessibilityPerformPress() -> Bool { row?.pick(index); return true }
}

// MARK: - The two rows

enum StyleRows {
    /// Section labels plus the two rows, ready to add to the menu.
    static func menuItems(colorRow: ChoiceRow, widthRow: ChoiceRow) -> [NSMenuItem] {
        func header(_ title: String) -> NSMenuItem {
            if #available(macOS 14.0, *) { return NSMenuItem.sectionHeader(title: title) }
            let i = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            i.isEnabled = false
            return i
        }
        func row(_ view: ChoiceRow) -> NSMenuItem {
            let i = NSMenuItem()
            i.view = view
            return i
        }
        return [header("Color"), row(colorRow), header("Thickness"), row(widthRow)]
    }

    static func colorRow(colors: [NSColor]) -> ChoiceRow {
        let choices = Logic.colorNames.enumerated().map { i, name in
            ChoiceRow.Choice(name: "\(name) (key \(i + 1) while drawing)") { r, selected in
                let d: CGFloat = 16
                let dot = NSRect(x: r.midX - d / 2, y: r.midY - d / 2, width: d, height: d)
                if selected {
                    NSColor.labelColor.setStroke()
                    let ring = NSBezierPath(ovalIn: dot.insetBy(dx: -3.5, dy: -3.5))
                    ring.lineWidth = 2
                    ring.stroke()
                }
                colors[i].setFill()
                let p = NSBezierPath(ovalIn: dot)
                p.fill()
                NSColor.separatorColor.setStroke()
                p.lineWidth = 1
                p.stroke()
            }
        }
        return ChoiceRow(choices: choices, cellWidth: 30)
    }

    static func widthRow() -> ChoiceRow {
        let choices = Logic.widthPresets.map { w in
            ChoiceRow.Choice(name: Logic.widthLabel(w)) { r, selected in
                if selected {
                    NSColor.controlAccentColor.withAlphaComponent(0.35).setFill()
                    NSBezierPath(roundedRect: r.insetBy(dx: 2, dy: 1), xRadius: 6, yRadius: 6).fill()
                }
                let h = Logic.previewHeight(w)
                let len = r.width - 14
                NSColor.labelColor.setFill()
                NSBezierPath(roundedRect: NSRect(x: r.midX - len / 2, y: r.midY - h / 2, width: len, height: h),
                             xRadius: h / 2, yRadius: h / 2).fill()
            }
        }
        return ChoiceRow(choices: choices, cellWidth: 34)
    }
}
