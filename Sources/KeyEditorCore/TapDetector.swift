/// Recognizes a modifier key pressed and released on its own: no other key, click or scroll in
/// between, no other modifier held, and released within `maxDuration`. Shift+A, Shift-click,
/// ⌘⇧4 and a Shift held while thinking are not taps.
///
/// Feed it every modifier change, and call `interrupt()` for any other key press, mouse click or
/// user scroll. Times are seconds from any fixed origin.
public struct TapDetector: Sendable {
    public var maxDuration: Double
    private var pending: (key: ModifierKey, since: Double)?

    public init(maxDuration: Double = 0.5) {
        self.maxDuration = maxDuration
    }

    /// A modifier key went down or up; `flags` are the event's flags after the change.
    /// Returns the key when this release completes a tap.
    public mutating func modifierChanged(keyCode: UInt16, flags: UInt64, at time: Double) -> ModifierKey? {
        guard let key = ModifierKey(keyCode: keyCode) else {
            pending = nil // Caps Lock, Fn or another key: whatever was held is part of something else
            return nil
        }
        if Self.isDown(key, flags: flags) {
            pending = Self.othersHeld(besides: key, flags: flags) ? nil : (key, time)
            return nil
        }
        defer { pending = nil }
        guard let pending, pending.key == key, time >= pending.since,
              time - pending.since <= maxDuration else { return nil }
        return key
    }

    /// Another key, a click or a scroll: the modifier being held is used for something else.
    public mutating func interrupt() {
        pending = nil
    }

    public var isPending: Bool { pending != nil }

    static func isDown(_ key: ModifierKey, flags: UInt64) -> Bool {
        // The per-key bits say which physical key is down; synthetic events may carry only the
        // shared flag.
        if flags & ModifierFlags.anyDeviceKey != 0 { return flags & key.deviceFlag != 0 }
        return flags & key.flag != 0
    }

    static func othersHeld(besides key: ModifierKey, flags: UInt64) -> Bool {
        if flags & ModifierFlags.held & ~key.flag != 0 { return true }
        return flags & key.otherSide.deviceFlag != 0
    }
}
