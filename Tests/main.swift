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

// MARK: Update check: versions

check(Version("1.2.3")?.description == "1.2.3", "version parse")
check(Version("v10.0.42")?.description == "10.0.42", "version with v")
for bad in ["", "1.2", "1.2.3.4", "1.2.x", "v1.2.3-beta", "01.2.3", "1..3", " 1.2.3", "1.2.3 ", "+1.2.3", "1.2.٣", "V1.2.3", "1234567.0.0"] {
    check(Version(bad) == nil, "version rejects '\(bad)'")
}
check(Version("1.10.0")! > Version("1.9.9")!, "minor compares numerically")
check(Version("2.0.0")! > Version("1.99.99")!, "major wins")
check(Version("1.0.1")! > Version("1.0.0")!, "patch")
check(!(Version("1.0.0")! > Version("1.0.0")!), "equal is not newer")
check(Update.isNewer(Version("1.1.0"), than: Version("1.0.0")), "isNewer yes")
check(!Update.isNewer(Version("1.0.0"), than: Version("1.1.0")), "older is not newer")
check(!Update.isNewer(nil, than: Version("1.0.0")) && !Update.isNewer(Version("9.0.0"), than: nil), "isNewer with missing")

// MARK: Update check: release JSON

func releaseJSON(tag: String = "v1.2.0", page: String? = nil, zip: String? = nil, sumURL: String? = nil,
                 draft: Bool = false, pre: Bool = false, extraAsset: Bool = false) -> Data {
    let base = "https://github.com/runtuck/ScreenInk/releases/"
    let v = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
    let zipName = "ScreenInk-\(v).zip"
    var assets: [[String: Any]] = [
        ["name": zipName, "browser_download_url": zip ?? base + "download/\(tag)/\(zipName)"],
        ["name": zipName + ".sha256", "browser_download_url": sumURL ?? base + "download/\(tag)/\(zipName).sha256"],
    ]
    if extraAsset { assets.append(assets[0]) }
    let obj: [String: Any] = ["tag_name": tag, "html_url": page ?? base + "tag/\(tag)", "draft": draft,
                              "prerelease": pre, "assets": assets]
    return try! JSONSerialization.data(withJSONObject: obj)
}

if case .success(let r) = Update.parseRelease(releaseJSON()) {
    check(r.version.description == "1.2.0", "release version")
    check(r.pageURL.absoluteString == "https://github.com/runtuck/ScreenInk/releases/tag/v1.2.0", "release page")
    check(r.zipURL.absoluteString.hasSuffix("/download/v1.2.0/ScreenInk-1.2.0.zip"), "release zip")
    check(r.checksumURL.absoluteString.hasSuffix("ScreenInk-1.2.0.zip.sha256"), "release checksum url")
} else { check(false, "good release parses") }

func rejects(_ d: Data, _ name: String) {
    if case .failure = Update.parseRelease(d) { check(true, name) } else { check(false, name) }
}
rejects(Data("not json".utf8), "rejects non-JSON")
rejects(Data("[]".utf8), "rejects array")
rejects(Data(count: Update.maxResponseBytes + 1), "rejects oversize reply")
rejects(releaseJSON(tag: "1.2.0"), "rejects tag without v")
rejects(releaseJSON(tag: "v1.2.0-rc1"), "rejects pre-release tag")
rejects(releaseJSON(draft: true), "rejects draft")
rejects(releaseJSON(pre: true), "rejects prerelease flag")
rejects(releaseJSON(page: "https://evil.example/runtuck/ScreenInk/releases/tag/v1.2.0"), "rejects foreign page")
rejects(releaseJSON(page: "http://github.com/runtuck/ScreenInk/releases/tag/v1.2.0"), "rejects http page")
rejects(releaseJSON(page: "https://github.com/someone/ScreenInk/releases/tag/v1.2.0"), "rejects other repo page")
rejects(releaseJSON(zip: "https://evil.example/runtuck/ScreenInk/releases/download/v1.2.0/ScreenInk-1.2.0.zip"), "rejects foreign zip host")
rejects(releaseJSON(zip: "https://github.com/someone/ScreenInk/releases/download/v1.2.0/ScreenInk-1.2.0.zip"), "rejects other repo zip")
rejects(releaseJSON(zip: "https://github.com/runtuck/ScreenInk/releases/download/v1.1.0/ScreenInk-1.2.0.zip"), "rejects zip from another tag")
rejects(releaseJSON(sumURL: "http://github.com/runtuck/ScreenInk/releases/download/v1.2.0/ScreenInk-1.2.0.zip.sha256"), "rejects http checksum")
rejects(releaseJSON(extraAsset: true), "rejects duplicate asset names")
rejects(try! JSONSerialization.data(withJSONObject: ["tag_name": "v1.2.0",
        "html_url": "https://github.com/runtuck/ScreenInk/releases/tag/v1.2.0", "assets": []]), "rejects missing assets")

// MARK: Update check: hosts

check(Update.isAllowedDownload(URL(string: "https://github.com/runtuck/ScreenInk/releases/download/v1/x.zip")), "github.com allowed")
check(Update.isAllowedDownload(URL(string: "https://objects.githubusercontent.com/x")), "objects host allowed")
check(Update.isAllowedDownload(URL(string: "https://release-assets.githubusercontent.com/x")), "release-assets host allowed")
check(!Update.isAllowedDownload(URL(string: "http://github.com/x")), "http rejected")
check(!Update.isAllowedDownload(URL(string: "https://github.com.evil.example/x")), "lookalike host rejected")
check(!Update.isAllowedDownload(URL(string: "https://evilgithub.com/x")), "suffix host rejected")
check(!Update.isAllowedDownload(URL(string: "https://user@github.com/x")), "userinfo rejected")
check(!Update.isAllowedDownload(URL(string: "https://github.com:8443/x")), "odd port rejected")
check(!Update.isAllowedDownload(nil), "nil rejected")

