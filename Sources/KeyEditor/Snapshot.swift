import AppKit
import KeyEditorCore
import SwiftUI

/// `--snapshot <folder>`: draws the settings and welcome windows into PNG files and quits.
/// Nothing is put on screen, the keyboard is not watched and no permission is asked for. For
/// checking layout and translations; add `-AppleLanguages "(zh-Hans)"` for Chinese, and
/// `--second ja` to draw them as on a Mac whose second language is Japanese ("none" for no
/// second language), without adding an input source to this one.
@MainActor
enum Snapshot {
    static var requestedFolder: URL? {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--snapshot"), index + 1 < arguments.count else { return nil }
        return URL(fileURLWithPath: arguments[index + 1])
    }

    /// ABC and an example source for the language after `--second`.
    private static var pretendedSources: [InputSourceInfo]? {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--second"), index + 1 < arguments.count else { return nil }
        let abc = InputSourceInfo(id: "com.apple.keylayout.ABC", name: "ABC",
                                  isKeyboardLayout: true, isASCIICapable: true, languages: ["en"])
        let code = arguments[index + 1]
        guard code != "none" else { return [abc] }
        let name = Locale(identifier: "en").localizedString(forLanguageCode: code) ?? code
        return [abc, InputSourceInfo(id: "example.\(code)", name: name,
                                     isKeyboardLayout: false, isASCIICapable: false, languages: [code])]
    }

    static func write(to folder: URL, store: SettingsStore, launchAtLogin: LaunchAtLogin, permission: Permission) {
        let store = pretendedSources.map(SettingsStore.init(pretending:)) ?? store
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let settings = NSHostingView(rootView: SettingsView(store: store, launchAtLogin: launchAtLogin))
        settings.frame = NSRect(origin: .zero, size: SettingsWindow.size)
        // Never ordered front: the window only gives the view a place to draw.
        let offscreen = NSWindow(contentRect: settings.frame, styleMask: [.titled], backing: .buffered, defer: false)
        offscreen.contentView = settings
        let welcome = WelcomeWindow(permission: permission, store: store)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            save(settings, to: folder.appendingPathComponent("settings.png"))
            welcome.snapshot(to: folder.appendingPathComponent("welcome.png"), granted: false)
            welcome.snapshot(to: folder.appendingPathComponent("welcome-allowed.png"), granted: true)
            _ = offscreen
            NSApp.terminate(nil)
        }
    }

    static func save(_ view: NSView, to url: URL) {
        view.layoutSubtreeIfNeeded()
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        // The window's background, which a view such as the welcome window's does not draw.
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            NSColor.windowBackgroundColor.setFill()
            NSRect(origin: .zero, size: view.bounds.size).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
