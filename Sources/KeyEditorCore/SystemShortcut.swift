import Foundation

/// A shortcut from macOS's own keyboard-shortcut settings: the AppleSymbolicHotKeys dictionary in
/// the com.apple.symbolichotkeys preferences, which System Settings → Keyboard → Keyboard
/// Shortcuts edits. Not documented by Apple (see DEVELOPING.md).
public struct SystemShortcut: Equatable, Sendable {
    public var keyCode: UInt16
    /// Device-independent CGEventFlags bits (see `ModifierFlags`).
    public var modifiers: UInt64
    public var isEnabled: Bool

    public init(keyCode: UInt16, modifiers: UInt64, isEnabled: Bool) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.isEnabled = isEnabled
    }

    /// The entry for "Select the previous input source".
    public static let selectPreviousEntry = "60"
    /// macOS's default for it: ⌃Space.
    public static let defaultSelectPrevious = SystemShortcut(keyCode: 49, modifiers: ModifierFlags.control, isEnabled: true)

    /// Reads "Select the previous input source". A missing entry means the user never changed
    /// it, so macOS's default applies. A cleared key cannot be pressed, so it counts as off.
    public static func selectPrevious(in hotKeys: [String: Any]?) -> SystemShortcut {
        guard let entry = hotKeys?[selectPreviousEntry] as? [String: Any] else { return defaultSelectPrevious }
        let enabled = (entry["enabled"] as? NSNumber)?.boolValue ?? true
        guard let value = entry["value"] as? [String: Any] else {
            return SystemShortcut(keyCode: 49, modifiers: ModifierFlags.control, isEnabled: enabled)
        }
        guard let parameters = value["parameters"] as? [Any], parameters.count >= 3,
              let keyCode = (parameters[1] as? NSNumber)?.intValue,
              let modifiers = (parameters[2] as? NSNumber)?.int64Value,
              (0..<0xFFFF).contains(keyCode), modifiers >= 0
        else {
            return SystemShortcut(keyCode: 49, modifiers: ModifierFlags.control, isEnabled: false)
        }
        return SystemShortcut(
            keyCode: UInt16(keyCode),
            modifiers: UInt64(modifiers) & (ModifierFlags.held | ModifierFlags.function),
            isEnabled: enabled
        )
    }

    /// How macOS writes it, e.g. "⌃Space" or "⌃⌥Space".
    public var displayName: String {
        var text = ""
        if modifiers & ModifierFlags.function != 0 { text += "fn " }
        if modifiers & ModifierFlags.control != 0 { text += "⌃" }
        if modifiers & ModifierFlags.option != 0 { text += "⌥" }
        if modifiers & ModifierFlags.shift != 0 { text += "⇧" }
        if modifiers & ModifierFlags.command != 0 { text += "⌘" }
        let names: [UInt16: String] = [49: "Space", 36: "Return", 48: "Tab", 53: "Esc", 50: "`"]
        return text + (names[keyCode] ?? "key \(keyCode)")
    }
}
