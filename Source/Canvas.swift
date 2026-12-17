// The drawing surface: shapes, the hint, and mouse and key input.
// Shared by the app and the video frame renderer (tools/render_frames/main.swift).

import AppKit
import Carbon

// MARK: - Model

struct Shape {
    var tool: Tool
    var start: NSPoint
    var end: NSPoint
    var color: NSColor
    var width: CGFloat
}

// Same order as Logic.colorNames.
let palette: [NSColor] = [.systemRed, .systemOrange, .systemYellow, .systemGreen, .systemBlue, .white]

/// What the canvas needs from whoever owns it.
protocol CanvasController: AnyObject {
    var tool: Tool { get }
    var colorIndex: Int { get }
    var width: CGFloat { get }
    func didAdd(on canvas: Canvas)
    func shapeFinished()
    func handleKey(_ e: NSEvent)
}

final class Canvas: NSView {
    var shapes: [Shape] = []
    var current: Shape?
    var showsHint = false
    var interactive = true { didSet { needsDisplay = true } }
    unowned let controller: CanvasController

    init(frame: NSRect, controller: CanvasController) {
        self.controller = controller
        super.init(frame: frame)
        setAccessibilityElement(true)
        setAccessibilityRole(.layoutArea)
        setAccessibilityLabel("ScreenInk drawing area. Drag to draw. Escape to cancel.")
    }
    required init?(coder: NSCoder) { fatalError() }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }

    override func draw(_ dirtyRect: NSRect) {
        // Near-invisible tint so the window receives clicks everywhere while drawing.
        (interactive ? NSColor(white: 0, alpha: 0.03) : NSColor.clear).setFill()
        dirtyRect.fill()

        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.45)
        shadow.shadowBlurRadius = 3
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        shadow.set()
        for s in shapes { render(s) }
        if let current { render(current) }
        NSGraphicsContext.restoreGraphicsState()

        if showsHint { drawHint() }
    }

    private func render(_ s: Shape) {
        s.color.set()
        switch s.tool {
        case .box:
            let path = NSBezierPath(roundedRect: Logic.boxRect(start: s.start, end: s.end), xRadius: 4, yRadius: 4)
            path.lineWidth = s.width
            path.stroke()
        case .arrow:
            // Head sits where the drag started; the tail follows the cursor.
            guard let g = Logic.arrowHead(tip: s.start, tail: s.end, width: s.width) else { return }
            let shaft = NSBezierPath()
            shaft.move(to: s.end)
            shaft.line(to: g.base)
            shaft.lineWidth = s.width
            shaft.lineCapStyle = .round
            shaft.stroke()

            let head = NSBezierPath()
            head.move(to: s.start)
            head.line(to: g.left)
            head.line(to: g.right)
            head.close()
            head.fill()
        }
    }

    private func drawHint() {
        let c = controller
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 15, weight: .semibold),
            .foregroundColor: NSColor.white,
        ]
        let str = NSAttributedString(string: Logic.hintText(tool: c.tool, colorIndex: c.colorIndex, width: c.width),
                                     attributes: attrs)
        let size = str.size()
        let swatch: CGFloat = 12
        let box = NSRect(x: bounds.midX - (size.width + swatch + 10) / 2 - 14, y: bounds.maxY - size.height - 60,
                         width: size.width + swatch + 10 + 28, height: size.height + 14)
        NSColor.black.withAlphaComponent(0.75).setFill()
        NSBezierPath(roundedRect: box, xRadius: 10, yRadius: 10).fill()
        // Color swatch, then the text.
        let dot = NSRect(x: box.minX + 14, y: box.midY - swatch / 2, width: swatch, height: swatch)
        palette[min(max(c.colorIndex, 0), palette.count - 1)].setFill()
        NSBezierPath(ovalIn: dot).fill()
        str.draw(at: NSPoint(x: dot.maxX + 10, y: box.minY + 7))
    }

    // Mouse

    override func mouseDown(with e: NSEvent) {
        let p = convert(e.locationInWindow, from: nil)
        current = Shape(tool: controller.tool, start: p, end: p,
                        color: palette[controller.colorIndex], width: controller.width)
    }

    override func mouseDragged(with e: NSEvent) {
        guard var c = current else { return }
        c.end = Logic.constrain(c.tool, start: c.start, to: convert(e.locationInWindow, from: nil),
                                shift: e.modifierFlags.contains(.shift))
        current = c
        needsDisplay = true
    }

    // One shape per shortcut press: finishing it drops back to normal.
    override func mouseUp(with e: NSEvent) {
        guard current != nil else { return }
        commitCurrent()
        controller.shapeFinished()
    }

    func commitCurrent() {
        if let c = current, Logic.isShape(start: c.start, end: c.end) {
            shapes.append(c)
            controller.didAdd(on: self)
        }
        current = nil
        needsDisplay = true
    }

    // Keys

    override func keyDown(with e: NSEvent) { controller.handleKey(e) }

    override func performKeyEquivalent(with e: NSEvent) -> Bool {
        guard e.modifierFlags.contains(.command) else { return super.performKeyEquivalent(with: e) }
        controller.handleKey(e)
        return true
    }
}
