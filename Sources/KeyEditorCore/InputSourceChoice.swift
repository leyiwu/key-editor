/// What the app needs to know about one enabled input source.
public struct InputSourceInfo: Equatable, Sendable, Identifiable {
    /// e.g. com.apple.keylayout.Canadian or com.apple.inputmethod.SCIM.ITABC
    public var id: String
    /// The localized name macOS shows, e.g. "Pinyin - Simplified".
    public var name: String
    /// A plain keyboard layout such as ABC or Canadian, rather than an input method.
    public var isKeyboardLayout: Bool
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

    public var isChinese: Bool {
        !isKeyboardLayout && languages.contains { $0.hasPrefix("zh") }
    }

    /// Chinese, Japanese, Korean and Vietnamese input methods. macOS does not fully switch the
    /// focused app to one of these when another app selects it (see DEVELOPING.md).
    public var isCJKV: Bool {
        !isKeyboardLayout && languages.contains { code in ["zh", "ja", "ko", "vi"].contains { code.hasPrefix($0) } }
    }
}

/// Which input sources the two sides are, and where an action goes.
public enum SourcePicker {
    /// The chosen source if it is still enabled, else the first plain ASCII layout (ABC, U.S.,
    /// Canadian…).
    public static func english(in sources: [InputSourceInfo], preferred: String?) -> InputSourceInfo? {
        if let preferred, let match = sources.first(where: { $0.id == preferred }) { return match }
        return sources.first { $0.isKeyboardLayout && $0.isASCIICapable }
            ?? sources.first { $0.isASCIICapable && !$0.isCJKV }
    }

    /// The chosen source if it is still enabled, else the first Chinese input method, else any
    /// other CJKV one.
    public static func chinese(in sources: [InputSourceInfo], preferred: String?) -> InputSourceInfo? {
        if let preferred, let match = sources.first(where: { $0.id == preferred }) { return match }
        return sources.first(where: \.isChinese) ?? sources.first(where: \.isCJKV)
    }

    /// Where `action` takes the user from `current`, or nil to stay put. Toggling goes from
    /// English to Chinese, and from anything else (Chinese or a third source) to English.
    public static func target(for action: SwitchAction, current: String?, english: String, chinese: String) -> String? {
        let target = switch action {
        case .toggle: current == english ? chinese : english
        case .english: english
        case .chinese: chinese
        }
        return target == current ? nil : target
    }
}
