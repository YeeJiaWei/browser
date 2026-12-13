import AppKit

enum SingleInstance {
    static var isTestHost: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    // Returns another Ora that runs as a normal app under this bundle identifier.
    static func runningInstance() -> NSRunningApplication? {
        guard let bundleID = Bundle.main.bundleIdentifier else { return nil }
        let ownPID = ProcessInfo.processInfo.processIdentifier
        return NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .first { $0.processIdentifier != ownPID && !$0.isTerminated && $0.activationPolicy == .regular }
    }

    // Keeps the test host out of the Dock, and hands a second launch over to the running Ora.
    static func enforce() {
        if isTestHost {
            NSApplication.shared.setActivationPolicy(.accessory)
            return
        }
        if let running = runningInstance() {
            running.activate()
            exit(0)
        }
    }
}
