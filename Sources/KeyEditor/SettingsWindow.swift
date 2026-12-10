import AppKit
import KeyEditorCore
import SwiftUI

/// The key editor: which keys do what, how short a tap is, and which two input sources.
@MainActor
final class SettingsWindow {
    static let size = NSSize(width: 560, height: 720)
    private let store: SettingsStore
    private let launchAtLogin: LaunchAtLogin
    private var window: NSWindow?

    init(store: SettingsStore, launchAtLogin: LaunchAtLogin) {
        self.store = store
        self.launchAtLogin = launchAtLogin
    }

    var isVisible: Bool { window?.isVisible ?? false }

    func show() {
        store.refreshSystemState()
        launchAtLogin.refresh()
        let window = self.window ?? makeWindow()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    /// Its text is fixed when it is built, so it is built again after a language change.
    func rebuild() {
        let wasVisible = isVisible
        window?.close()
        window = nil
        if wasVisible { show() }
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.titled, .closable], backing: .buffered, defer: false
        )
        window.title = tr("settings.title", "Key Editor Settings")
        window.contentView = NSHostingView(rootView: SettingsView(store: store, launchAtLogin: launchAtLogin))
        window.isReleasedWhenClosed = false
        // Appear on the Space the user is looking at, including a full-screen app's Space.
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.center()
        return window
    }
}

struct SettingsView: View {
    @ObservedObject var store: SettingsStore
    @ObservedObject var launchAtLogin: LaunchAtLogin

    var body: some View {
        Form {
            Section {
                ForEach($store.settings.rules) { $rule in
                    RuleRow(rule: $rule, keys: keys(for: rule), language: secondLanguage) {
                        store.settings.rules.removeAll { $0.id == rule.id }
                    }
                }
                Button(tr("settings.keys.add", "Add Key")) {
                    store.settings.addRule()
                }
                .disabled(store.settings.unusedKeys.isEmpty)
            } header: {
                Text(tr("settings.keys.header", "Keys"))
            } footer: {
                note(tr("settings.keys.footer",
                        "A key counts only when tapped on its own: pressed and released with nothing else in "
                        + "between. Shift+A still types A, and Shift-click still selects."))
            }

            Section(tr("settings.tap.header", "Tap")) {
                LabeledContent(tr("settings.tap.label", "Longest press that counts as a tap")) {
                    HStack {
                        Slider(value: $store.settings.maxTapDuration, in: Settings.tapDurationRange, step: 0.05)
                            .frame(width: 150)
                        Text(tr("settings.tap.seconds", "%.2f s", store.settings.maxTapDuration))
                            .monospacedDigit()
                            .frame(width: 52, alignment: .trailing)
                    }
                }
            }

            Section {
                sourcePicker(tr("settings.sources.english", "English"),
                             selection: $store.settings.englishSourceID, automatic: store.english)
                sourcePicker(secondLanguage, selection: $store.settings.secondSourceID, automatic: store.second)
            } header: {
                Text(tr("settings.sources.header", "Input Sources"))
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    if store.second == nil {
                        note(tr("settings.sources.add",
                                "No second language found. Add an input source in System Settings → Keyboard "
                                + "→ Text Input."))
                    }
                    shortcutNote
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Everything people need from the menu is here too: on a MacBook with a notch, macOS
            // hides menu-bar icons that do not fit, and opening the app again shows this window.
            Section {
                Toggle(tr("settings.launchAtLogin", "Launch at Login"), isOn: $launchAtLogin.isOn)
                Toggle(tr("settings.paused", "Pause Key Editor"), isOn: $store.settings.isPaused)
                HStack {
                    Spacer()
                    Button(tr("settings.quit", "Quit Key Editor")) { NSApp.terminate(nil) }
                }
            } header: {
                Text(tr("settings.general.header", "General"))
            } footer: {
                note(tr("settings.general.footer",
                        "Key Editor's ⇧ icon is in the menu bar. On a MacBook with a notch, macOS hides "
                        + "menu-bar icons that do not fit; open Key Editor again, from Applications or "
                        + "Spotlight, to come back to this window."))
            }
        }
        .formStyle(.grouped)
        .frame(width: SettingsWindow.size.width, height: SettingsWindow.size.height)
    }

    private var secondLanguage: String { Names.secondLanguage(store.second) }

    /// This rule's own key and every key no other rule uses.
    private func keys(for rule: Rule) -> [ModifierKey] {
        let unused = store.settings.unusedKeys
        return ModifierKey.allCases.filter { $0 == rule.key || unused.contains($0) }
    }

    private func sourcePicker(_ title: String, selection: Binding<String?>, automatic: InputSourceInfo?) -> some View {
        Picker(title, selection: selection) {
            Text(automatic.map { tr("settings.sources.automatic", "Automatic (%@)", $0.name) }
                ?? tr("settings.sources.none", "Automatic (none found)"))
                .tag(String?.none)
            Divider()
            ForEach(store.sources) { source in
                Text(source.name).tag(Optional(source.id))
            }
            // A chosen source the user has since removed from their input sources.
            if let chosen = selection.wrappedValue, !store.sources.contains(where: { $0.id == chosen }) {
                Text(tr("settings.sources.missing", "%@ (not enabled)", chosen)).tag(Optional(chosen))
            }
        }
    }

    @ViewBuilder private var shortcutNote: some View {
        if store.shortcut.isEnabled {
            note(tr("settings.shortcut.on",
                    "To switch, the app presses the system shortcut %@ (Select the previous input source) for you.",
                    store.shortcut.displayName))
        } else {
            note(tr("settings.shortcut.off",
                    "The system shortcut “Select the previous input source” is off, so switching to an input method "
                    + "may sometimes not take effect. Turn it on in System Settings → Keyboard → Keyboard Shortcuts "
                    + "→ Input Sources."))
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// One rule: [✓] [⇧ Left Shift] → [Switch Chinese/English] (−)
private struct RuleRow: View {
    @Binding var rule: Rule
    let keys: [ModifierKey]
    /// The second language's name, for the actions.
    let language: String
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Toggle("", isOn: $rule.isEnabled)
                .labelsHidden()
                .toggleStyle(.checkbox)
            Picker("", selection: $rule.key) {
                ForEach(keys, id: \.self) { Text(Names.key($0)).tag($0) }
            }
            .labelsHidden()
            .frame(width: 160, alignment: .leading)
            Image(systemName: "arrow.right")
                .foregroundStyle(.secondary)
            Picker("", selection: $rule.action) {
                ForEach(SwitchAction.allCases, id: \.self) { Text(Names.action($0, language: language)).tag($0) }
            }
            .labelsHidden()
            // Wide enough for long names, as in "Switch Kurdish, Sorani/English".
            .frame(width: 235, alignment: .leading)
            Spacer(minLength: 0)
            Button(action: remove) {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.borderless)
            .help(tr("settings.keys.remove", "Remove"))
        }
        .opacity(rule.isEnabled ? 1 : 0.55)
    }
}
