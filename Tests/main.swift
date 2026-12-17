// Tests for Source/Logic.swift (this is the test runner's main.swift). No XCTest needed:
//   ./build.sh test
// compiles this file with Logic.swift and runs it. Exit code 1 on any failure.

import Carbon
import CoreGraphics
import Foundation

var failures = 0
var passed = 0

func check(_ ok: Bool, _ name: String, file: String = #file, line: Int = #line) {
    if ok { passed += 1 } else { failures += 1; print("FAIL \(name) (line \(line))") }
}

func near(_ a: CGPoint, _ b: CGPoint, _ eps: CGFloat = 0.001) -> Bool {
    abs(a.x - b.x) < eps && abs(a.y - b.y) < eps
}

// MARK: Carbon constants match

check(Logic.cmdMask == UInt32(cmdKey), "cmd mask")
check(Logic.shiftMask == UInt32(shiftKey), "shift mask")
check(Logic.optionMask == UInt32(optionKey), "option mask")
check(Logic.controlMask == UInt32(controlKey), "control mask")
check(Logic.functionKeys[UInt32(kVK_F1)] == "F1" && Logic.functionKeys[UInt32(kVK_F12)] == "F12"
      && Logic.functionKeys[UInt32(kVK_F20)] == "F20", "function key codes")
check(Logic.functionKeys.count == 20, "20 function keys")
check(Logic.specialKeys[UInt32(kVK_Space)] == "Space" && Logic.specialKeys[UInt32(kVK_Escape)] == "⎋", "special keys")

// MARK: Shortcut validation

let ctrlOptShift = Logic.controlMask | Logic.optionMask | Logic.shiftMask
let d = UInt32(kVK_ANSI_D)
check(Logic.problem(keyCode: d, modifiers: ctrlOptShift) == nil, "default shortcut ok")
check(Logic.problem(keyCode: d, modifiers: Logic.optionMask) == .needsModifier, "option + letter rejected (accents)")
check(Logic.problem(keyCode: UInt32(kVK_ANSI_E), modifiers: Logic.optionMask | Logic.shiftMask) == .needsModifier, "option shift letter rejected")
check(Logic.problem(keyCode: d, modifiers: Logic.controlMask) == nil, "control + key ok")
check(Logic.problem(keyCode: d, modifiers: 0) == .needsModifier, "plain key rejected")
check(Logic.problem(keyCode: d, modifiers: Logic.shiftMask) == .needsModifier, "shift + key rejected")
check(Logic.problem(keyCode: UInt32(kVK_ANSI_W), modifiers: Logic.cmdMask) == .needsModifier, "cmd W rejected")
check(Logic.problem(keyCode: UInt32(kVK_ANSI_4), modifiers: Logic.cmdMask | Logic.shiftMask) == .needsModifier, "cmd shift 4 rejected")
check(Logic.problem(keyCode: UInt32(kVK_ANSI_D), modifiers: Logic.cmdMask | Logic.optionMask) == nil, "cmd option D ok")
check(Logic.problem(keyCode: UInt32(kVK_F5), modifiers: 0) == nil, "bare F5 ok")
check(Logic.problem(keyCode: UInt32(kVK_F13), modifiers: Logic.shiftMask) == nil, "shift F13 ok")
check(Logic.problem(keyCode: 0x80, modifiers: Logic.controlMask) == .unknownKey, "key code out of range")
check(Logic.problem(keyCode: d, modifiers: Logic.controlMask | 0x1) == .unknownKey, "stray modifier bit")
check(Logic.problem(keyCode: d, modifiers: Logic.controlMask | UInt32(alphaLock)) == .unknownKey, "caps lock bit rejected")

check(Logic.modifierSymbols(ctrlOptShift) == "⌃⌥⇧", "modifier symbols order")
check(Logic.modifierSymbols(Logic.allModifiers) == "⌃⌥⇧⌘", "all modifier symbols")
check(Logic.keyName(keyCode: d, unmodifiedCharacters: "d") == "D", "letter name")
check(Logic.keyName(keyCode: UInt32(kVK_ANSI_1), unmodifiedCharacters: "1") == "1", "digit name")
check(Logic.keyName(keyCode: UInt32(kVK_F7), unmodifiedCharacters: "\u{F70A}") == "F7", "function key name")
check(Logic.keyName(keyCode: UInt32(kVK_Space), unmodifiedCharacters: " ") == "Space", "space name")
check(Logic.keyName(keyCode: 0x0A, unmodifiedCharacters: nil) == "Key 10", "unknown key name")
check(Logic.keyName(keyCode: 0x0A, unmodifiedCharacters: "\u{7}") == "Key 10", "control char name")

check(Logic.isValidStored(keyCode: Int(d), modifiers: Int(ctrlOptShift), display: "⌃⌥⇧D"), "stored ok")
check(!Logic.isValidStored(keyCode: nil, modifiers: Int(ctrlOptShift), display: "⌃⌥⇧D"), "stored missing key")
check(!Logic.isValidStored(keyCode: Int(d), modifiers: nil, display: "⌃⌥⇧D"), "stored missing mods")
check(!Logic.isValidStored(keyCode: Int(d), modifiers: Int(ctrlOptShift), display: nil), "stored missing display")
check(!Logic.isValidStored(keyCode: Int(d), modifiers: Int(ctrlOptShift), display: ""), "stored empty display")
check(!Logic.isValidStored(keyCode: Int(d), modifiers: Int(ctrlOptShift), display: String(repeating: "x", count: 99)), "stored long display")
check(!Logic.isValidStored(keyCode: -1, modifiers: Int(ctrlOptShift), display: "x"), "stored negative key")
check(!Logic.isValidStored(keyCode: 500, modifiers: Int(ctrlOptShift), display: "x"), "stored huge key")
check(!Logic.isValidStored(keyCode: Int(d), modifiers: -5, display: "x"), "stored negative mods")
check(!Logic.isValidStored(keyCode: Int(d), modifiers: Int.max, display: "x"), "stored huge mods")
check(!Logic.isValidStored(keyCode: Int(d), modifiers: 0, display: "D"), "stored no modifier")