// MARK: Update check: checksum file

let hash = String(repeating: "ab", count: 32)
check(Update.parseChecksum("\(hash)  ScreenInk-1.2.0.zip\n", fileName: "ScreenInk-1.2.0.zip") == hash, "checksum parses")
check(Update.parseChecksum("\(hash.uppercased())  ScreenInk-1.2.0.zip", fileName: "ScreenInk-1.2.0.zip") == hash, "checksum lowercased")
check(Update.parseChecksum("\(hash) *ScreenInk-1.2.0.zip", fileName: "ScreenInk-1.2.0.zip") == hash, "binary marker ok")
check(Update.parseChecksum("\(hash)  ScreenInk-1.1.0.zip", fileName: "ScreenInk-1.2.0.zip") == nil, "wrong file name")
check(Update.parseChecksum("\(hash.dropLast())  ScreenInk-1.2.0.zip", fileName: "ScreenInk-1.2.0.zip") == nil, "short hash")
check(Update.parseChecksum("\(hash.dropLast())g  ScreenInk-1.2.0.zip", fileName: "ScreenInk-1.2.0.zip") == nil, "non-hex hash")
check(Update.parseChecksum("\(hash)  ScreenInk-1.2.0.zip\n\(hash)  other.zip", fileName: "ScreenInk-1.2.0.zip") == nil, "two lines rejected")
check(Update.parseChecksum("", fileName: "ScreenInk-1.2.0.zip") == nil, "empty rejected")

// MARK: Update check: schedule

check(Update.isDue(auto: true, lastChecked: nil, now: 1000), "never checked is due")
check(!Update.isDue(auto: false, lastChecked: nil, now: 1000), "auto off never due")
check(!Update.isDue(auto: true, lastChecked: 1000, now: 1000 + Update.day - Update.slack - 1), "within a day not due")
check(Update.isDue(auto: true, lastChecked: 1000, now: 1000 + Update.day - Update.slack), "hourly timer a little early still due")
check(Update.isDue(auto: true, lastChecked: 1000, now: 1000 + Update.day), "a day later due")
check(Update.isDue(auto: true, lastChecked: 5000, now: 1000), "clock went back is due")
check(Update.isDue(auto: true, lastChecked: .nan, now: 1000), "garbage time is due")
let failedAt = Update.checkedAfterFailure(now: 100_000)
check(!Update.isDue(auto: true, lastChecked: failedAt, now: 100_000 + Update.retry - Update.slack - 1), "retry waits an hour")
check(Update.isDue(auto: true, lastChecked: failedAt, now: 100_000 + Update.retry), "retry after an hour")
check(!UpdateError.badResponse("x").message.contains("\u{2014}"), "error text has no em dash")

// MARK: Menu thickness choices

check(Logic.widthPresetIndex(5) == 2, "medium is the third preset")
check(Logic.widthPresetIndex(7) == nil, "custom width has no preset")
check(Logic.previewHeight(2) == 1 && Logic.previewHeight(20) == 10, "preview 1 to 10 px")
check(Logic.previewHeight(99) == 10 && Logic.previewHeight(-5) == 1, "preview clamps")
check(zip(Logic.widthPresets, Logic.widthPresets.dropFirst()).allSatisfy { Logic.previewHeight($0) < Logic.previewHeight($1) },
      "previews grow with width")
check(Logic.widthPresets.allSatisfy { Logic.width(fromStored: Int($0)) == $0 }, "presets are valid stored widths")
check(Logic.widthPresets.contains(Logic.defaultWidth), "default width is a preset")

check(Logic.widthLabel(5) == "Medium (5 pt)", "width label preset")
check(Logic.widthLabel(7) == "7 pt (custom)", "width label custom")
check(Logic.widthPresets.allSatisfy { !Logic.widthLabel($0).contains("custom") }, "every preset has a name")
check(Logic.colorNames.count == 6, "six colors for keys 1 to 6")

// MARK: First-run window

check(Logic.shouldShowWelcome(alreadyShown: false, storedKeys: []), "brand new user sees welcome")
check(Logic.shouldShowWelcome(alreadyShown: false, storedKeys: ["NSStatusItem Preferred Position Item-0"]), "unrelated keys still new")
check(!Logic.shouldShowWelcome(alreadyShown: true, storedKeys: []), "only once")
for k in Logic.usageKeys {
    check(!Logic.shouldShowWelcome(alreadyShown: false, storedKeys: [k]), "upgrading user with \(k) skips welcome")
}

// MARK: Stored update check vs running version

check(Update.storedCheckIsValid(checkedBy: "1.2.3", running: Version("1.2.3")), "same version keeps stored check")
check(!Update.storedCheckIsValid(checkedBy: "1.2.2", running: Version("1.2.1")), "downgrade drops stored check")
check(!Update.storedCheckIsValid(checkedBy: "1.2.2", running: Version("1.2.3")), "update drops stored check")
check(!Update.storedCheckIsValid(checkedBy: nil, running: Version("1.2.3")), "check from before 1.2.3 is re-done")
check(!Update.storedCheckIsValid(checkedBy: "junk", running: Version("1.2.3")), "garbage version dropped")
check(!Update.storedCheckIsValid(checkedBy: "1.2.3", running: nil), "unknown running version dropped")

print("\(passed) passed, \(failures) failed")
exit(failures == 0 ? 0 : 1)
