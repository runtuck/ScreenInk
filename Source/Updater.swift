// Update check and in-place update, modeled on Desk Deck.
//
// The only network traffic in ScreenInk. It asks the GitHub Releases API for
// runtuck/ScreenInk's latest release (no cookies, no cache, nothing about the
// user or this Mac). Installing downloads that release's zip and .sha256 from
// github.com, checks the hash, the bundle id, the version and the signature,
// then swaps the app in place. Any failure leaves the current copy untouched.

import AppKit
import CryptoKit

final class Updater: NSObject, URLSessionTaskDelegate {
    private let defaults = UserDefaults.standard
    private let autoKey = "autoCheckUpdates"
    private let checkedKey = "lastUpdateCheck"
    private let checkedByKey = "lastUpdateCheckVersion"   // the ScreenInk version that ran that check

    let current = Version(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")

    private(set) var available: Release?
    private(set) var isChecking = false
    private(set) var isInstalling = false
    private(set) var lastError: String?
    var onChange: (() -> Void)?

    private var timer: Timer?
    private lazy var session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.urlCache = nil
        c.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        c.httpCookieStorage = nil
        c.httpShouldSetCookies = false
        c.urlCredentialStorage = nil
        c.timeoutIntervalForRequest = 8
        c.timeoutIntervalForResource = 180
        c.tlsMinimumSupportedProtocolVersion = .TLSv12
        return URLSession(configuration: c, delegate: self, delegateQueue: .main)
    }()

    /// On by default, like Desk Deck.
    var auto: Bool {
        get { defaults.object(forKey: autoKey) as? Bool ?? true }
        set {
            defaults.set(newValue, forKey: autoKey)
            onChange?()
            checkIfDue()
        }
    }

    private var lastChecked: Double? {
        get {
            guard let v = defaults.object(forKey: checkedKey) as? Double, v.isFinite,
                  Update.storedCheckIsValid(checkedBy: defaults.string(forKey: checkedByKey), running: current) else { return nil }
            return v
        }
        set {
            defaults.set(newValue, forKey: checkedKey)
            defaults.set(current?.description, forKey: checkedByKey)
        }
    }

    func start() {
        // A few seconds after launch, then hourly; each one only checks if a day has passed.
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in self?.checkIfDue() }
        let t = Timer(timeInterval: Update.retry, repeats: true) { [weak self] _ in self?.checkIfDue() }
        t.tolerance = 300
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func checkIfDue() {
        guard !isChecking, !isInstalling,
              Update.isDue(auto: auto, lastChecked: lastChecked, now: Date().timeIntervalSince1970) else { return }
        check { _ in }   // silent: the menu shows "Update Available" if there is one
    }

    // MARK: Status line (Desk Deck's wording)

    var statusText: String {
        if isInstalling { return "Updating…" }
        if isChecking { return "Checking…" }
        if let available { return "Version \(available.version) is available." }
        if let lastError { return lastError }
        guard let last = lastChecked else { return auto ? "Not checked yet." : "Automatic checks are off." }
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        f.doesRelativeDateFormatting = true
        let when = f.string(from: Date(timeIntervalSince1970: last))
        return auto ? "Up to date (checked \(when))." : "Automatic checks are off."
    }

    // MARK: Check

    /// Calls back with the newer release, nil when up to date, or an error message.
    func check(_ done: @escaping (Result<Release?, UpdateFailure>) -> Void) {
        guard !isChecking else { return }
        isChecking = true
        onChange?()
        var req = URLRequest(url: Update.apiURL)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue(Update.userAgent, forHTTPHeaderField: "User-Agent")
        session.dataTask(with: req) { [weak self] data, response, error in
            guard let self else { return }
            self.isChecking = false
            let now = Date().timeIntervalSince1970
            let result: Result<Release?, UpdateFailure>
            if error != nil {
                result = .failure(UpdateFailure("Couldn't reach GitHub."))
            } else if let http = response as? HTTPURLResponse, http.statusCode == 200,
                      http.url?.host == Update.apiURL.host, let data {
                switch Update.parseRelease(data) {
                case .success(let r):
                    result = .success(Update.isNewer(r.version, than: self.current) ? r : nil)
                case .failure(let e):
                    result = .failure(UpdateFailure(e.message))
                }
            } else {
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                result = .failure(UpdateFailure("Couldn't check: GitHub answered \(code)."))
            }
            switch result {
            case .success(let r):
                self.available = r
                self.lastError = nil
                self.lastChecked = now
            case .failure(let f):
                self.lastError = f.message
                self.lastChecked = Update.checkedAfterFailure(now: now)   // try again in an hour
            }
            self.onChange?()
            done(result)
        }.resume()
    }

