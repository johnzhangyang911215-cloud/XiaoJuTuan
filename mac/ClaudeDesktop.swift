import AppKit

// Query the running desktop application for this macOS login. No window text,
// notification contents, launches or network requests.
extension DesktopPresence {
    static var running: [NSRunningApplication] {
        NSRunningApplication.runningApplications(
            withBundleIdentifier: "com.anthropic.claudefordesktop"
        ).filter { !$0.isTerminated }
    }

    static func current() -> Self {
        let apps = running
        if apps.contains(where: { $0.isFinishedLaunching }) { return .open }
        return apps.isEmpty ? .missing : .starting
    }
}
