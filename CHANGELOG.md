# Changelog

## 1.2.4

- Fixed: Color and Thickness could show as headings with nothing to pick. The color dots and line samples were custom views, which macOS 26 sized to zero and which menu bar organizers (such as MenuStack) can't copy when they show ScreenInk's menu inside their own. They are now ordinary menu items with swatches and checkmarks, still right in the menu with no submenus.
- Color and Thickness labels are now proper non-clickable section headings.
- Keyboard and VoiceOver work for every color and thickness.

## 1.2.3

- The update status line no longer shows an old result after you update or go back to an older copy. ScreenInk checks again instead, and shows **Update Available** if a newer version is out.
- **Open at Login** now shows when macOS is waiting for your approval, and clicking it then opens System Settings > Login Items.
- README: version-neutral examples, and how to remove an Open at Login entry that was added in System Settings by hand.

## 1.2.2

- First launch now opens a small welcome window on your desktop: it shows your shortcut, has a **Try It Now** button that starts an arrow right away, and an **Open ScreenInk at login** checkbox (off by default). It shows once, and not to people upgrading. **How to Use ScreenInk…** in the menu opens it again.
- ScreenInk's own red is now its accent: the selected thickness and the menu bar icon when an update is waiting.

## 1.2.1

- Color and Thickness now sit right in the menu as a row of color dots and a row of line samples, instead of submenus that could open on different sides.
- The menu stays open while you choose, so you can set color and thickness together. Hover shows each choice's name; VoiceOver reads and presses each one.
- ScreenInk's own windows (Change Shortcut, About and its messages) no longer open on top of a full-screen app. They open on your desktop, and macOS switches you there, like any other app. ScreenInk shows a Dock icon only while one of them is open. The drawing overlay still works over full-screen apps.
- **Update Available** is now bold at the top of the menu, so it is easy to spot.
- Releases are now built and verified locally and published to GitHub Releases. Pushing a tag no longer starts a GitHub Actions run, which failed (and sent failure emails) when GitHub had no macOS runner free. The cloud build can still be started by hand.

## 1.2.0

- **Color** and **Thickness** menus in the menu bar menu. Pick a color (with swatches, keys 1 to 6 work while the menu is open) or a thickness from Fine (2 pt) to Heaviest (20 pt). The current choice is checked, and a custom size set with [ or ] while drawing is listed too.
- Menu choices and the keys while drawing stay in sync and are remembered.
- 1.1.0 users get this through **Update Available** in the menu.

## 1.1.0

- Update checks, like Desk Deck. ScreenInk asks GitHub for the latest release once a day and shows **Update Available** in the menu (and tints the menu bar icon) when there is one.
- One-click update: downloads the release from GitHub, verifies its checksum, bundle id, version and signature, replaces the app and reopens it. Any failed check leaves your copy untouched.
- **Check for Updates…** and **Check for Updates Automatically (Once a Day)** in the menu. Automatic checks are on by default and can be turned off.
- The update check is the only network access. Nothing about you or your Mac is sent.
- Note for 1.0.0 users: 1.0.0 has no update check, so download 1.1.0 from the Releases page once. Later versions arrive through the menu.

## 1.0.0

First public release.

- Press the shortcut (default Control-Option-Shift-D) once for an arrow, twice for a box, a third time to cancel.
- Drag one shape. It stays on screen, click-through, until your next click anywhere.
- Keys while drawing: 1 to 6 color, [ and ] thickness, A arrow, B or R box, C clear, Command-Z undo, Esc cancel. Hold Shift to snap arrows to 45 degrees and make square boxes.
- The hint shows the tool, color and thickness. Color and thickness are remembered.
- Works across all your displays, over full-screen apps and in every Space.
- Change the shortcut from the menu bar. Open at Login (off by default). About ScreenInk.
- Focus goes back to the app you were using when you finish or cancel.
- Universal app for Apple silicon and Intel, macOS 13 or later. No network, no account, no permissions.
