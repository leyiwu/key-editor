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

    /// 0.1.0 only knew Chinese, and its names for the second language are still the saved ones.
    @Test func settingsSavedByVersion010StillLoad() {
        let saved = #"""
            {"rules":[{"id":"0B0F6E7C-5E43-4D55-9A6C-43F4778DF61D","key":"rightCommand","action":"chinese","isEnabled":true}],
             "maxTapDuration":0.4,"chineseSourceID":"com.apple.inputmethod.SCIM.WBX","isPaused":false}
            """#
        let settings = Settings.load(from: Data(saved.utf8))
        #expect(settings.rules.map(\.key) == [.rightCommand])
        #expect(settings.rules.map(\.action) == [.second])
        #expect(SwitchAction.allCases.map(\.logName) == ["toggle", "english", "second"])
        #expect(settings.secondSourceID == "com.apple.inputmethod.SCIM.WBX")
        #expect(settings.maxTapDuration == 0.4)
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
            Rule(key: .leftShift, action: .second),
            Rule(key: .leftShift, action: .toggle),
        ], maxTapDuration: 0.5)
        #expect(settings.rule(for: .leftShift)?.action == .second)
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
    // As macOS 26.6 describes its own input sources.
    let canadian = InputSourceInfo(id: "com.apple.keylayout.Canadian", name: "Canadian",
                                   isKeyboardLayout: true, isASCIICapable: true, languages: ["en", "af"])
    let pinyin = InputSourceInfo(id: "com.apple.inputmethod.SCIM.ITABC", name: "Pinyin – Simplified",
                                 isKeyboardLayout: false, isASCIICapable: false, languages: ["zh-Hans"])
    let cantonese = InputSourceInfo(id: "com.apple.inputmethod.TYIM.Phonetic", name: "Phonetic – Cantonese",
                                    isKeyboardLayout: false, isASCIICapable: false, languages: ["yue-Hant"])
    let kana = InputSourceInfo(id: "com.apple.inputmethod.Kotoeri.RomajiTyping.Japanese", name: "Hiragana",
                               isKeyboardLayout: false, isASCIICapable: false, languages: ["ja"])
    let romaji = InputSourceInfo(id: "com.apple.inputmethod.Kotoeri.RomajiTyping.Roman", name: "Romaji",
                                 isKeyboardLayout: false, isASCIICapable: true, languages: ["en"])
    let korean = InputSourceInfo(id: "com.apple.inputmethod.Korean.2SetKorean", name: "2-Set Korean",
                                 isKeyboardLayout: false, isASCIICapable: false, languages: ["ko"])
    let telex = InputSourceInfo(id: "com.apple.inputmethod.VietnameseIM.VietnameseTelex", name: "Telex",
                                isKeyboardLayout: false, isASCIICapable: true, languages: ["vi"])
    let hindi = InputSourceInfo(id: "com.apple.inputmethod.TransliterationIM.hi", name: "Hindi – Transliteration",
                                isKeyboardLayout: false, isASCIICapable: false, languages: ["hi"])
    let russian = InputSourceInfo(id: "com.apple.keylayout.Russian", name: "Russian",
                                  isKeyboardLayout: true, isASCIICapable: false, languages: ["ru", "bg", "bs_Cyrl"])
    let french = InputSourceInfo(id: "com.apple.keylayout.French", name: "French",
                                 isKeyboardLayout: true, isASCIICapable: true, languages: ["fr", "af"])

    @Test func picksTheUsersTwoSourcesAutomatically() {
        let sources = [canadian, pinyin]
        #expect(SourcePicker.english(in: sources, preferred: nil) == canadian)
        #expect(SourcePicker.second(in: sources, preferred: nil) == pinyin)
        #expect(SourcePicker.second(in: sources, preferred: nil, preferredLanguages: ["en-CA", "fr-CA"]) == pinyin)
    }

    @Test func aChosenSourceWinsOnlyWhileEnabled() {
        #expect(SourcePicker.second(in: [canadian, kana, pinyin], preferred: pinyin.id) == pinyin)
        #expect(SourcePicker.second(in: [canadian, pinyin], preferred: "gone") == pinyin)
        #expect(SourcePicker.second(in: [canadian, french], preferred: french.id) == french)
    }

    @Test func anyInputMethodOrLayoutForAnotherAlphabetCanBeSecond() {
        for source in [pinyin, cantonese, kana, korean, telex, hindi, russian] {
            #expect(SourcePicker.second(in: [canadian, source], preferred: nil) == source, "\(source.name)")
            #expect(SourcePicker.english(in: [source, canadian], preferred: nil) == canadian, "\(source.name)")
        }
    }

    @Test func layoutsForEnglishLettersAreNotPickedAutomatically() {
        #expect(SourcePicker.second(in: [canadian, french], preferred: nil) == nil)
        #expect(SourcePicker.second(in: [canadian], preferred: nil) == nil)
    }

    /// Japanese input methods have an English mode, which some people use instead of ABC.
    @Test func theRomajiModeIsEnglishNotTheSecondLanguage() {
        let sources = [romaji, kana]
        #expect(SourcePicker.english(in: sources, preferred: nil) == romaji)
        #expect(SourcePicker.second(in: sources, preferred: nil) == kana)
        #expect(SourcePicker.second(in: [canadian, romaji], preferred: nil) == nil)
    }

    @Test func withSeveralInputMethodsThePreferredLanguagesDecide() {
        let sources = [canadian, russian, pinyin, kana]
        #expect(SourcePicker.second(in: sources, preferred: nil, preferredLanguages: ["en-CA"]) == pinyin)
        #expect(SourcePicker.second(in: sources, preferred: nil, preferredLanguages: ["en-CA", "ja-JP"]) == kana)
        #expect(SourcePicker.second(in: sources, preferred: nil, preferredLanguages: ["ja-JP", "zh-Hans-CN"]) == kana)
        // Input methods come before layouts, whatever the languages.
        #expect(SourcePicker.second(in: sources, preferred: nil, preferredLanguages: ["ru-RU"]) == pinyin)
    }

    @Test func toggleGoesBothWaysAndFromAThirdSourceToEnglish() {
        let e = canadian.id, s = pinyin.id
        #expect(SourcePicker.target(for: .toggle, current: e, english: e, second: s) == s)
        #expect(SourcePicker.target(for: .toggle, current: s, english: e, second: s) == e)
        #expect(SourcePicker.target(for: .toggle, current: kana.id, english: e, second: s) == e)
    }

    @Test func oneWayActionsStayPutWhenAlreadyThere() {
        let e = canadian.id, s = pinyin.id
        #expect(SourcePicker.target(for: .english, current: e, english: e, second: s) == nil)
        #expect(SourcePicker.target(for: .english, current: s, english: e, second: s) == e)
        #expect(SourcePicker.target(for: .second, current: s, english: e, second: s) == nil)
    }

    @Test func onlyInputMethodsCountAsCJKV() {
        for source in [pinyin, cantonese, kana, korean, telex] { #expect(source.isCJKV, "\(source.name)") }
        for source in [canadian, romaji, hindi, russian, french] { #expect(!source.isCJKV, "\(source.name)") }
    }

    @Test func languagesAreNamedInTheInterfaceLanguage() {
        #expect(pinyin.languageName(in: "en") == "Chinese")
        #expect(pinyin.languageName(in: "zh-Hans") == "中文")
        #expect(kana.languageName(in: "en") == "Japanese")
        #expect(cantonese.languageName(in: "zh-Hans") == "粤语")
        #expect(russian.languageName(in: "zh-Hans") == "俄语")
        let unnamed = InputSourceInfo(id: "x", name: "X", isKeyboardLayout: false, isASCIICapable: false, languages: [])
        #expect(unnamed.languageName(in: "en") == nil)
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