    // Never follow a redirect off GitHub's own hosts.
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(Update.isAllowedDownload(request.url) ? request : nil)
    }

    // MARK: Install

    /// Where this copy lives, if ScreenInk can replace itself there.
    var canInstallInPlace: Bool {
        let app = Bundle.main.bundleURL
        guard app.pathExtension == "app", !app.path.contains("/AppTranslocation/") else { return false }
        return FileManager.default.isWritableFile(atPath: app.deletingLastPathComponent().path)
    }

    /// Downloads, checks and installs `release`, then reopens ScreenInk. On failure nothing is changed.
    func install(_ release: Release, into destination: URL = Bundle.main.bundleURL,
                 bundleID: String? = Bundle.main.bundleIdentifier, relaunch: Bool = true,
                 failed: @escaping (String) -> Void, installed: (() -> Void)? = nil) {
        guard !isInstalling, destination != Bundle.main.bundleURL || canInstallInPlace, let bundleID else { return }
        isInstalling = true
        onChange?()
        let fail: (String) -> Void = { [weak self] why in
            self?.isInstalling = false
            self?.onChange?()
            failed(why)
        }

        let fm = FileManager.default
        let work: URL
        do {
            work = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask,
                              appropriateFor: destination, create: true)
        } catch {
            return fail("Couldn't make a temporary folder.")
        }

        fetchText(release.checksumURL) { [weak self] text in
            guard let self else { return }
            guard let text, let expected = Update.parseChecksum(text, fileName: Update.zipName(release.version)) else {
                try? fm.removeItem(at: work)
                return fail("Couldn't read the release checksum.")
            }
            var req = URLRequest(url: release.zipURL)
            req.setValue(Update.userAgent, forHTTPHeaderField: "User-Agent")
            self.session.downloadTask(with: req) { tmp, response, error in
                guard error == nil, let tmp, let http = response as? HTTPURLResponse, http.statusCode == 200,
                      Update.isAllowedDownload(http.url) else {
                    try? fm.removeItem(at: work)
                    return DispatchQueue.main.async { fail("Couldn't download the update.") }
                }
                // The temporary file is deleted when this handler returns, so move it first.
                let zip = work.appendingPathComponent(Update.zipName(release.version))
                do { try fm.moveItem(at: tmp, to: zip) } catch {
                    try? fm.removeItem(at: work)
                    return DispatchQueue.main.async { fail("Couldn't save the download.") }
                }
                DispatchQueue.global(qos: .userInitiated).async {
                    let outcome = Self.verifyAndSwap(zip: zip, work: work, expectedHash: expected, version: release.version,
                                                     bundleID: bundleID, destination: destination)
                    try? fm.removeItem(at: work)
                    DispatchQueue.main.async {
                        if let why = outcome { return fail(why) }
                        self.isInstalling = false
                        installed?()
                        if relaunch { Self.relaunch(version: release.version) }
                    }
                }
            }.resume()
        }
    }

    private func fetchText(_ url: URL, _ done: @escaping (String?) -> Void) {
        var req = URLRequest(url: url)
        req.setValue(Update.userAgent, forHTTPHeaderField: "User-Agent")
        session.dataTask(with: req) { data, response, error in
            guard error == nil, let http = response as? HTTPURLResponse, http.statusCode == 200,
                  Update.isAllowedDownload(http.url), let data, data.count <= 1024 else { return done(nil) }
            done(String(data: data, encoding: .utf8))
        }.resume()
    }

    /// Runs off the main thread. Returns nil on success or the reason it stopped.
    private static func verifyAndSwap(zip: URL, work: URL, expectedHash: String, version: Version,
                                      bundleID: String, destination: URL) -> String? {
        let fm = FileManager.default
        guard let size = (try? fm.attributesOfItem(atPath: zip.path))?[.size] as? Int else {
            return "Couldn't read the download."
        }
        guard size <= Update.maxZipBytes else { return "The download was too large." }
        guard let data = try? Data(contentsOf: zip) else { return "Couldn't read the download." }
        let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        guard hash == expectedHash else { return "The download didn't match its checksum." }

        let unpacked = work.appendingPathComponent("unpacked")
        guard run("/usr/bin/ditto", ["-x", "-k", zip.path, unpacked.path]) else { return "Couldn't unzip the update." }
        guard let items = try? fm.contentsOfDirectory(atPath: unpacked.path), items == ["ScreenInk.app"] else {
            return "The download wasn't the ScreenInk app."
        }
        let app = unpacked.appendingPathComponent("ScreenInk.app")
        let values = try? app.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey])
        guard values?.isSymbolicLink == false, values?.isDirectory == true,
              let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist")),
              info["CFBundleIdentifier"] as? String == bundleID,
              info["CFBundleShortVersionString"] as? String == version.description else {
            return "The download wasn't the expected ScreenInk version."
        }
        guard run("/usr/bin/codesign", ["--verify", "--strict", "--deep", app.path]) else {
            return "The download's signature didn't check out."
        }
        // Atomic swap. If it fails, the current copy stays where it is; in the rare case
        // macOS reports it left the original somewhere else, put it back.
        do {
            _ = try fm.replaceItemAt(destination, withItemAt: app)
        } catch {
            let nsError = error as NSError
            if let moved = nsError.userInfo["NSFileOriginalItemLocationKey"] as? URL,
               !fm.fileExists(atPath: destination.path) {
                try? fm.moveItem(at: moved, to: destination)
            }
            return "Couldn't replace ScreenInk: \(error.localizedDescription)"
        }
        return nil
    }

    private static func run(_ tool: String, _ args: [String]) -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return false }
        p.waitUntilExit()
        return p.terminationStatus == 0
    }

    /// Waits for this process to quit, then opens the new copy. Paths are passed as arguments, never in the script.
    private static func relaunch(version: Version) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "while /bin/kill -0 \"$1\" 2>/dev/null; do /bin/sleep 0.2; done; /usr/bin/open \"$2\"",
                       "sh", String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath]
        do {
            try p.run()
        } catch {
            // Installed, but nothing will reopen it: say so before quitting.
            let a = NSAlert()
            a.messageText = "ScreenInk \(version) is installed"
            a.informativeText = "Open ScreenInk again from your Applications folder to start using it."
            Windows.run(a)
        }
        NSApp.terminate(nil)
    }
}

struct UpdateFailure: Error {
    let message: String
    init(_ message: String) { self.message = message }
}
