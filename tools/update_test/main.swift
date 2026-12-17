// Headless end-to-end test of the updater against the real GitHub release.
// Installs the latest published ScreenInk into a temporary folder (never the
// real app), and checks that a bad release leaves the destination untouched.
//
//   swiftc -swift-version 5 -o build/update-test Source/Logic.swift Source/Windows.swift Source/Updater.swift tools/update_test/main.swift
//   ./build/update-test

import AppKit

let fm = FileManager.default
let root = fm.temporaryDirectory.appendingPathComponent("screenink-update-test-\(UUID().uuidString)")
let dest = root.appendingPathComponent("ScreenInk.app")
try! fm.createDirectory(at: dest.appendingPathComponent("Contents"), withIntermediateDirectories: true)
try! Data("placeholder".utf8).write(to: dest.appendingPathComponent("Contents/marker"))

var failures = 0
func check(_ ok: Bool, _ name: String) { print(ok ? "ok   \(name)" : "FAIL \(name)"); if !ok { failures += 1 } }

let updater = Updater()
let apiData = try! Data(contentsOf: Update.apiURL)
guard case .success(let latest) = Update.parseRelease(apiData) else { print("FAIL parse live release"); exit(1) }
check(true, "live release parses: \(latest.version)")

// 1. A release whose checksum file name doesn't match its version: must fail, destination untouched.
let wrong = Release(version: Version("9.9.9")!, pageURL: latest.pageURL, zipURL: latest.zipURL, checksumURL: latest.checksumURL)
var step = 0
updater.install(wrong, into: dest, bundleID: "com.runtuck.screenink", relaunch: false, failed: { why in
    check(why == "Couldn't read the release checksum.", "mismatched release refused (\(why))")
    check(fm.fileExists(atPath: dest.appendingPathComponent("Contents/marker").path), "destination untouched")
    step = 1
}, installed: { check(false, "mismatched release must not install"); step = 1 })
while step == 0 { RunLoop.main.run(until: Date().addingTimeInterval(0.1)) }

// 2. Wrong bundle id expected: downloads and verifies the hash, then refuses.
updater.install(latest, into: dest, bundleID: "com.example.other", relaunch: false, failed: { why in
    check(why == "The download wasn't the expected ScreenInk version.", "wrong bundle id refused (\(why))")
    check(fm.fileExists(atPath: dest.appendingPathComponent("Contents/marker").path), "destination still untouched")
    step = 2
}, installed: { check(false, "wrong bundle id must not install"); step = 2 })
while step == 1 { RunLoop.main.run(until: Date().addingTimeInterval(0.1)) }

// 3. The real thing.
updater.install(latest, into: dest, bundleID: "com.runtuck.screenink", relaunch: false, failed: { why in
    check(false, "install failed: \(why)"); step = 3
}, installed: {
    let info = NSDictionary(contentsOf: dest.appendingPathComponent("Contents/Info.plist"))
    check(info?["CFBundleShortVersionString"] as? String == latest.version.description, "installed version \(latest.version)")
    check(!fm.fileExists(atPath: dest.appendingPathComponent("Contents/marker").path), "old copy replaced")
    step = 3
})
while step == 2 { RunLoop.main.run(until: Date().addingTimeInterval(0.1)) }

try? fm.removeItem(at: root)
print(failures == 0 ? "update test passed" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
