import AppKit
import os

// Default level, so `log show` keeps the lines (it drops .info).
private let launchLog = Logger(subsystem: "so.aca.browbro", category: "launch")

/// Opens URLs in browsers — including a specific Chrome profile.
enum BrowserLauncher {

    /// Open a URL in an arbitrary browser app bundle.
    static func open(_ url: URL, withAppAt appURL: URL, completion: ((Error?) -> Void)? = nil) {
        let config = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.open([url], withApplicationAt: appURL, configuration: config) { _, error in
            completion?(error)
        }
    }

    /// The Google Chrome app bundle, if installed.
    static func chromeAppURL() -> URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.google.Chrome")
    }

    /// Open a URL by invoking the browser's *binary* directly with launch flags.
    ///
    /// Flags like `--profile-directory` and `--incognito` are only honored as launch
    /// arguments — `NSWorkspace.open` can't deliver them to a running app. These
    /// browsers dedupe to their running instance, so this opens the right window
    /// whether or not the browser is already open (verified live for Chrome and
    /// Firefox — ADR-0001). The binary comes from the bundle's CFBundleExecutable.
    @discardableResult
    static func open(_ url: URL, withBinaryOfAppAt appURL: URL, flags: [String]) -> Bool {
        guard let binary = Bundle(url: appURL)?.executableURL else { return false }
        let process = Process()
        process.executableURL = binary
        process.arguments = flags + [url.absoluteString]
        do {
            try process.run()
            return true
        } catch {
            return false
        }
    }

    /// Launch a resolved target (browser, Chrome profile, or a Private Window
    /// variant of either) with a URL.
    static func launch(_ target: LaunchTarget, url: URL) {
        var flags: [String] = []
        if case .chromeProfile(let directory) = target.kind {
            flags.append("--profile-directory=\(directory)")
        }
        if let privateFlag = target.privateFlag {
            flags.append(privateFlag)
        }
        guard Preferences.openInCurrentSpace else { return open(url, target: target, flags: flags) }
        let displayOnly = Preferences.currentDisplayOnly
        let active = SpaceWindows.activeDisplayFrame()
        let plan = SpaceWindows.plan(bundleID: target.bundleID, display: displayOnly ? active : nil, prefer: active)
        launchLog.log("\(target.id, privacy: .public): plan \(String(describing: plan), privacy: .public), display only \(displayOnly, privacy: .public), active display \(active.map { "\($0)" } ?? "none", privacy: .public)")
        if plan == .asIs { return open(url, target: target, flags: flags) }
        func fallback(_ plan: SpaceWindows.Plan) {
            launchLog.log("\(target.id, privacy: .public): fallback for \(String(describing: plan), privacy: .public), \(flags.isEmpty ? "no flags" : "flags", privacy: .public)")
            switch plan {
            case .raise, .newWindow: openNewWindow(url, target: target, flags: flags)
            case .asIs, .raiseOrAsIs: open(url, target: target, flags: flags)
            }
        }
        // Scripts cannot pick a Chrome profile or a private window: those use flags.
        if flags.isEmpty, BrowserScript.family(of: target.bundleID) != nil, let display = active {
            scriptQueue.async {
                // macOS asks once per browser; after an answer it does not ask again.
                let allowed = BrowserScript.mayControl(target.bundleID, ask: true)
                // The user can switch Spaces while the prompt is open: plan again.
                let now = allowed
                    ? SpaceWindows.plan(bundleID: target.bundleID, display: displayOnly ? display : nil, prefer: display)
                    : plan
                let opened = allowed && now != .asIs
                    && BrowserScript.open(url, in: target.bundleID, match: now.match, display: display)
                launchLog.log("\(target.id, privacy: .public): Automation \(allowed ? "allowed" : "not allowed", privacy: .public), plan now \(String(describing: now), privacy: .public), script \(opened ? "opened the link" : "not used or failed", privacy: .public)")
                if !opened { fallback(now) }
            }
            return
        }
        fallback(plan)
    }

    /// Opens a new window where the browser takes a flag for it, else as usual.
    private static func openNewWindow(_ url: URL, target: LaunchTarget, flags: [String]) {
        open(url, target: target, flags: flags + [newWindowFlag(for: target)].compactMap { $0 })
    }

    private static func open(_ url: URL, target: LaunchTarget, flags: [String]) {
        if flags.isEmpty {
            open(url, withAppAt: target.appURL)
        } else {
            open(url, withBinaryOfAppAt: target.appURL, flags: flags)
        }
    }

    /// Apple Events wait for the browser and the consent prompt: keep them off
    /// the main thread, one at a time (NSAppleScript is not thread-safe).
    private static let scriptQueue = DispatchQueue(label: "browbro.browser-script", qos: .userInitiated)

    /// The launch argument that opens a new window. Every Private-Window-capable
    /// browser (the Chromium and Firefox families) takes `--new-window`.
    private static func newWindowFlag(for target: LaunchTarget) -> String? {
        guard PrivateWindow.capability(for: target.bundleID) != nil else { return nil }
        // Firefox's --private-window takes the URL as its value and opens a window.
        // A second flag would open the link in a normal window.
        return target.privateFlag == "--private-window" ? nil : "--new-window"
    }
}
