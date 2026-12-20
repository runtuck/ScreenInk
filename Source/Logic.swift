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

    /// Keys that only exist once someone has used ScreenInk. If any is set, they are not new.
    static let usageKeys = ["colorIndex", "lineWidth", "shortcutKeyCode", "lastUpdateCheck", "autoCheckUpdates"]

    /// The welcome window shows once, on a real first launch (not to people upgrading).
    static func shouldShowWelcome(alreadyShown: Bool, storedKeys: Set<String>) -> Bool {
        !alreadyShown && storedKeys.isDisjoint(with: usageKeys)
    }

    /// Thickness choices offered in the menu bar menu (points).
    static let widthPresets: [CGFloat] = [2, 3, 5, 8, 12, 20]

    /// Menu label for a thickness, for example "Medium (5 pt)". Custom widths get just the size.
    static func widthLabel(_ w: CGFloat) -> String {
        let names: [CGFloat: String] = [2: "Fine", 3: "Thin", 5: "Medium", 8: "Thick", 12: "Extra Thick", 20: "Heaviest"]
        let pt = "\(Int(w)) pt"
        guard let name = names[w] else { return "\(pt) (custom)" }
        return "\(name) (\(pt))"
    }

    /// Which preset the current width is, or nil for a custom size set with [ or ].
    static func widthPresetIndex(_ w: CGFloat) -> Int? { widthPresets.firstIndex(of: w) }

    /// Height in px of the menu's line preview: 2 pt to 20 pt drawn as 1 to 10 px.
    static func previewHeight(_ w: CGFloat) -> CGFloat {
        let c = min(max(w, minWidth), maxWidth)
        return 1 + (c - minWidth) / (maxWidth - minWidth) * 9
    }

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

// MARK: - Update check (pure parts; the network code is in Updater.swift)

/// A plain major.minor.patch version, as used in release tags like v1.2.3.
struct Version: Comparable, CustomStringConvertible {
    let major: Int, minor: Int, patch: Int

    /// Accepts "1.2.3" or "v1.2.3". Digits only, three parts, no leading zeros, no suffixes.
    init?(_ text: String) {
        var s = Substring(text)
        if s.hasPrefix("v") { s = s.dropFirst() }
        let parts = s.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        var nums: [Int] = []
        for p in parts {
            guard !p.isEmpty, p.count <= 6, p.allSatisfy({ $0.isASCII && $0.isNumber }),
                  p == "0" || !p.hasPrefix("0"), let n = Int(p) else { return nil }
            nums.append(n)
        }
        (major, minor, patch) = (nums[0], nums[1], nums[2])
    }

    var description: String { "\(major).\(minor).\(patch)" }

    static func < (a: Version, b: Version) -> Bool {
        (a.major, a.minor, a.patch) < (b.major, b.minor, b.patch)
    }
}

/// A release that passed every check in `Update.parseRelease`.
struct Release: Equatable {
    let version: Version
    let pageURL: URL      // the release page on github.com ("What's New")
    let zipURL: URL
    let checksumURL: URL

    static func == (a: Release, b: Release) -> Bool {
        a.version == b.version && a.pageURL == b.pageURL && a.zipURL == b.zipURL && a.checksumURL == b.checksumURL
    }
}

enum UpdateError: Error, Equatable {
    case badResponse(String)

    var message: String {
        switch self { case .badResponse(let why): return "Couldn't check: \(why)." }
    }
}

enum Update {
    static let owner = "runtuck"
    static let repo = "ScreenInk"
    static let apiURL = URL(string: "https://api.github.com/repos/\(owner)/\(repo)/releases/latest")!
    static let userAgent = "ScreenInk-update-check"
    static let maxResponseBytes = 256 * 1024
    static let maxZipBytes = 50 * 1024 * 1024
    static let day: TimeInterval = 86_400
    static let retry: TimeInterval = 3_600
    /// Checks are triggered by an hourly timer, so allow a little early.
    static let slack: TimeInterval = 300

