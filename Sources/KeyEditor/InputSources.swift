@preconcurrency import Carbon
import Foundation
import KeyEditorCore

/// The only place that talks to the Text Input Sources API (public, part of Carbon).
@MainActor
enum InputSources {
    /// Posted (to the distributed notification center) when the selected input source changes.
    static let selectionChanged = Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String)
    /// Posted when the user adds or removes input sources.
    static let enabledChanged = Notification.Name(kTISNotifyEnabledKeyboardInputSourcesChanged as String)

    /// Keyboard sources the user has enabled and that can be selected: layouts such as
    /// Canadian and input modes such as Pinyin - Simplified. Emoji, dictation and the like are left out.
    static func enabled() -> [InputSourceInfo] {
        let filter = [
            kTISPropertyInputSourceCategory as String: kTISCategoryKeyboardInputSource as String,
            kTISPropertyInputSourceIsSelectCapable as String: true,
        ] as CFDictionary
        return list(filter).map(info)
    }

    static func currentID() -> String? {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return nil }
        return value(source, kTISPropertyInputSourceID) as? String
    }

    /// Selects a source directly. Reliable for keyboard layouts; for a Chinese, Japanese,
    /// Korean or Vietnamese input method the menu bar changes but the app being typed in may
    /// not (see DEVELOPING.md), which is why `Switcher` prefers the system shortcut.
    @discardableResult
    static func select(_ id: String) -> Bool {
        guard let source = list([kTISPropertyInputSourceID as String: id] as CFDictionary).first else { return false }
        return TISSelectInputSource(source) == noErr
    }

    private static func list(_ filter: CFDictionary) -> [TISInputSource] {
        guard let array = TISCreateInputSourceList(filter, false)?.takeRetainedValue() else { return [] }
        return (array as NSArray) as? [TISInputSource] ?? []
    }

    private static func info(_ source: TISInputSource) -> InputSourceInfo {
        InputSourceInfo(
            id: value(source, kTISPropertyInputSourceID) as? String ?? "?",
            name: value(source, kTISPropertyLocalizedName) as? String ?? "?",
            isKeyboardLayout: value(source, kTISPropertyInputSourceType) as? String == kTISTypeKeyboardLayout as String,
            isASCIICapable: value(source, kTISPropertyInputSourceIsASCIICapable) as? Bool ?? false,
            languages: value(source, kTISPropertyInputSourceLanguages) as? [String] ?? []
        )
    }

    private static func value(_ source: TISInputSource, _ key: CFString) -> AnyObject? {
        guard let raw = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<AnyObject>.fromOpaque(raw).takeUnretainedValue()
    }
}

/// macOS's own keyboard shortcuts, as System Settings → Keyboard → Keyboard Shortcuts saves them.
enum SystemShortcuts {
    /// "Select the previous input source". Read fresh each time, since the user can change it
    /// in System Settings while the app runs.
    static func selectPrevious() -> SystemShortcut {
        let domain = "com.apple.symbolichotkeys" as CFString
        CFPreferencesAppSynchronize(domain)
        let hotKeys = CFPreferencesCopyAppValue("AppleSymbolicHotKeys" as CFString, domain) as? [String: Any]
        return SystemShortcut.selectPrevious(in: hotKeys)
    }
}