// MARK: Settings clamping

check(Logic.colorIndex(fromStored: nil) == 0, "color default")
check(Logic.colorIndex(fromStored: 3) == 3, "color stored")
check(Logic.colorIndex(fromStored: 5) == 5, "color max")
check(Logic.colorIndex(fromStored: 6) == 0, "color too big")
check(Logic.colorIndex(fromStored: -1) == 0, "color negative")
check(Logic.colorIndex(fromStored: "2") == 0, "color wrong type")
check(Logic.colorIndex(fromStored: NSNumber(value: 4)) == 4, "color NSNumber")

check(Logic.width(fromStored: nil) == 5, "width default")
check(Logic.width(fromStored: 8.0) == 8, "width double")
check(Logic.width(fromStored: 12) == 12, "width int")
check(Logic.width(fromStored: NSNumber(value: 7.0)) == 7, "width NSNumber")
check(Logic.width(fromStored: 1.0) == 5, "width too small")
check(Logic.width(fromStored: 21.0) == 5, "width too big")
check(Logic.width(fromStored: Double.nan) == 5, "width NaN")
check(Logic.width(fromStored: Double.infinity) == 5, "width infinity")
check(Logic.width(fromStored: "9") == 5, "width wrong type")
check(Logic.width(fromStored: 2.0) == 2 && Logic.width(fromStored: 20.0) == 20, "width bounds inclusive")

check(Logic.adjustedWidth(5, by: 1) == 6, "width up")
check(Logic.adjustedWidth(20, by: 1) == 20, "width capped")
check(Logic.adjustedWidth(2, by: -1) == 2, "width floored")

// MARK: Shift constraint

let o = CGPoint(x: 100, y: 100)
check(near(Logic.constrain(.box, start: o, to: CGPoint(x: 130, y: 110), shift: false), CGPoint(x: 130, y: 110)), "no shift passthrough")
check(near(Logic.constrain(.box, start: o, to: CGPoint(x: 130, y: 110), shift: true), CGPoint(x: 130, y: 130)), "square box +x+y")
check(near(Logic.constrain(.box, start: o, to: CGPoint(x: 80, y: 150), shift: true), CGPoint(x: 50, y: 150)), "square box -x+y")
check(near(Logic.constrain(.box, start: o, to: CGPoint(x: 60, y: 90), shift: true), CGPoint(x: 60, y: 60)), "square box -x-y")
check(near(Logic.constrain(.arrow, start: o, to: CGPoint(x: 200, y: 110), shift: true), CGPoint(x: 100 + hypot(CGFloat(100), CGFloat(10)), y: 100)), "arrow snaps to 0 deg")
let diag = Logic.constrain(.arrow, start: o, to: CGPoint(x: 160, y: 150), shift: true)
check(abs((diag.x - 100) - (diag.y - 100)) < 0.001 && diag.x > 100, "arrow snaps to 45 deg")
check(abs(hypot(diag.x - 100, diag.y - 100) - hypot(CGFloat(60), CGFloat(50))) < 0.001, "arrow snap keeps length")
check(near(Logic.constrain(.arrow, start: o, to: CGPoint(x: 95, y: 20), shift: true), CGPoint(x: 100, y: 100 - hypot(CGFloat(5), CGFloat(80)))), "arrow snaps to -90 deg")
check(near(Logic.constrain(.arrow, start: o, to: o, shift: true), o), "zero length stays put")

// MARK: Shape geometry

check(!Logic.isShape(start: o, end: CGPoint(x: 102, y: 102)), "tiny drag is a click")
check(Logic.isShape(start: o, end: CGPoint(x: 110, y: 100)), "real drag is a shape")
check(Logic.boxRect(start: CGPoint(x: 50, y: 80), end: CGPoint(x: 10, y: 20)) == CGRect(x: 10, y: 20, width: 40, height: 60), "box rect normalised")
check(Logic.arrowHead(tip: o, tail: o, width: 5) == nil, "no head for zero arrow")
if let g = Logic.arrowHead(tip: CGPoint(x: 200, y: 100), tail: CGPoint(x: 100, y: 100), width: 5) {
    check(near(g.base, CGPoint(x: 200 - 20 * 0.75, y: 100)), "head base 0.75 of head length")
    check(abs(g.left.y - 100) > 1 && abs((g.left.y - 100) + (g.right.y - 100)) < 0.001, "head symmetric")
    check(g.left.x < 200 && g.right.x < 200, "head behind tip")
} else { check(false, "head exists") }
if let g = Logic.arrowHead(tip: CGPoint(x: 0, y: 0), tail: CGPoint(x: -100, y: 0), width: 2) {
    check(near(g.base, CGPoint(x: -12, y: 0)), "min head length 16")
} else { check(false, "head exists 2") }

// MARK: Hint

check(Logic.hintText(tool: .arrow, colorIndex: 0, width: 5) == "Arrow · Red · 5 pt · press again for Box", "hint arrow")
check(Logic.hintText(tool: .box, colorIndex: 4, width: 12) == "Box · Blue · 12 pt · press again to cancel", "hint box")
check(Logic.hintText(tool: .box, colorIndex: 99, width: 3).contains("Red"), "hint bad index falls back")
check(!Logic.hintText(tool: .arrow, colorIndex: 1, width: 5).contains("\u{2014}"), "hint has no em dash")

print("\(passed) passed, \(failures) failed")
exit(failures == 0 ? 0 : 1)
