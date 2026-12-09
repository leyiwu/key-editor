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

    override init() {
        settings = Settings.load(from: UserDefaults.standard.data(forKey: Self.key))
        super.init()
        refreshSystemState()
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(enabledSourcesChanged), name: InputSources.enabledChanged,
            object: nil, suspensionBehavior: .deliverImmediately
        )
    }

    /// The two sides as they will be used: the chosen source, or the automatic pick.
    var english: InputSourceInfo? { SourcePicker.english(in: sources, preferred: settings.englishSourceID) }
    var chinese: InputSourceInfo? { SourcePicker.chinese(in: sources, preferred: settings.chineseSourceID) }

    func refreshSystemState() {
        sources = InputSources.enabled()
        shortcut = SystemShortcuts.selectPrevious()
    }

    @objc private func enabledSourcesChanged() {
        refreshSystemState()
    }
}
