import AppKit
import Carbon
import KeyEditorCore

/// Ties the keyboard watch to the rules: a tapped key with an enabled rule performs its action.
/// The keyboard is watched only while the permission is given and the app is not paused.
@MainActor
final class Engine {
    enum State {
        case needsPermission, paused, running
        /// Permission given, but macOS still refused the event tap.
        case failed
    }

    private let store: SettingsStore
    private let watcher = KeyWatcher()
    private let switcher = Switcher()
    private var permitted = false
    private var tapFailed = false
    /// Called after anything that changes `state`.
    var onStateChange: (() -> Void)?

    init(store: SettingsStore) {
        self.store = store
        watcher.onTap = { [weak self] key in self?.tapped(key) }
    }

    var state: State {
        if !permitted { return .needsPermission }
        if store.settings.isPaused { return .paused }
        return tapFailed ? .failed : .running
    }

    func update(permitted: Bool) {
        self.permitted = permitted
        apply()
    }

    /// Call after the settings change.
    func apply() {
        watcher.maxTapDuration = store.settings.maxTapDuration
        if permitted && !store.settings.isPaused {
            if !watcher.isRunning { tapFailed = !watcher.start() }
        } else {
            watcher.stop()
            tapFailed = false
        }
        onStateChange?()
    }

    /// After a wake: a tap macOS switched off is turned back on, and a failed one is retried.
    func recheck() {
        watcher.ensureEnabled()
        if tapFailed { apply() }
    }

    private func tapped(_ key: ModifierKey) {
        guard let rule = store.settings.rule(for: key) else { return }
        // In a password field (or Terminal's Secure Keyboard Entry) macOS hides key presses from
        // every app but still shows modifiers, so Shift+H would look like a lone Shift.
        guard !IsSecureEventInputEnabled() else {
            Log.write("tap \(key.rawValue) ignored: secure input is on (password field)")
            return
        }
        switcher.perform(rule.action, trigger: key, settings: store.settings)
    }
}
