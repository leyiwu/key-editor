import CoreGraphics
import Foundation
import KeyEditorCore

/// Written into every event this app posts, so its own keyboard watch ignores them.
enum EventMarker {
    static let value: Int64 = 0x4B45_5945 // "KEYE"
}

/// Presses a keyboard shortcut the way a person would, at the start of the event stream, so
/// macOS's own shortcut handling sees it. Posting events is covered by the Accessibility permission.
@MainActor
enum KeyPoster {
    /// Modifier keys in the order a person holds them: key code, shared flag, per-key flag.
    private static let modifierKeys: [(code: CGKeyCode, flag: UInt64, device: UInt64)] = [
        (63, ModifierFlags.function, 0),
        (59, ModifierFlags.control, 0x0001),
        (58, ModifierFlags.option, 0x0020),
        (56, ModifierFlags.shift, 0x0002),
        (55, ModifierFlags.command, 0x0008),
    ]

    static func press(_ shortcut: SystemShortcut) {
        let modifiers = modifierKeys.filter { shortcut.modifiers & $0.flag != 0 }
        var flags: UInt64 = 0
        for modifier in modifiers {
            flags |= modifier.flag | modifier.device
            post(modifier.code, down: true, flags: flags, isModifier: true)
        }
        post(shortcut.keyCode, down: true, flags: flags)
        post(shortcut.keyCode, down: false, flags: flags)
        // Releasing the modifiers in the same instant as the key can make macOS undo the switch a
        // moment later (Apple developer forums, FB24297598); 20 ms apart was reliable there.
        let held = flags
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) {
            MainActor.assumeIsolated {
                var flags = held
                for modifier in modifiers.reversed() {
                    flags &= ~(modifier.flag | modifier.device)
                    post(modifier.code, down: false, flags: flags, isModifier: true)
                }
            }
        }
    }

    private static func post(_ code: CGKeyCode, down: Bool, flags: UInt64, isModifier: Bool = false) {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        // Never hold back the user's own typing or mouse while these are posted; macOS otherwise
        // may ignore local input for a moment after a posted event.
        source.localEventsSuppressionInterval = 0
        source.setLocalEventsFilterDuringSuppressionState(
            [.permitLocalMouseEvents, .permitLocalKeyboardEvents, .permitSystemDefinedEvents],
            state: .eventSuppressionStateSuppressionInterval
        )
        guard let event = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
        if isModifier { event.type = .flagsChanged }
        event.flags = CGEventFlags(rawValue: flags)
        event.setIntegerValueField(.eventSourceUserData, value: EventMarker.value)
        event.post(tap: .cghidEventTap)
    }
}
