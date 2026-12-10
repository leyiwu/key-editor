import Foundation

/// What a tapped key does. The raw values are saved in the settings, so they must not change.
public enum SwitchAction: String, CaseIterable, Codable, Sendable {
    /// From English to the second language, and from anything else to English.
    case toggle
    case english
    /// Saved as "chinese", its name when Chinese was the only second language.
    case second = "chinese"

    /// For the log, where "chinese" would mislead.
    public var logName: String { self == .second ? "second" : rawValue }
}

/// One row of the key editor: tapping `key` on its own performs `action`.
public struct Rule: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var key: ModifierKey
    public var action: SwitchAction
    public var isEnabled: Bool

    public init(id: UUID = UUID(), key: ModifierKey, action: SwitchAction = .toggle, isEnabled: Bool = true) {
        self.id = id
        self.key = key
        self.action = action
        self.isEnabled = isEnabled
    }
}

/// Everything the user can change, saved as JSON in the app's preferences.
public struct Settings: Codable, Equatable, Sendable {
    public static let tapDurationRange: ClosedRange<Double> = 0.2...1.0

    public var rules: [Rule]
    /// The longest press, in seconds, that still counts as a tap.
    public var maxTapDuration: Double
    /// nil picks automatically from the enabled input sources.
    public var englishSourceID: String?
    public var secondSourceID: String?
    public var isPaused: Bool

    public init(rules: [Rule], maxTapDuration: Double, englishSourceID: String? = nil,
                secondSourceID: String? = nil, isPaused: Bool = false) {
        self.rules = rules
        self.maxTapDuration = Self.clamped(maxTapDuration)
        self.englishSourceID = englishSourceID
        self.secondSourceID = secondSourceID
        self.isPaused = isPaused
    }

    /// Either Shift, tapped on its own, switches between English and the second language, as
    /// on Windows.
    public static let `default` = Settings(
        rules: [Rule(key: .leftShift), Rule(key: .rightShift)], maxTapDuration: 0.5
    )

    /// The enabled rule for `key`; if a key is listed twice, the first wins.
    public func rule(for key: ModifierKey) -> Rule? {
        rules.first { $0.isEnabled && $0.key == key }
    }

    /// Keys no rule uses yet, in menu order.
    public var unusedKeys: [ModifierKey] {
        ModifierKey.allCases.filter { key in !rules.contains { $0.key == key } }
    }

    /// Adds a rule for the first unused key. Returns false when every key is taken.
    @discardableResult
    public mutating func addRule() -> Bool {
        guard let key = unusedKeys.first else { return false }
        rules.append(Rule(key: key))
        return true
    }

    public static func clamped(_ duration: Double) -> Double {
        guard duration.isFinite else { return Settings.default.maxTapDuration }
        return min(max(duration, tapDurationRange.lowerBound), tapDurationRange.upperBound)
    }

    // MARK: - Saving

    /// Missing or unreadable settings give the defaults; missing fields keep their defaults.
    public static func load(from data: Data?) -> Settings {
        guard let data, let settings = try? JSONDecoder().decode(Settings.self, from: data) else { return .default }
        return settings
    }

    public func encoded() -> Data? {
        try? JSONEncoder().encode(self)
    }

    private enum CodingKeys: String, CodingKey {
        case rules, maxTapDuration, englishSourceID, isPaused
        /// The name from when Chinese was the only second language, kept so that saved settings
        /// still load.
        case secondSourceID = "chineseSourceID"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = Settings.default
        rules = (try? container.decodeIfPresent([Rule].self, forKey: .rules)) ?? defaults.rules
        maxTapDuration = Self.clamped(
            (try? container.decodeIfPresent(Double.self, forKey: .maxTapDuration)) ?? defaults.maxTapDuration
        )
        englishSourceID = try? container.decodeIfPresent(String.self, forKey: .englishSourceID)
        secondSourceID = try? container.decodeIfPresent(String.self, forKey: .secondSourceID)
        isPaused = (try? container.decodeIfPresent(Bool.self, forKey: .isPaused)) ?? defaults.isPaused
    }
}
