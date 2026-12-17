# AGENTS.md

Notes for AI coding agents (and humans) working on ScreenInk. Start with `README.md`.

- Stack: Swift + AppKit, no Xcode project and no dependencies. `./build.sh` (install), `./build.sh test`, `./build.sh release`.
- Keep pure logic (shortcut rules, settings validation, geometry) in `Source/Logic.swift` with tests in `Tests/main.swift`.
- Keep it small and private: the only network code is the GitHub update check in Source/Updater.swift (no identifiers, no analytics; downloads only from github.com hosts, checksum verified, any failure leaves the app untouched). No other network code, no new permissions (Accessibility, Screen Recording, Input Monitoring).
- Release builds are ad-hoc signed and not notarized. Version lives in `build.sh` (`VERSION`, `BUILD`) and `CHANGELOG.md`.
- `-D SNAPSHOT` builds add test logging and overlay PNG snapshots (`SCREENINK_SNAPSHOT_DIR`). Never ship them.
- `tools/update_test`: headless updater test against the live GitHub release, installing into a temp folder only (build command in its header).
- `tools/render_menu`: renders a picture of the menu offscreen with the real Color and Thickness rows (build command in its header). Use it instead of opening the real menu.
- Every window except the drawing overlay goes through `Source/Windows.swift` (normal level, desktop Space only, regular activation policy while open) so it never opens over a full-screen app. The overlay is the exception on purpose. `Tests/windows` checks this.