    /// Hosts a release download may come from: github.com, then its asset storage after the redirect.
    static let downloadHosts: Set<String> = [
        "github.com", "objects.githubusercontent.com", "release-assets.githubusercontent.com",
    ]

    static func isAllowedDownload(_ url: URL?) -> Bool {
        guard let url, url.scheme == "https", let host = url.host?.lowercased(),
              url.user == nil, url.password == nil, url.port == nil || url.port == 443 else { return false }
        return downloadHosts.contains(host)
    }

    static func zipName(_ v: Version) -> String { "\(repo)-\(v).zip" }

    /// Reads the GitHub "latest release" JSON and checks everything ScreenInk will rely on.
    static func parseRelease(_ data: Data) -> Result<Release, UpdateError> {
        guard data.count <= maxResponseBytes,
              let obj = try? JSONSerialization.jsonObject(with: data),
              let json = obj as? [String: Any] else { return .failure(.badResponse("unexpected reply")) }
        guard (json["draft"] as? Bool) != true, (json["prerelease"] as? Bool) != true else {
            return .failure(.badResponse("not a final release"))
        }
        guard let tag = json["tag_name"] as? String, tag.hasPrefix("v"), let version = Version(tag) else {
            return .failure(.badResponse("unexpected version tag"))
        }
        let base = "https://github.com/\(owner)/\(repo)/releases/"
        guard let page = json["html_url"] as? String, page == base + "tag/\(tag)", let pageURL = URL(string: page) else {
            return .failure(.badResponse("unexpected release page"))
        }
        guard let assets = json["assets"] as? [[String: Any]] else { return .failure(.badResponse("no downloads")) }
        let zip = zipName(version)
        func asset(_ name: String) -> URL? {
            let matches = assets.filter { ($0["name"] as? String) == name }
            guard matches.count == 1, let s = matches[0]["browser_download_url"] as? String,
                  s == base + "download/\(tag)/\(name)", let url = URL(string: s), isAllowedDownload(url) else { return nil }
            return url
        }
        guard let zipURL = asset(zip), let sumURL = asset(zip + ".sha256") else {
            return .failure(.badResponse("the release is missing its download"))
        }
        return .success(Release(version: version, pageURL: pageURL, zipURL: zipURL, checksumURL: sumURL))
    }

    /// Reads a `shasum -a 256` line ("<64 hex>  ScreenInk-1.2.3.zip") and returns the lowercase hash.
    static func parseChecksum(_ text: String, fileName: String) -> String? {
        let lines = text.split(whereSeparator: \.isNewline).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard lines.count == 1 else { return nil }
        let fields = lines[0].split(separator: " ", omittingEmptySubsequences: true)
        guard fields.count == 2 else { return nil }
        var name = fields[1]
        if name.hasPrefix("*") { name = name.dropFirst() }   // binary-mode marker
        let hash = fields[0].lowercased()
        guard name == fileName, hash.count == 64, hash.allSatisfy({ $0.isHexDigit && $0.isASCII }) else { return nil }
        return hash
    }

    /// True when an automatic check is due: on, and at least a day since the last one.
    /// A clock that went backwards counts as due.
    static func isDue(auto: Bool, lastChecked: Double?, now: Double) -> Bool {
        guard auto else { return false }
        guard let last = lastChecked, last.isFinite, last <= now else { return true }
        return now - last >= day - slack
    }

    /// The time to store after a failed check, so the next try comes an hour later, not a day.
    static func checkedAfterFailure(now: Double) -> Double { now - day + retry }

    /// A stored check result only counts for the version that made it. After an update
    /// or a downgrade, it is stale: show nothing from it and check again.
    static func storedCheckIsValid(checkedBy: String?, running: Version?) -> Bool {
        guard let checkedBy, let stored = Version(checkedBy), let running else { return false }
        return stored == running
    }

    static func isNewer(_ latest: Version?, than current: Version?) -> Bool {
        guard let latest, let current else { return false }
        return latest > current
    }
}
