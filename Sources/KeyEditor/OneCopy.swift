import AppKit

/// Only one copy of the app runs at a time. Two copies (say, one in a build folder and one in
/// Applications) would each switch on every tap, undoing each other. A second copy asks the
/// running one to show its window, then quits.
@MainActor
enum OneCopy {
    /// Posted by a second copy; the running copy shows its window.
    static let showWindow = Notification.Name("org.keyeditor.app.showWindow")

    /// Another copy of this app that is already running.
    static func other() -> NSRunningApplication? {
        guard let id = Bundle.main.bundleIdentifier else { return nil }
        let me = ProcessInfo.processInfo.processIdentifier
        return NSRunningApplication.runningApplications(withBundleIdentifier: id)
            .first { $0.processIdentifier != me && !$0.isTerminated }
    }

    /// Asks the running copy to show its window, and quits this one.
    static func handOver(to running: NSRunningApplication) {
        Log.write("launch: another copy is already running (\(running.bundleURL?.path ?? "?")); "
            + "asked it to show its window, quitting")
        DistributedNotificationCenter.default().postNotificationName(
            showWindow, object: nil, userInfo: nil, deliverImmediately: true)
        NSApp.terminate(nil)
    }
}
