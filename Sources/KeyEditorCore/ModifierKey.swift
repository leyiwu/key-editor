/// CGEventFlags bits, kept as plain numbers so the core needs no CoreGraphics.
public enum ModifierFlags {
    public static let capsLock: UInt64 = 0x0001_0000
    public static let shift: UInt64 = 0x0002_0000
    public static let control: UInt64 = 0x0004_0000
    public static let option: UInt64 = 0x0008_0000
    public static let command: UInt64 = 0x0010_0000
    public static let function: UInt64 = 0x0080_0000
    /// Keys that can be held down. Caps Lock is a state rather than a held key, and Fn is left
    /// out because some keys report it without Fn being held.
    public static let held: UInt64 = shift | control | option | command
    /// The per-key bits (NX_DEVICE…KEYMASK in IOKit's IOLLEvent.h) of the eight keys below.
    public static let anyDeviceKey: UInt64 = 0x207F
}

/// A modifier key that can be tapped on its own. The raw values are saved in the settings, so
/// they must not change.
public enum ModifierKey: String, CaseIterable, Codable, Sendable {
    case leftShift, rightShift
    case leftControl, rightControl
    case leftOption, rightOption
    case leftCommand, rightCommand

    /// Virtual key code (kVK_… in Carbon's Events.h).
    public var keyCode: UInt16 {
        switch self {
        case .leftShift: 56
        case .rightShift: 60
        case .leftControl: 59
        case .rightControl: 62
        case .leftOption: 58
        case .rightOption: 61
        case .leftCommand: 55
        case .rightCommand: 54
        }
    }

    public init?(keyCode: UInt16) {
        guard let key = Self.allCases.first(where: { $0.keyCode == keyCode }) else { return nil }
        self = key
    }

    /// The flag both keys of the pair set.
    public var flag: UInt64 {
        switch self {
        case .leftShift, .rightShift: ModifierFlags.shift
        case .leftControl, .rightControl: ModifierFlags.control
        case .leftOption, .rightOption: ModifierFlags.option
        case .leftCommand, .rightCommand: ModifierFlags.command
        }
    }

    /// The flag only this physical key sets.
    public var deviceFlag: UInt64 {
        switch self {
        case .leftControl: 0x0001
        case .leftShift: 0x0002
        case .rightShift: 0x0004
        case .leftCommand: 0x0008
        case .rightCommand: 0x0010
        case .leftOption: 0x0020
        case .rightOption: 0x0040
        case .rightControl: 0x2000
        }
    }

    /// The same key on the other side of the keyboard.
    public var otherSide: ModifierKey {
        switch self {
        case .leftShift: .rightShift
        case .rightShift: .leftShift
        case .leftControl: .rightControl
        case .rightControl: .leftControl
        case .leftOption: .rightOption
        case .rightOption: .leftOption
        case .leftCommand: .rightCommand
        case .rightCommand: .leftCommand
        }
    }

    /// The key's symbol as macOS menus show it.
    public var symbol: String {
        switch flag {
        case ModifierFlags.shift: "⇧"
        case ModifierFlags.control: "⌃"
        case ModifierFlags.option: "⌥"
        default: "⌘"
        }
    }
}
