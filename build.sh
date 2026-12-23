#!/bin/zsh
# Builds ScreenInk.app. Needs the Xcode Command Line Tools.
#
#   ./build.sh            build for this Mac and install to ~/Applications
#   ./build.sh release    universal build (Apple silicon + Intel), no install:
#                         dist/ScreenInk-<version>.zip and its .sha256
#   ./build.sh test       run the unit tests
#
# The app is ad-hoc signed only. It is not notarized.
set -euo pipefail
cd "$(dirname "$0")"

VERSION=1.2.4
BUILD=7
MIN_MACOS=13.0
MODE=${1:-install}
SOURCES=(Source/Logic.swift Source/Canvas.swift Source/StyleItems.swift Source/Windows.swift Source/Welcome.swift Source/Updater.swift Source/main.swift)
FRAMEWORKS=(-framework AppKit -framework Carbon -framework ServiceManagement)

run_tests() {
    mkdir -p build
    swiftc -swift-version 5 -o build/logic-tests Source/Logic.swift Tests/main.swift
    ./build/logic-tests
    swiftc -swift-version 5 -o build/window-tests Source/Windows.swift Source/Welcome.swift Tests/windows/main.swift -framework AppKit
    ./build/window-tests
    swiftc -swift-version 5 -o build/menu-tests Source/Logic.swift Source/Canvas.swift Source/StyleItems.swift Tests/menu/main.swift -framework AppKit
    ./build/menu-tests
}

compile() { # $1 = arch, $2 = output
    swiftc -swift-version 5 -O -target "$1-apple-macos$MIN_MACOS" -o "$2" "${SOURCES[@]}" "${FRAMEWORKS[@]}"
}

make_app() { # $@ = arches
    local app=build/ScreenInk.app
    rm -rf "$app" build/AppIcon.iconset
    mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build/AppIcon.iconset

    local bins=()
    for arch in "$@"; do
        compile "$arch" "build/ScreenInk-$arch"
        bins+=("build/ScreenInk-$arch")
    done
    lipo -create "${bins[@]}" -output "$app/Contents/MacOS/ScreenInk"

    # App icon from Source/icon.png (regenerate it with: swift Source/make_icon.swift Source/icon.png)
    for s in 16 32 128 256 512; do
        sips -z $s $s Source/icon.png --out build/AppIcon.iconset/icon_${s}x${s}.png >/dev/null
        sips -z $((s*2)) $((s*2)) Source/icon.png --out build/AppIcon.iconset/icon_${s}x${s}@2x.png >/dev/null
    done
    iconutil -c icns build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"

    cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>ScreenInk</string>
    <key>CFBundleDisplayName</key><string>ScreenInk</string>
    <key>CFBundleIdentifier</key><string>com.runtuck.screenink</string>
    <key>CFBundleExecutable</key><string>ScreenInk</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$BUILD</string>
    <key>NSHumanReadableCopyright</key><string>MIT License</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
    <key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
    plutil -lint "$app/Contents/Info.plist" >/dev/null

    # Ad-hoc signature only (no Apple Developer account).
    codesign --force --sign - "$app"
    codesign --verify --strict "$app"
}

case "$MODE" in
    test)
        run_tests
        ;;
    release)
        run_tests
        make_app arm64 x86_64
        mkdir -p dist
        zip="dist/ScreenInk-$VERSION.zip"
        rm -f "$zip" "$zip.sha256"
        ditto -c -k --keepParent build/ScreenInk.app "$zip"
        (cd dist && shasum -a 256 "ScreenInk-$VERSION.zip" > "ScreenInk-$VERSION.zip.sha256")
        lipo -archs build/ScreenInk.app/Contents/MacOS/ScreenInk
        cat "$zip.sha256"
        ;;
    install)
        make_app "$(uname -m)"
        mkdir -p ~/Applications
        rm -rf ~/Applications/ScreenInk.app
        cp -R build/ScreenInk.app ~/Applications/
        echo "Installed ~/Applications/ScreenInk.app"
        ;;
    *)
        echo "usage: ./build.sh [install|release|test]" >&2
        exit 2
        ;;
esac
