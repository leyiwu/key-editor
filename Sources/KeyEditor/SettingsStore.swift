import AppKit
import Combine
import KeyEditorCore

/// The settings, saved as JSON in the app's preferences, plus what the settings window shows
/// about the Mac: the enabled input sources and the system shortcut.
@MainActor
final class SettingsStore: NSObject, ObservableObject {
    private static let key = "settings"

    @Published var settings: Settings {
        didSet {
            guard settings != oldValue else { return }
            UserDefaults.standard.set(settings.encoded(), forKey: Self.key)
            onChange?()
        }
    }
    @Published private(set) var sources: [InputSourceInfo] = []
    @Published private(set) var shortcut = SystemShortcut.defaultSelectPrevious
    /// Called after every change to `settings`.
    var onChange: (() -> Void)?

    /// `pretending` stands in for the Mac's own input sources (`--snapshot … --second`).
    init(pretending sources: [InputSourceInfo]? = nil) {
        settings = Settings.load(from: UserDefaults.standard.data(forKey: Self.key))
        super.init()
        if let sources {
            self.sources = sources
            shortcut = SystemShortcuts.selectPrevious()
            return
        }
        refreshSystemState()
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(enabledSourcesChanged), name: InputSources.enabledChanged,
            object: nil, suspensionBehavior: .deliverImmediately
        )
    }

    /// The two sides as they will be used: the chosen source, or the automatic pick.
    var english: InputSourceInfo? { SourcePicker.english(in: sources, preferred: settings.englishSourceID) }
    var second: InputSourceInfo? { SourcePicker.second(in: sources, settings: settings) }

    func refreshSystemState() {
        sources = InputSources.enabled()
        shortcut = SystemShortcuts.selectPrevious()
    }

    @objc private func enabledSourcesChanged() {
        refreshSystemState()
    }
}

extension SourcePicker {
    /// The second language's source for these settings. Between several, the order in System
    /// Settings → General → Language & Region decides.
    static func second(in sources: [InputSourceInfo], settings: Settings) -> InputSourceInfo? {
        second(in: sources, preferred: settings.secondSourceID, preferredLanguages: Locale.preferredLanguages)
    }
}
