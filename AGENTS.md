# AGENTS.md

Notes for AI coding agents (and humans) working on ScreenInk. Start with `README.md`.

- Stack: Swift + AppKit, no Xcode project and no dependencies. `./build.sh` (install), `./build.sh test`, `./build.sh release`.
- Keep pure logic (shortcut rules, settings validation, geometry) in `Source/Logic.swift` with tests in `Tests/main.swift`.
- Keep it small and private: no network code, no file writes, no new permissions (Accessibility, Screen Recording, Input Monitoring).
- Release builds are ad-hoc signed and not notarized. Version lives in `build.sh` (`VERSION`, `BUILD`) and `CHANGELOG.md`.
- `-D SNAPSHOT` builds add test logging and overlay PNG snapshots (`SCREENINK_SNAPSHOT_DIR`). Never ship them.
