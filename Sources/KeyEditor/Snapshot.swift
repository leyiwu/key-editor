import AppKit
import SwiftUI

/// `--snapshot <folder>`: draws the settings and welcome windows into PNG files and quits.
/// Nothing is put on screen, the keyboard is not watched and no permission is asked for. For
/// checking layout and translations; add `-AppleLanguages "(zh-Hans)"` for Chinese.
@MainActor
enum Snapshot {
    static var requestedFolder: URL? {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--snapshot"), index + 1 < arguments.count else { return nil }
        return URL(fileURLWithPath: arguments[index + 1])
    }

    static func write(to folder: URL, store: SettingsStore, launchAtLogin: LaunchAtLogin, permission: Permission) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let settings = NSHostingView(rootView: SettingsView(store: store, launchAtLogin: launchAtLogin))
        settings.frame = NSRect(origin: .zero, size: SettingsWindow.size)
        // Never ordered front: the window only gives the view a place to draw.
        let offscreen = NSWindow(contentRect: settings.frame, styleMask: [.titled], backing: .buffered, defer: false)
        offscreen.contentView = settings
        let welcome = WelcomeWindow(permission: permission)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            save(settings, to: folder.appendingPathComponent("settings.png"))
            welcome.snapshot(to: folder.appendingPathComponent("welcome.png"))
            _ = offscreen
            NSApp.terminate(nil)
        }
    }

    static func save(_ view: NSView, to url: URL) {
        view.layoutSubtreeIfNeeded()
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
