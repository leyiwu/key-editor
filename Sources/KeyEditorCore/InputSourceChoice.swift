import Foundation

/// What the app needs to know about one enabled input source.
public struct InputSourceInfo: Equatable, Sendable, Identifiable {
    /// e.g. com.apple.keylayout.Canadian or com.apple.inputmethod.SCIM.ITABC
    public var id: String
    /// The localized name macOS shows, e.g. "Pinyin - Simplified".
    public var name: String
    /// A plain keyboard layout such as ABC or Canadian, rather than an input method.
    public var isKeyboardLayout: Bool
    /// Says it can type plain English letters: ABC, French and the Vietnamese input methods do,
    /// Pinyin and Russian do not.
    public var isASCIICapable: Bool
    /// BCP 47 codes, primary first, e.g. ["zh-Hans"].
    public var languages: [String]

    public init(id: String, name: String, isKeyboardLayout: Bool, isASCIICapable: Bool, languages: [String]) {
        self.id = id
        self.name = name
        self.isKeyboardLayout = isKeyboardLayout
        self.isASCIICapable = isASCIICapable
        self.languages = languages
    }

    /// The primary language without script or region, e.g. "zh" for zh-Hans; nil if macOS
    /// gives none.
    public var language: String? {
        guard let code = languages.first, !code.isEmpty else { return nil }
        return Self.base(of: code)
    }

    /// The primary language's name in `interfaceLanguage`, as macOS gives it: "Chinese" or
    /// "中文" for Pinyin, "Russian" or "俄语" for the Russian layout.
    public func languageName(in interfaceLanguage: String) -> String? {
        language.flatMap { Locale(identifier: interfaceLanguage).localizedString(forLanguageCode: $0) }
    }

    /// Chinese (Cantonese included), Japanese, Korean and Vietnamese input methods. macOS does
    /// not fully switch the focused app to one of these when another app selects it (see
    /// DEVELOPING.md).
    public var isCJKV: Bool {
        !isKeyboardLayout && languages.contains { ["zh", "yue", "ja", "ko", "vi"].contains(Self.base(of: $0)) }
    }

    /// Fit to be picked as the second language: an input method, or a layout for another
    /// alphabet such as Russian. Not an input method's English mode, such as the Romaji mode of
    /// Japanese ones, and not a layout for the same letters as English, such as French.
    public var isSecondLanguage: Bool {
        isKeyboardLayout ? !isASCIICapable : (isCJKV || language != "en")
    }

    /// "zh" for "zh-Hans-CA". macOS writes some layouts' codes with an underscore, as in
    /// "bs_Cyrl".
    static func base(of code: String) -> String {
        String(code.prefix { $0 != "-" && $0 != "_" }).lowercased()
    }
}

/// Which input sources the two sides are, and where an action goes.
public enum SourcePicker {
    /// The chosen source if it is still enabled, else the first plain ASCII layout (ABC, U.S.,
    /// Canadian…), else another source for plain English letters, such as the Romaji mode of
    /// Japanese input methods.
    public static func english(in sources: [InputSourceInfo], preferred: String?) -> InputSourceInfo? {
        if let preferred, let match = sources.first(where: { $0.id == preferred }) { return match }
        return sources.first { $0.isKeyboardLayout && $0.isASCIICapable }
            ?? sources.first { $0.isASCIICapable && !$0.isCJKV }
    }

    /// The chosen source if it is still enabled. Otherwise input methods (Chinese, Japanese,
    /// Korean…) come before layouts for other alphabets (Russian, Greek…). Within each group
    /// the order of `preferredLanguages`, macOS's own list, decides, then macOS's order.
    public static func second(in sources: [InputSourceInfo], preferred: String?,
                              preferredLanguages: [String] = []) -> InputSourceInfo? {
        if let preferred, let match = sources.first(where: { $0.id == preferred }) { return match }
        let wanted = preferredLanguages.map(InputSourceInfo.base(of:))
        /// Lower is better.
        func rank(_ source: InputSourceInfo) -> Int {
            let place = source.language.flatMap { wanted.firstIndex(of: $0) } ?? wanted.count
            return source.isKeyboardLayout ? wanted.count + 1 + place : place
        }
        return sources.filter(\.isSecondLanguage).enumerated()
            .min { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }?.element
    }

    /// Where `action` takes the user from `current`, or nil to stay put. Toggling goes from
    /// English to the second language, and from anything else (the second language or a third
    /// source) to English.
    public static func target(for action: SwitchAction, current: String?, english: String, second: String) -> String? {
        let target = switch action {
        case .toggle: current == english ? second : english
        case .english: english
        case .second: second
        }
        return target == current ? nil : target
    }
}
