import AppKit
import KeyEditorCore

/// Switches the input source the way a person would: by pressing macOS's own "Select the
/// previous input source" shortcut (⌃Space unless changed). Selecting a Chinese, Japanese,
/// Korean or Vietnamese input method directly from another app changes the menu bar but often
/// not the app being typed in (see DEVELOPING.md); the shortcut takes macOS's normal path.
///
/// Letters still waiting in Pinyin's composition need nothing extra: when Pinyin is switched
/// away from, it types them out as they are ("hello" stays "hello").
@MainActor
final class Switcher: NSObject {
    /// Input sources, most recent first, as macOS reported them since launch.
    private var history: [String] = []
    /// Bumped on every switch, so a late check from an earlier one does nothing.
    private var generation = 0

    /// One switch and how to finish it if the shortcut does not land there.
    private struct Attempt {
        let target: InputSourceInfo
        let english: String
        let shortcut: SystemShortcut
        let summary: String
    }

    override init() {
        super.init()
        recordCurrent()
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(selectionChanged), name: InputSources.selectionChanged,
            object: nil, suspensionBehavior: .deliverImmediately
        )
    }

    func perform(_ action: SwitchAction, trigger: ModifierKey, settings: Settings) {
        let sources = InputSources.enabled()
        guard let english = SourcePicker.english(in: sources, preferred: settings.englishSourceID),
              let second = SourcePicker.second(in: sources, settings: settings) else {
            Log.write("tap \(trigger.rawValue): missing an input source; enabled: \(sources.map(\.id))")
            NSSound.beep()
            return
        }
        let current = InputSources.currentID()
        guard let targetID = SourcePicker.target(for: action, current: current, english: english.id, second: second.id),
              let target = sources.first(where: { $0.id == targetID }) else {
            Log.write("tap \(trigger.rawValue) → \(action.logName): already on \(current ?? "?")")
            return
        }
        let shortcut = SystemShortcuts.selectPrevious()
        let attempt = Attempt(
            target: target, english: english.id, shortcut: shortcut,
            summary: "tap \(trigger.rawValue) → \(action.logName): \(current ?? "?") → \(target.id)"
        )
        // The shortcut goes to the previous source. Use it unless that is known to be another one
        // (only possible with three or more sources).
        let previous = knownPrevious(of: current)
        guard shortcut.isEnabled, previous == nil || previous == target.id else {
            return selectDirectly(attempt)
        }
        generation += 1
        KeyPoster.press(shortcut)
        check(attempt, method: "shortcut \(shortcut.displayName)", fallBack: true)
    }

    /// Selects the target without relying on which source was previous.
    private func selectDirectly(_ attempt: Attempt) {
        generation += 1
        let target = attempt.target
        if target.isCJKV, attempt.shortcut.isEnabled, target.id != attempt.english {
            // Select the input method, step to the plain layout, and let the shortcut bring the
            // input method back the normal way, so the app being typed in really switches.
            InputSources.select(target.id)
            InputSources.select(attempt.english)
            KeyPoster.press(attempt.shortcut)
            check(attempt, method: "select + shortcut", fallBack: false)
        } else {
            InputSources.select(target.id)
            check(attempt, method: "select", fallBack: false)
        }
    }

    private func check(_ attempt: Attempt, method: String, fallBack: Bool) {
        let generation = generation
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard let self, generation == self.generation else { return }
            let now = InputSources.currentID()
            if now == attempt.target.id {
                Log.write("\(attempt.summary) via \(method): ok")
                self.watchForUndo(attempt, generation: generation)
            } else if fallBack {
                Log.write("\(attempt.summary) via \(method): landed on \(now ?? "?"), selecting directly")
                self.selectDirectly(attempt)
            } else {
                Log.write("\(attempt.summary) via \(method): FAILED, still on \(now ?? "?")")
            }
        }
    }

    /// For the log only: macOS has been seen to undo a shortcut switch a moment later.
    private func watchForUndo(_ attempt: Attempt, generation: Int) {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(800))
            guard let self, generation == self.generation else { return }
            let now = InputSources.currentID()
            if now != attempt.target.id {
                Log.write("\(attempt.summary): changed again to \(now ?? "?") within a second")
            }
        }
    }

    // MARK: - History

    @objc private func selectionChanged() {
        recordCurrent()
    }

    private func recordCurrent() {
        guard let current = InputSources.currentID(), history.first != current else { return }
        history.removeAll { $0 == current }
        history.insert(current, at: 0)
        if history.count > 8 { history.removeLast() }
    }

    /// The source before `current`, if macOS reported both since launch.
    private func knownPrevious(of current: String?) -> String? {
        guard let current, history.first == current else { return nil }
        return history.dropFirst().first
    }
}
