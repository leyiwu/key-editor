import Foundation
import KeyEditorCore

/// The language picked from the menu. Nothing saved means "follow the Mac".
enum LanguageChoice {
    /// Each language is named in itself, as a language menu usually is.
    static let available: [(code: String, name: String)] = [("en", "English"), ("zh-Hans", "简体中文")]

    private static let key = "language"

    static var current: String? {
        get {
            guard let code = UserDefaults.standard.string(forKey: key),
                  available.contains(where: { $0.code == code }) else { return nil }
            return code
        }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }
}

/// Looks up a user-visible string. The English text is the default, given here next to the
/// code that uses it; other languages come from `<language>.lproj/Localizable.strings` in
/// the app bundle (see `Support/`), under the same key. A language picked from the menu wins;
/// otherwise macOS chooses from the Mac's language list. Log lines and the Debug menu are
/// for developers and stay in English.
func tr(_ key: String, _ english: String) -> String {
    switch LanguageChoice.current {
    case "en"?:
        return english
    case let code?:
        guard let path = Bundle.main.path(forResource: code, ofType: "lproj"),
              let bundle = Bundle(path: path) else { return english }
        return bundle.localizedString(forKey: key, value: english, table: nil)
    case nil:
        return NSLocalizedString(key, value: english, comment: "")
    }
}

/// `tr` for text with values filled in, such as "%@" or "%.2f".
func tr(_ key: String, _ english: String, _ arguments: CVarArg...) -> String {
    String(format: tr(key, english), arguments: arguments)
}

/// Names of keys and actions, as the menu and the settings window show them.
enum Names {
    static func key(_ key: ModifierKey) -> String {
        let name = switch key {
        case .leftShift: tr("key.leftShift", "Left Shift")
        case .rightShift: tr("key.rightShift", "Right Shift")
        case .leftControl: tr("key.leftControl", "Left Control")
        case .rightControl: tr("key.rightControl", "Right Control")
        case .leftOption: tr("key.leftOption", "Left Option")
        case .rightOption: tr("key.rightOption", "Right Option")
        case .leftCommand: tr("key.leftCommand", "Left Command")
        case .rightCommand: tr("key.rightCommand", "Right Command")
        }
        return "\(key.symbol) \(name)"
    }

    /// `language` is what `secondLanguage` gives.
    static func action(_ action: SwitchAction, language: String) -> String {
        switch action {
        case .toggle: tr("action.toggle", "Switch %@/English", language)
        case .english: tr("action.english", "Switch to English")
        case .second: tr("action.second", "Switch to %@", language)
        }
    }

    /// The second language, named in the interface language: "Chinese" or "中文" for Pinyin,
    /// "Russian" or "俄语" for the Russian layout. A source without a language goes by its own
    /// name; with no second source, or one that is English too (say Dvorak), it is "Second
    /// Language".
    static func secondLanguage(_ source: InputSourceInfo?) -> String {
        languageName(source) ?? tr("language.second", "Second Language")
    }

    /// The same within a sentence, as in "between Chinese and English".
    static func secondLanguageInSentence(_ source: InputSourceInfo?) -> String {
        languageName(source) ?? tr("language.second.sentence", "your second language")
    }

    private static func languageName(_ source: InputSourceInfo?) -> String? {
        guard let source, source.language != "en" else { return nil }
        // The translation itself says which language it is in, so the name always matches the
        // text around it.
        return source.languageName(in: tr("language.code", "en")) ?? source.name
    }
}
