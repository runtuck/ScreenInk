// Pure logic shared by the app and the tests. No AppKit here, so the tests can
// compile this file on its own with swiftc.

import CoreGraphics
import Foundation

enum Tool: String { case arrow = "Arrow", box = "Box" }

enum Logic {
    // Carbon modifier bits (cmdKey, shiftKey, optionKey, controlKey from Carbon.HIToolbox).
    static let cmdMask: UInt32 = 1 << 8
    static let shiftMask: UInt32 = 1 << 9
    static let optionMask: UInt32 = 1 << 11
    static let controlMask: UInt32 = 1 << 12
    static let allModifiers: UInt32 = cmdMask | shiftMask | optionMask | controlMask

    // MARK: Colors and line width

    static let colorNames = ["Red", "Orange", "Yellow", "Green", "Blue", "White"]
    static let defaultColorIndex = 0
    static let minWidth: CGFloat = 2
    static let maxWidth: CGFloat = 20
    static let defaultWidth: CGFloat = 5

    /// A stored color index, or the default when it is missing or out of range.
    static func colorIndex(fromStored value: Any?) -> Int {
        guard let n = value as? Int, colorNames.indices.contains(n) else { return defaultColorIndex }
        return n
    }

    /// A stored line width, or the default when it is missing, not a number or out of range.
    static func width(fromStored value: Any?) -> CGFloat {
        let d: Double
        switch value {
        case let v as Double: d = v
        case let v as Int: d = Double(v)
        default: return defaultWidth
        }
        guard d.isFinite, d >= Double(minWidth), d <= Double(maxWidth) else { return defaultWidth }
        return CGFloat(d.rounded())
    }

    static func adjustedWidth(_ w: CGFloat, by delta: CGFloat) -> CGFloat {
        min(maxWidth, max(minWidth, w + delta))
    }

    // MARK: Shortcuts

    // Virtual key codes of F1 to F20 (kVK_F1 ... kVK_F20), with their names.
    static let functionKeys: [UInt32: String] = [
        0x7A: "F1", 0x78: "F2", 0x63: "F3", 0x76: "F4", 0x60: "F5", 0x61: "F6", 0x62: "F7",
        0x64: "F8", 0x65: "F9", 0x6D: "F10", 0x67: "F11", 0x6F: "F12", 0x69: "F13", 0x6B: "F14",
        0x71: "F15", 0x6A: "F16", 0x40: "F17", 0x4F: "F18", 0x50: "F19", 0x5A: "F20",
    ]

    static let specialKeys: [UInt32: String] = [
        0x31: "Space", 0x24: "↩", 0x30: "⇥", 0x33: "⌫", 0x75: "⌦", 0x35: "⎋",
        0x7B: "←", 0x7C: "→", 0x7E: "↑", 0x7D: "↓",
        0x73: "↖", 0x77: "↘", 0x74: "⇞", 0x79: "⇟",
    ]

    static func isFunctionKey(_ keyCode: UInt32) -> Bool { functionKeys[keyCode] != nil }

    enum ShortcutProblem: Error, Equatable { case needsModifier, unknownKey }

    /// Why a key combination cannot be the global shortcut, or nil when it can.
    /// It needs Control, or Option together with Command, unless it is a function key.
    /// Command alone (or with Shift) would steal everyday app shortcuts like ⌘W, and Option alone
    /// (or with Shift) is how people type accents and symbols.
    static func problem(keyCode: UInt32, modifiers: UInt32) -> ShortcutProblem? {
        guard keyCode < 0x80, modifiers & ~allModifiers == 0 else { return .unknownKey }
        if isFunctionKey(keyCode) { return nil }
        if modifiers & controlMask != 0 { return nil }
        if modifiers & optionMask != 0 && modifiers & cmdMask != 0 { return nil }
        return .needsModifier
    }

