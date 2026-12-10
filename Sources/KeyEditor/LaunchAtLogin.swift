import AppKit
import ServiceManagement

/// Launch at Login, through macOS's own login items (System Settings → General → Login Items).
/// Both the menu and the settings window show it, so both read and change it here.
@MainActor
final class LaunchAtLogin: ObservableObject {
    @Published private var enabled: Bool
    /// Called after it changes, from either place or from System Settings (seen by `refresh`).
    var onChange: (() -> Void)?

    init() {
        enabled = Self.isEnabled
    }

    /// Setting it registers or unregisters the app with macOS. If macOS refuses, it stays as it
    /// was, with a beep and a log line.
    var isOn: Bool {
        get { enabled }
        set { change(to: newValue) }
    }

    /// Reads it again: it can also be changed in System Settings.
    func refresh() {
        let now = Self.isEnabled
        guard now != enabled else { return }
        enabled = now
        onChange?()
    }

    private func change(to on: Bool) {
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            Log.write("launch at login \(on ? "on" : "off")")
        } catch {
            Log.write("launch at login change failed: \(error.localizedDescription)")
            NSSound.beep()
        }
        objectWillChange.send() // a refused change still redraws the switch in its real state
        refresh()
    }

    private static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }
}
