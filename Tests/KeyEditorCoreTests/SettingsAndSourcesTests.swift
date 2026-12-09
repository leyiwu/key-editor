import Foundation
import Testing
@testable import KeyEditorCore

@Suite struct SettingsTests {
    @Test func defaultsAreBothShiftKeysToggling() {
        let settings = Settings.default
        #expect(settings.rules.map(\.key) == [.leftShift, .rightShift])
        #expect(settings.rules.allSatisfy { $0.action == .toggle && $0.isEnabled })
        #expect(settings.maxTapDuration == 0.5)
        #expect(!settings.isPaused)
    }

    @Test func savedSettingsComeBackUnchanged() {
        var settings = Settings.default
        settings.addRule()
        settings.englishSourceID = "com.apple.keylayout.Canadian"
        settings.isPaused = true
        #expect(Settings.load(from: settings.encoded()) == settings)
    }

    @Test func missingOrBrokenDataGivesTheDefaults() {
        #expect(Settings.load(from: nil) == .default)
        #expect(Settings.load(from: Data("not json".utf8)) == .default)
        #expect(Settings.load(from: Data("{}".utf8)) == .default)
    }

    @Test func anOutOfRangeTapLengthIsClamped() {
        #expect(Settings.load(from: Data(#"{"maxTapDuration": 5}"#.utf8)).maxTapDuration == 1.0)
        #expect(Settings.load(from: Data(#"{"maxTapDuration": 0}"#.utf8)).maxTapDuration == 0.2)
    }

    @Test func onlyEnabledRulesCountAndTheFirstWins() {
        var settings = Settings(rules: [
            Rule(key: .leftShift, action: .english, isEnabled: false),
            Rule(key: .leftShift, action: .chinese),
            Rule(key: .leftShift, action: .toggle),
        ], maxTapDuration: 0.5)
        #expect(settings.rule(for: .leftShift)?.action == .chinese)
        #expect(settings.rule(for: .rightShift) == nil)
        settings.rules[1].isEnabled = false
        #expect(settings.rule(for: .leftShift)?.action == .toggle)
    }

    @Test func addingRulesUsesFreeKeysUntilNoneAreLeft() {
        var settings = Settings.default
        let added = settings.addRule()
        #expect(added)
        #expect(settings.rules.last?.key == .leftControl)
        while settings.addRule() {}
        #expect(settings.rules.count == ModifierKey.allCases.count)
        #expect(settings.unusedKeys.isEmpty)
    }
}

@Suite struct SourcePickerTests {
    let canadian = InputSourceInfo(id: "com.apple.keylayout.Canadian", name: "Canadian",
                                   isKeyboardLayout: true, isASCIICapable: true, languages: ["en-CA"])
    let pinyin = InputSourceInfo(id: "com.apple.inputmethod.SCIM.ITABC", name: "Pinyin - Simplified",
                                 isKeyboardLayout: false, isASCIICapable: false, languages: ["zh-Hans"])
    let kana = InputSourceInfo(id: "com.apple.inputmethod.Kotoeri.RomajiTyping.Japanese", name: "Hiragana",
                               isKeyboardLayout: false, isASCIICapable: false, languages: ["ja"])

    @Test func picksTheUsersTwoSourcesAutomatically() {
        let sources = [canadian, pinyin]
        #expect(SourcePicker.english(in: sources, preferred: nil) == canadian)
        #expect(SourcePicker.chinese(in: sources, preferred: nil) == pinyin)
    }

    @Test func aChosenSourceWinsOnlyWhileEnabled() {
        #expect(SourcePicker.chinese(in: [canadian, kana, pinyin], preferred: kana.id) == kana)
        #expect(SourcePicker.chinese(in: [canadian, pinyin], preferred: "gone") == pinyin)
    }

    @Test func withoutChineseAnotherCJKVInputMethodIsUsed() {
        #expect(SourcePicker.chinese(in: [canadian, kana], preferred: nil) == kana)
        #expect(SourcePicker.chinese(in: [canadian], preferred: nil) == nil)
    }

    @Test func toggleGoesBothWaysAndFromAThirdSourceToEnglish() {
        let e = canadian.id, c = pinyin.id
        #expect(SourcePicker.target(for: .toggle, current: e, english: e, chinese: c) == c)
        #expect(SourcePicker.target(for: .toggle, current: c, english: e, chinese: c) == e)
        #expect(SourcePicker.target(for: .toggle, current: kana.id, english: e, chinese: c) == e)
    }

    @Test func oneWayActionsStayPutWhenAlreadyThere() {
        let e = canadian.id, c = pinyin.id
        #expect(SourcePicker.target(for: .english, current: e, english: e, chinese: c) == nil)
        #expect(SourcePicker.target(for: .english, current: c, english: e, chinese: c) == e)
        #expect(SourcePicker.target(for: .chinese, current: c, english: e, chinese: c) == nil)
    }

    @Test func onlyInputMethodsCountAsCJKV() {
        #expect(pinyin.isCJKV && pinyin.isChinese)
        #expect(kana.isCJKV && !kana.isChinese)
        #expect(!canadian.isCJKV)
    }
}

@Suite struct SystemShortcutTests {
    /// The entry exactly as it is on the user's Mac (⌃Space, enabled).
    let users: [String: Any] = ["60": ["enabled": 1, "value": ["type": "standard", "parameters": [32, 49, 262_144]]]]

    @Test func readsTheUsersControlSpace() {
        let shortcut = SystemShortcut.selectPrevious(in: users)
        #expect(shortcut == SystemShortcut(keyCode: 49, modifiers: ModifierFlags.control, isEnabled: true))
        #expect(shortcut.displayName == "⌃Space")
    }

    @Test func aMissingEntryMeansMacOSDefault() {
        #expect(SystemShortcut.selectPrevious(in: nil) == .defaultSelectPrevious)
        #expect(SystemShortcut.selectPrevious(in: ["61": [:] as [String: Any]]) == .defaultSelectPrevious)
    }

    @Test func aDisabledOrClearedShortcutIsOff() {
        let disabled: [String: Any] = ["60": ["enabled": 0, "value": ["parameters": [32, 49, 262_144]]]]
        #expect(!SystemShortcut.selectPrevious(in: disabled).isEnabled)
        let cleared: [String: Any] = ["60": ["enabled": 1, "value": ["parameters": [65535, 65535, 0]]]]
        #expect(!SystemShortcut.selectPrevious(in: cleared).isEnabled)
    }

    @Test func customModifiersAreKeptAndStrayBitsDropped() {
        let custom: [String: Any] = ["60": ["enabled": 1, "value": ["parameters": [32, 49, 786_432 | 0x1]]]]
        let shortcut = SystemShortcut.selectPrevious(in: custom)
        #expect(shortcut.modifiers == ModifierFlags.control | ModifierFlags.option)
        #expect(shortcut.displayName == "⌃⌥Space")
    }
}
