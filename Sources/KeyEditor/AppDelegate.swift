import AppKit
import KeyEditorCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let permission = Permission()
    private let store = SettingsStore()
    private let launchAtLogin = LaunchAtLogin()
    private lazy var engine = Engine(store: store)
    private lazy var settingsWindow = SettingsWindow(store: store, launchAtLogin: launchAtLogin)
    private var welcomeWindow: WelcomeWindow?
    /// Made on first use and made again when the language changes, since its text is set
    /// when it is built.
    private var welcome: WelcomeWindow {
        if let existing = welcomeWindow { return existing }
        let created = WelcomeWindow(permission: permission, store: store)
        welcomeWindow = created
        return created
    }
    private let version = VersionInfo(infoDictionary: Bundle.main.infoDictionary)
    private var statusItem: NSStatusItem!
    private var menu: NSMenu!
    private let stateItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let pauseItem = NSMenuItem(title: "", action: #selector(togglePause), keyEquivalent: "")
    private let settingsItem = NSMenuItem(title: "", action: #selector(showSettings), keyEquivalent: ",")
    private let permissionItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let grantItem = NSMenuItem(title: "", action: #selector(showWelcome), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
    private let languageItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let versionItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let notesItem = NSMenuItem(title: "", action: #selector(openReleaseNotes), keyEquivalent: "")
    /// Not wired straight to `terminate:`: macOS puts an icon on menu items with standard
    /// actions, and Quit would be the only row with one.
    private let quitItem = NSMenuItem(title: "", action: #selector(quit), keyEquivalent: "q")
    /// "Follow System" first, then one item per language.
    private var languageChoices: [NSMenuItem] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let folder = Snapshot.requestedFolder {
            Snapshot.write(to: folder, store: store, launchAtLogin: launchAtLogin, permission: permission) // quits when done
            return
        }
        if let running = OneCopy.other() {
            OneCopy.handOver(to: running) // quits
            return
        }
        menu = buildMenu()
        makeStatusItem()
        Log.write("version \(version.logSummary)")
        store.onChange = { [weak self] in self?.settingsChanged() }
        engine.onStateChange = { [weak self] in self?.refreshMenu() }
        permission.onChange = { [weak self] granted in self?.permissionChanged(granted) }
        launchAtLogin.onChange = { [weak self] in self?.refreshMenu() }
        engine.update(permitted: permission.isGranted)
        permission.startWatching()
        observeSystemEvents()
        refreshMenu()
        logInputSources()
        // Opening the app by hand shows a window, so a menu-bar app that otherwise stays silent
        // does not look like it failed to start. Starting at login stays quiet.
        if !permission.isGranted || CommandLine.arguments.contains("--welcome") {
            presentWelcome()
        } else if !launchedAtLogin() {
            settingsWindow.show()
        }
    }

    /// Opening the app again while it is running (Finder, Spotlight, Launchpad).
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return false
    }

    /// Key Settings, or the welcome window while the permission is missing. Shown when the app
    /// is opened again or a second copy hands over, which is also the way in when the menu-bar
    /// icon is hidden.
    private func showMainWindow() {
        if permission.isGranted { settingsWindow.show() } else { presentWelcome() }
    }

    private func makeStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "shift", accessibilityDescription: "Key Editor")
        item.menu = menu
        statusItem = item
    }

    /// Shows the welcome window; a hidden one is replaced rather than shown again.
    private func presentWelcome() {
        if let open = welcomeWindow, open.isVisible {
            open.show()
            return
        }
        welcomeWindow?.close()
        welcomeWindow = nil
        welcome.show()
    }

    private func permissionChanged(_ granted: Bool) {
        Log.write("accessibility \(granted ? "granted" : "revoked")")
        engine.update(permitted: granted)
        if granted {
            welcomeWindow?.permissionChanged(granted: true)
        } else {
            presentWelcome() // a fresh window, showing how to allow it again
        }
        refreshMenu()
    }

    private func settingsChanged() {
        engine.apply()
        refreshMenu()
    }

    /// Sleep and wake go to the log; after a wake the keyboard watch is checked.
    private func observeSystemEvents() {
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { _ in
            Log.write("system: Mac going to sleep")
        }
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Log.write("system: Mac woke")
            MainActor.assumeIsolated { self?.engine.recheck() }
        }
        DistributedNotificationCenter.default().addObserver(
            forName: OneCopy.showWindow, object: nil, queue: .main
        ) { [weak self] _ in
            Log.write("a second copy was opened; showing this one's window")
            MainActor.assumeIsolated { self?.showMainWindow() }
        }
    }

    /// Which sources and shortcut the app sees. Names and identifiers only.
    private func logInputSources() {
        let sources = InputSources.enabled().map { "\($0.name) [\($0.id)]" }.joined(separator: ", ")
        let shortcut = SystemShortcuts.selectPrevious()
        Log.write("input sources: \(sources); current \(InputSources.currentID() ?? "?"); "
            + "select-previous shortcut \(shortcut.displayName) \(shortcut.isEnabled ? "on" : "off")")
    }

    /// True when macOS started the app as a login item.
    private func launchedAtLogin() -> Bool {
        let event = NSAppleEventManager.shared().currentAppleEvent
        let byEvent = event?.eventID == AEEventID(kAEOpenApplication)
            && event?.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue
                == OSType(keyAELaunchedAsLogInItem)
        let enabled = SMAppService.mainApp.status == .enabled
        let uptime = ProcessInfo.processInfo.systemUptime
        Log.write("launch: login-item event=\(byEvent), launch-at-login on=\(enabled), uptime=\(Int(uptime))s")
        return byEvent || (enabled && uptime < 180)
    }

    // MARK: - Menu

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        stateItem.isEnabled = false
        menu.addItem(stateItem)
        menu.addItem(pauseItem)
        menu.addItem(settingsItem)
        menu.addItem(.separator())
        permissionItem.isEnabled = false
        menu.addItem(permissionItem)
        menu.addItem(grantItem)
        menu.addItem(.separator())
        menu.addItem(loginItem)

        let languages = NSMenu()
        languages.autoenablesItems = false
        let followSystem = NSMenuItem(title: "", action: #selector(chooseLanguage(_:)), keyEquivalent: "")
        followSystem.representedObject = ""
        languageChoices = [followSystem]
        for language in LanguageChoice.available {
            let item = NSMenuItem(title: language.name, action: #selector(chooseLanguage(_:)), keyEquivalent: "")
            item.representedObject = language.code
            languageChoices.append(item)
        }
        languageChoices.forEach(languages.addItem)
        languageItem.submenu = languages
        menu.addItem(languageItem)

        let debug = NSMenu()
        debug.autoenablesItems = false
        debug.addItem(NSMenuItem(title: "Write Input Sources to Log", action: #selector(writeSourcesToLog), keyEquivalent: ""))
        debug.addItem(NSMenuItem(title: "Show Welcome Window", action: #selector(showWelcome), keyEquivalent: ""))
        debug.addItem(NSMenuItem(title: "Open Logs Folder", action: #selector(openLogs), keyEquivalent: ""))
        let debugItem = NSMenuItem(title: "Debug", action: nil, keyEquivalent: "")
        debugItem.submenu = debug
        menu.addItem(debugItem)

        menu.addItem(.separator())
        versionItem.isEnabled = false
        menu.addItem(versionItem)
        menu.addItem(notesItem)
        menu.addItem(.separator())
        menu.addItem(quitItem)
        for item in menu.items + debug.items + languageChoices {
            item.target = self
        }
        return menu
    }

    private func refreshMenu() {
        let granted = permission.isGranted
        let state = engine.state
        stateItem.title = switch state {
        case .running: tr("menu.state.running", "Key Editor: On")
        case .paused: tr("menu.state.paused", "Key Editor: Paused")
        case .needsPermission: tr("menu.state.needsPermission", "Key Editor: Needs Accessibility")
        case .failed: tr("menu.state.failed", "Key Editor: Cannot Watch the Keyboard")
        }
        statusItem?.button?.appearsDisabled = state != .running
        pauseItem.title = store.settings.isPaused ? tr("menu.resume", "Resume") : tr("menu.pause", "Pause")
        pauseItem.isHidden = !granted
        settingsItem.title = tr("menu.settings", "Key Settings…")
        permissionItem.title = granted
            ? tr("menu.accessibility.granted", "Accessibility: Granted")
            : tr("menu.accessibility.notGranted", "Accessibility: Not Granted")
        grantItem.isHidden = granted
        grantItem.title = tr("menu.setUp", "Set Up Accessibility…")
        loginItem.title = tr("menu.launchAtLogin", "Launch at Login")
        loginItem.state = launchAtLogin.isOn ? .on : .off
        languageItem.title = tr("menu.language", "Language")
        languageChoices.first?.title = tr("menu.language.system", "Follow System")
        let chosen = LanguageChoice.current ?? ""
        for item in languageChoices { item.state = (item.representedObject as? String) == chosen ? .on : .off }
        // The version is a small grey footer line rather than a full-size row.
        let versionTitle = version.menuTitle(versionWord: tr("menu.version", "Version"))
        versionItem.title = versionTitle
        versionItem.attributedTitle = NSAttributedString(string: versionTitle, attributes: [
            .font: NSFont.menuFont(ofSize: 11),
            .foregroundColor: NSColor.secondaryLabelColor,
        ])
        notesItem.title = tr("menu.releaseNotes", "Release Notes…")
        quitItem.title = tr("menu.quit", "Quit")
    }

    @objc private func togglePause() {
        store.settings.isPaused.toggle()
        Log.write(store.settings.isPaused ? "paused" : "resumed")
    }

    @objc private func showSettings() { settingsWindow.show() }

    @objc private func showWelcome() { presentWelcome() }

    @objc private func chooseLanguage(_ sender: NSMenuItem) {
        let code = sender.representedObject as? String ?? ""
        LanguageChoice.current = code.isEmpty ? nil : code
        Log.write("language: \(code.isEmpty ? "follow system" : code)")
        refreshMenu()
        let welcomeWasVisible = welcomeWindow?.isVisible ?? false
        welcomeWindow?.close()
        welcomeWindow = nil
        if welcomeWasVisible { welcome.show() }
        settingsWindow.rebuild()
    }

    /// Off until the user turns it on; macOS lists it under System Settings → General → Login Items.
    @objc private func toggleLaunchAtLogin() {
        launchAtLogin.isOn.toggle()
    }

    /// Launch at Login can also be changed in System Settings, so it is read again each time.
    func menuNeedsUpdate(_ menu: NSMenu) {
        launchAtLogin.refresh()
    }

    @objc private func openReleaseNotes() { NSWorkspace.shared.open(version.releaseNotesURL) }

    @objc private func writeSourcesToLog() { logInputSources() }

    @objc private func openLogs() {
        try? FileManager.default.createDirectory(at: Log.folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(Log.folder)
    }

    @objc private func quit() { NSApp.terminate(nil) }
}
