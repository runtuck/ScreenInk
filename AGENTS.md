# AGENTS.md

Notes for AI coding agents (and humans) working on ScreenInk. Start with `README.md`.

- Stack: Swift + AppKit, no Xcode project and no dependencies. `./build.sh` (install), `./build.sh test`, `./build.sh release`.
- Keep pure logic (shortcut rules, settings validation, geometry) in `Source/Logic.swift` with tests in `Tests/main.swift`.
- Keep it small and private: the only network code is the GitHub update check in Source/Updater.swift (no identifiers, no analytics; downloads only from github.com hosts, checksum verified, any failure leaves the app untouched). No other network code, no new permissions (Accessibility, Screen Recording, Input Monitoring).
- Release builds are ad-hoc signed and not notarized. Version lives in `build.sh` (`VERSION`, `BUILD`) and `CHANGELOG.md`.
- `-D SNAPSHOT` builds add test logging and overlay PNG snapshots (`SCREENINK_SNAPSHOT_DIR`). Never ship them.
- `tools/update_test`: headless updater test against the live GitHub release, installing into a temp folder only (build command in its header).
- `tools/render_menu`: renders a picture of the menu offscreen with the real Color and Thickness items (build command in its header). Use it instead of opening the real menu.
- Every window except the drawing overlay goes through `Source/Windows.swift` (normal level, desktop Space only, regular activation policy while open) so it never opens over a full-screen app. The overlay is the exception on purpose. `Tests/windows` checks this.

## Releasing

1. Bump `VERSION` and `BUILD` in `build.sh`, add the `CHANGELOG.md` section, commit, tag `vX.Y.Z`.
2. `./build.sh release` from the tagged commit (clean tree): runs the tests, builds the universal zip and its `.sha256`.
3. Push `main` and the tag, then `gh release create vX.Y.Z --verify-tag --title "ScreenInk X.Y.Z" --notes "<CHANGELOG section>" dist/ScreenInk-X.Y.Z.zip dist/ScreenInk-X.Y.Z.zip.sha256`.
4. Download both files back from the release and check `shasum -a 256 -c`.

Tag pushes do not start GitHub Actions: macOS runners were often unavailable, and a run GitHub cancels can't skip itself, so it emailed failures. The workflow is manual only (`workflow_dispatch`).
- `tools/render_welcome`: renders the first-run window offscreen (build command in its header). Prefer offscreen renders and headless tests to on-screen testing; ask Tucker before any on-screen test.
- Menu items must stay plain NSMenuItems (no custom views): menu bar organizers like MenuStack re-show the menu through Accessibility and copy titled items only. `Tests/menu` checks this.