    static func modifierSymbols(_ modifiers: UInt32) -> String {
        var s = ""
        if modifiers & controlMask != 0 { s += "⌃" }
        if modifiers & optionMask != 0 { s += "⌥" }
        if modifiers & shiftMask != 0 { s += "⇧" }
        if modifiers & cmdMask != 0 { s += "⌘" }
        return s
    }

    /// Display name of a key: special keys by symbol, others by the character it types with no modifiers.
    static func keyName(keyCode: UInt32, unmodifiedCharacters: String?) -> String {
        if let f = functionKeys[keyCode] { return f }
        if let s = specialKeys[keyCode] { return s }
        let c = (unmodifiedCharacters ?? "").trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
        return c.isEmpty ? "Key \(keyCode)" : c.uppercased()
    }

    /// Whether a shortcut read back from UserDefaults is safe to register.
    static func isValidStored(keyCode: Int?, modifiers: Int?, display: String?) -> Bool {
        guard let keyCode, let modifiers, let display,
              keyCode >= 0, keyCode < 0x80, modifiers >= 0, modifiers <= Int(UInt32.max),
              !display.isEmpty, display.count <= 24 else { return false }
        return problem(keyCode: UInt32(keyCode), modifiers: UInt32(modifiers)) == nil
    }

    // MARK: Drawing geometry

    /// Shift held: boxes become squares, arrows snap to 45 degree steps. Length is kept.
    static func constrain(_ tool: Tool, start: CGPoint, to p: CGPoint, shift: Bool) -> CGPoint {
        guard shift else { return p }
        let dx = p.x - start.x, dy = p.y - start.y
        switch tool {
        case .box:
            let side = max(abs(dx), abs(dy))
            return CGPoint(x: start.x + (dx < 0 ? -side : side), y: start.y + (dy < 0 ? -side : side))
        case .arrow:
            let step = CGFloat.pi / 4
            let angle = (atan2(dy, dx) / step).rounded() * step
            let len = hypot(dx, dy)
            return CGPoint(x: start.x + len * cos(angle), y: start.y + len * sin(angle))
        }
    }

    /// A drag shorter than this is treated as a click, not a shape.
    static let minShapeLength: CGFloat = 3

    static func isShape(start: CGPoint, end: CGPoint) -> Bool {
        hypot(end.x - start.x, end.y - start.y) > minShapeLength
    }

    struct ArrowGeometry { var base: CGPoint; var left: CGPoint; var right: CGPoint }

    /// Head points of an arrow whose tip is where the drag started. Nil when it is too short to draw.
    static func arrowHead(tip: CGPoint, tail: CGPoint, width: CGFloat) -> ArrowGeometry? {
        let dx = tip.x - tail.x, dy = tip.y - tail.y
        guard hypot(dx, dy) > 1 else { return nil }
        let angle = atan2(dy, dx)
        let head = max(16, width * 4)
        let spread = CGFloat.pi / 7
        return ArrowGeometry(
            base: CGPoint(x: tip.x - head * 0.75 * cos(angle), y: tip.y - head * 0.75 * sin(angle)),
            left: CGPoint(x: tip.x - head * cos(angle - spread), y: tip.y - head * sin(angle - spread)),
            right: CGPoint(x: tip.x - head * cos(angle + spread), y: tip.y - head * sin(angle + spread)))
    }

    static func boxRect(start: CGPoint, end: CGPoint) -> CGRect {
        CGRect(x: min(start.x, end.x), y: min(start.y, end.y),
               width: abs(end.x - start.x), height: abs(end.y - start.y))
    }

    // MARK: Hint

    static func hintText(tool: Tool, colorIndex: Int, width: CGFloat) -> String {
        let color = colorNames.indices.contains(colorIndex) ? colorNames[colorIndex] : colorNames[defaultColorIndex]
        let next = tool == .arrow ? "press again for Box" : "press again to cancel"
        return "\(tool.rawValue) · \(color) · \(Int(width)) pt · \(next)"
    }
}
