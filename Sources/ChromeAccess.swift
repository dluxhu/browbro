import AppKit

/// Gates access to a Chromium browser's (TCC-protected) data folder and helps the
/// user grant it — scoped to just that folder, never Full Disk Access.
@MainActor
enum ChromeAccess {
    /// The Chromium browsers that are installed, in `ChromiumBrowser.all` order.
    static var installedBrowsers: [ChromiumBrowser] {
        ChromiumBrowser.all.filter { BrowserLauncher.appURL(of: $0) != nil }
    }

    /// True only if we can actually read Local State (i.e. access is granted).
    static func canReadLocalState(_ browser: ChromiumBrowser) -> Bool {
        guard BrowserLauncher.appURL(of: browser) != nil else { return false }
        return (try? Data(contentsOf: browser.localStateURL)) != nil
    }

    /// Ask the user to grant access to *just* the browser's data folder via an open panel.
    /// Returns true if Local State became readable afterwards.
    @discardableResult
    static func requestAccess(_ browser: ChromiumBrowser) -> Bool {
        let folder = browser.dataFolder
        let panel = NSOpenPanel()
        panel.message = "Select your \(browser.label) folder (“\(folder.lastPathComponent)”) so BrowBro can read your profile list. This grants access to only this folder — not your whole disk."
        panel.prompt = "Grant Access"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        // Open at the parent folder so the data folder is right there to pick.
        panel.directoryURL = folder.deletingLastPathComponent()

        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return false }

        _ = url.startAccessingSecurityScopedResource()
        return canReadLocalState(browser)
    }

    /// Fallback only: Full Disk Access (broader). Used if scoped access is refused.
    static func openFullDiskAccessSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }
}
