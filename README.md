# ScreenInk

Draw arrows and boxes right on your Mac's screen. Press a shortcut, drag, and point at the thing you are talking about. Great for screen shares, recordings and quick demos.

ScreenInk lives in the menu bar. No Dock icon, no windows, no account.

![ScreenInk drawing an arrow and boxes over a dashboard](docs/screenshot.png)

## Download

Get the latest `ScreenInk-x.y.z.zip` from [Releases](https://github.com/runtuck/ScreenInk/releases). It is a universal app for Apple silicon and Intel Macs and needs macOS 13 Ventura or later.

To check the download, compare its checksum with the `.sha256` file on the release page:

```sh
shasum -a 256 ~/Downloads/ScreenInk-x.y.z.zip
```

## Install

1. Unzip it and drag **ScreenInk.app** into your **Applications** folder.
2. Open it. The first time, macOS says it "can't be verified" (or "cannot be opened because Apple cannot check it"). That is expected: ScreenInk is free and is not notarized by Apple. Click **Done** (or **Cancel**).
3. Open **System Settings > Privacy & Security**, scroll down to the message about ScreenInk, and click **Open Anyway**. Confirm with your password or Touch ID, then click **Open**.

You only do this once. On macOS 13 and 14 you can also right-click ScreenInk.app, choose **Open**, then **Open** again.

Prefer Terminal? This removes the download quarantine flag instead:

```sh
xattr -dr com.apple.quarantine /Applications/ScreenInk.app
```

**Permissions:** none. ScreenInk does not need Accessibility, Screen Recording or Input Monitoring access.

## First launch

The first time you open ScreenInk a small welcome window appears on your desktop. It shows the shortcut, a **Try It Now** button that starts an arrow right away, and an **Open ScreenInk at login** checkbox (off unless you tick it). After that ScreenInk lives in the menu bar. **How to Use ScreenInk…** in the menu brings the window back.

## Use

Press **Control-Option-Shift-D** (shown as ⌃⌥⇧D).

| Press | What happens |
| --- | --- |
| Shortcut once | Arrow mode. Click where the arrow should point, then drag out the tail. |
| Shortcut twice | Box mode. Drag from corner to corner. |
| Shortcut a third time | Cancel. |

One drag draws one shape. The shape stays on screen and you can keep working (clicks pass through it). **Your next click anywhere clears everything.** Press the shortcut again to add another shape before clicking.

Keys while the overlay is up:

| Key | Action |
| --- | --- |
| 1 to 6 | Color: red, orange, yellow, green, blue, white |
| [ and ] | Thinner or thicker (2 to 20 pt) |
| Shift (hold while dragging) | Arrows snap to 45 degrees, boxes become squares |
| A | Arrow |
| B or R | Box |
| C | Clear all shapes |
| Command-Z | Undo the last shape |
| Esc | Cancel and clear |

The hint at the top of the screen shows the tool, color and thickness, for example `Arrow · Red · 5 pt · press again for Box`. ScreenInk remembers your color and thickness.

![The hint at the top of the screen while drawing](docs/hint.png)

It works on every display, over full-screen apps and in every Space. Keyboard focus goes back to the app you were using when you finish.

## Change the shortcut

Click the ScreenInk icon in the menu bar, choose **Change Shortcut…** and press the new combination. It needs Control, or Option together with Command, or a function key on its own (F1 to F20). Esc cancels. If the menu says **Shortcut unavailable, choose another**, pick a different combination.

## Color and thickness from the menu

Click the ScreenInk icon in the menu bar. Both lists are right in the menu:

- **Color**: Red, Orange, Yellow, Green, Blue and White, each with a swatch. The current one has a checkmark. While the menu is open you can also press 1 to 6.
- **Thickness**: Fine (2 pt), Thin (3 pt), Medium (5 pt), Thick (8 pt), Extra Thick (12 pt) and Heaviest (20 pt). If you set another size with [ or ] while drawing, it is listed too, checked.

These are ordinary menu items, so they also work with the keyboard, VoiceOver and menu bar organizers that show ScreenInk's menu inside their own.

The menu and the keys while drawing change the same settings, and ScreenInk remembers them.

ScreenInk's windows (Change Shortcut, About, update messages) open on your desktop, never on top of a full-screen app; macOS switches you to the desktop while one is open, and ScreenInk shows a Dock icon until you close it. Drawing still works over full-screen apps.

The menu also has **Open at Login** (off until you turn it on) and **About ScreenInk**.

## Updates

ScreenInk checks GitHub for a newer release once a day. When one is out, the menu bar icon turns red and the menu shows **Update Available: x.y.z…**. Choose it, then **Update**: ScreenInk downloads the release from GitHub, checks it against the release checksum, its bundle id, version and signature, replaces itself and reopens. If any check fails, nothing is changed and you can download the release by hand instead.

- **Check for Updates…** checks right now.
- **Check for Updates Automatically (Once a Day)** is on by default. Click it to turn automatic checks off.
- The line under it shows the result of the last check.

If ScreenInk is running from somewhere it can't write to (for example straight from Downloads), the update button opens the release page instead.

## Open at Login

Use **Open at Login** in the ScreenInk menu. If it shows **Needs Approval in System Settings**, click it and switch ScreenInk on in **System Settings > General > Login Items**.

If you added ScreenInk to **Open at Login** in System Settings yourself (or an early version was added that way), that entry is separate from the menu's checkbox and macOS doesn't let ScreenInk see it without extra permissions. So the menu can show Open at Login unchecked while ScreenInk still opens at login. To tidy up: open **System Settings > General > Login Items**, remove ScreenInk from the **Open at Login** list with the minus button, then turn on **Open at Login** from the ScreenInk menu if you want it.

## Uninstall

1. Click the menu bar icon and choose **Quit ScreenInk**.
2. If you turned on Open at Login, turn it off first, and remove ScreenInk from System Settings > General > Login Items if it is listed there.
3. Drag ScreenInk.app from Applications to the Trash.
4. Optional, removes its settings:

```sh
defaults delete com.runtuck.screenink
```

## Privacy

- The update check is the only network access. Once a day (or when you choose **Check for Updates…**) ScreenInk asks `api.github.com` for the latest release of `runtuck/ScreenInk`. No cookies, no identifiers, nothing about you or your Mac is sent. Updates are only downloaded from GitHub when you click **Update**. Turn the check off with **Check for Updates Automatically** in the menu.
- No account, no analytics, no tracking.
- Nothing is recorded. It does not capture your screen or your keystrokes. It only sees its own shortcut and the clicks on its own overlay, and it only notices that you clicked somewhere else so it can clear the drawing.
- The only things it saves are your shortcut, color, thickness, the automatic update setting and the time of the last check, in its own preferences (`com.runtuck.screenink`).

## Build from source

You need the Xcode Command Line Tools (`xcode-select --install`). From the repository root:

```sh
./build.sh            # build for this Mac and install to ~/Applications
./build.sh test       # run the unit tests
./build.sh release    # universal build, no install: dist/ScreenInk-<version>.zip and .sha256
```

The app is one small Swift/AppKit program:

- `Source/main.swift`: menu bar app, global shortcut (Carbon hot key), overlay windows
- `Source/Canvas.swift`: drawing, the hint, mouse and key input
- `Source/Logic.swift`: shortcut rules, settings validation and drawing math (unit tested in `Tests/main.swift`)
- `tools/render_frames/`: renders overlay frames offscreen with the app's own drawing code (used for the screenshots and the video)

Releases are built with `./build.sh release` (universal zip plus `.sha256`) from the tagged commit and published as a GitHub Release. A cloud build (`.github/workflows/release.yml`) can also be started by hand from the Actions tab. Builds are ad-hoc signed only; they are not notarized.

## License

[MIT](LICENSE). Free and open source.
