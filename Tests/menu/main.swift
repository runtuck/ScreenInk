// Menu tests: builds the real NSMenu Color and Thickness items and checks that
// macOS can size them and that a menu mirrored through Accessibility (the way
// menu bar organizers copy menus: titled items only) keeps every choice.
// Run by ./build.sh test. No menu is shown.

import AppKit

var failures = 0
var passed = 0
func check(_ ok: Bool, _ name: String) { if ok { passed += 1 } else { failures += 1; print("FAIL \(name)") } }

_ = NSApplication.shared

let style = StyleItems()
let menu = NSMenu()
menu.autoenablesItems = false   // as in the app
menu.addItem(NSMenuItem(title: "⌃⌥⇧D once = arrow, twice = box", action: nil, keyEquivalent: ""))
menu.addItem(.separator())
style.items.forEach(menu.addItem)
menu.addItem(.separator())
for t in ["Change Shortcut…", "Open at Login", "Check for Updates…", "Check for Updates Automatically (Once a Day)",
          "How to Use ScreenInk…", "About ScreenInk", "Quit ScreenInk"] {
    menu.addItem(NSMenuItem(title: t, action: nil, keyEquivalent: ""))
}

// Sizes: 1.2.3's custom row views had a fitting size of 0 x 0 here.
check(menu.size.height > 200 && menu.size.height < 800, "menu height sane (\(menu.size.height))")
check(menu.size.width > 150 && menu.size.width < 500, "menu width sane (\(menu.size.width))")

// Everything a mirror can copy: plain titled items, no custom views, no submenus.
check(style.items.allSatisfy { $0.view == nil && $0.submenu == nil }, "no custom views or submenus")
check(style.items.allSatisfy { !$0.title.isEmpty || $0.isHidden }, "every visible item has a title")

// Section labels are not clickable.
let headers = style.items.filter { $0.title == "Color" || $0.title == "Thickness" }
check(headers.count == 2, "two section labels")
for h in headers {
    check(!h.isEnabled && h.action == nil, "\(h.title) label is not clickable")
    if #available(macOS 14.0, *) { check(h.isSectionHeader, "\(h.title) is a section header") }
}

// Choices.
let colors = style.items.filter { Logic.colorNames.contains($0.title) }
check(colors.map(\.title) == Logic.colorNames, "six colors in order")
check(colors.enumerated().allSatisfy { $0.element.keyEquivalent == String($0.offset + 1) && $0.element.keyEquivalentModifierMask.isEmpty },
      "colors keep keys 1 to 6")
check(colors.allSatisfy { $0.image?.accessibilityDescription == $0.title }, "swatches have VoiceOver names")
let widths = style.items.filter { $0.action != nil && !Logic.colorNames.contains($0.title) }
check(widths.map(\.title) == Logic.widthPresets.map(Logic.widthLabel), "six thickness presets")

// Checkmarks follow the settings, including a custom size from [ or ].
style.update(colorIndex: 2, width: 5)
check(colors.filter { $0.state == .on }.map(\.title) == ["Yellow"], "color checkmark")
check(widths.filter { $0.state == .on }.map(\.title) == ["Medium (5 pt)"], "thickness checkmark")
check(style.items.filter { $0.isHidden }.count == 1, "custom size row hidden for a preset")
style.update(colorIndex: 0, width: 7)
check(widths.allSatisfy { $0.state == .off }, "no preset checked for a custom size")
let custom = style.items.first { !$0.isHidden && $0.title == "7 pt (custom)" }
check(custom?.state == .on && custom?.isEnabled == false, "custom size shown, checked, not clickable")

// Picking (as a click, a key or an Accessibility press would).
var picked: (Int?, CGFloat?) = (nil, nil)
style.onColor = { picked.0 = $0 }
style.onWidth = { picked.1 = $0 }
for item in [colors[4], widths[3]] {
    if let action = item.action { NSApp.sendAction(action, to: item.target, from: item) }
}
check(picked.0 == 4, "picking Blue reports color 4")
check(picked.1 == 8, "picking Thick reports 8 pt")

print("\(passed) passed, \(failures) failed")
exit(failures == 0 ? 0 : 1)
