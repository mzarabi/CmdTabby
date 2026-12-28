import AppKit
import ApplicationServices

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let preferences = Preferences.shared
    private var statusItem: NSStatusItem?
    private let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private lazy var controller = SwitcherController(preferences: preferences)
    /// Only exists while Settings is open: its SwiftUI views are too heavy to keep around in a background app.
    private var settings: SettingsWindowController?
    private var tap: HotkeyTap!
    private let windows = WindowController()
    private let pointerDrag = PointerDragController()
    private lazy var dragSnap = SnapDragController(windows: windows)
    private let windowHotkeys = WindowAction.allCases.enumerated().map { ($1, GlobalHotkey(id: UInt32($0 + 1))) }
    private var wasTrusted = false
    private var permissionTimer: Timer?
    private var permissionObserver: NSObjectProtocol?
    private var settingsOpen = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMainMenu()
        statusLine.isEnabled = false
        preferences.onAppVisibilityChange = { [weak self] in self?.applyVisibility() }
        applyVisibility()

        tap = HotkeyTap { [controller] cmd in controller.handle(cmd) }
        controller.onClickCommit = { [weak self] in self?.tap.endSession() }
        preferences.onShortcutsChange = { [weak self] in self?.pushShortcuts() }
        preferences.onPointerDragChange = { [weak self] in self?.applyPointerDrag() }
        for (action, hotkey) in windowHotkeys {
            hotkey.onPress = { [weak self] in
                guard let self else { return }
                windows.perform(action, repeats: preferences.windowsRepeatAction)
            }
        }
        pushShortcuts()
        applyPointerDrag()
        startWhenTrusted()
    }

    /// Launching the app again (Finder, Spotlight, Dock) opens Settings, the way back in when
    /// the menu bar icon is hidden.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }

    private func pushShortcuts() {
        let recording = preferences.isRecordingShortcut
        tap.update(next: recording ? nil : preferences.switchShortcut,
                   appWindows: recording ? nil : preferences.appWindowsShortcut)
        applyWindowHotkeys()
    }

    private func applyWindowHotkeys() {
        let snaps = !preferences.isRecordingShortcut && preferences.windowsEnabled && AXIsProcessTrusted()
        for (action, hotkey) in windowHotkeys {
            hotkey.register(snaps ? preferences[windowShortcut: action] : nil)
        }
    }

    private func applyPointerDrag() {
        let allowed = preferences.pointerDragEnabled && AXIsProcessTrusted()
        pointerDrag.apply(allowed ? preferences.pointerDragConfiguration : nil)
        dragSnap.apply(enabled: preferences.dragSnapEnabled && AXIsProcessTrusted())
    }

    @objc private func showSettings() {
        let controller = settings ?? makeSettings()
        settings = controller
        controller.show()
    }

    private func makeSettings() -> SettingsWindowController {
        let controller = SettingsWindowController(preferences: preferences)
        controller.onVisibilityChange = { [weak self] open in
            guard let self else { return }
            settingsOpen = open
            applyVisibility()
            guard !open else { return }
            // Let the window finish closing first. It may have been reopened by then.
            DispatchQueue.main.async { [weak self] in
                guard let self, !settingsOpen else { return }
                settings?.window?.contentViewController = nil
                settings = nil
            }
        }
        return controller
    }

    private func applyVisibility() {
        let visibility = preferences.appVisibility
        let policy: NSApplication.ActivationPolicy = visibility.showsDock || settingsOpen ? .regular : .accessory
        if NSApp.activationPolicy() != policy {
            NSApp.setActivationPolicy(policy)
            // Switching policy deactivates the app and hides the window; bring it back.
            if settingsOpen {
                NSApp.activate()
                settings?.window?.makeKeyAndOrderFront(nil)
            }
        }

        if visibility.showsMenuBar {
            if statusItem == nil { statusItem = makeStatusItem() }
        } else if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
    }

    private func makeStatusItem() -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let icon = NSImage(named: "MenuBarIcon")
        icon?.size = NSSize(width: 18.5, height: 18.5)
        icon?.isTemplate = true
        icon?.accessibilityDescription = "CmdTabby"
        item.button?.image = icon

        let menu = NSMenu()
        menu.addItem(statusLine)
        menu.addItem(.separator())
        let settingsItem = menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit CmdTabby", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        return item
    }

    /// Without a main menu, standard shortcuts like ⌘W, ⌘Q and ⌘C do nothing in Settings.
    private func makeMainMenu() -> NSMenu {
        let main = NSMenu()
        func submenu(_ title: String) -> NSMenu {
            let menu = NSMenu(title: title)
            main.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = menu
            return menu
        }

        let appMenu = submenu("CmdTabby")
        appMenu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide CmdTabby", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
            .keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit CmdTabby", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        submenu("File").addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")

        let edit = submenu("Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let window = submenu("Window")
        window.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        NSApp.windowsMenu = window

        return main
    }

    /// Never swallow ⌘Tab without Accessibility: keep the system switcher until granted, and give it
    /// back if access is taken away while running.
    private func startWhenTrusted() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
        syncTapWithPermission()

        // The system posts this when any app's Accessibility access changes; the timer is a backstop.
        permissionObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.accessibility.api"), object: nil, queue: .main
        ) { [weak self] _ in
            // The trust flag can lag the notification slightly.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                MainActor.assumeIsolated { self?.syncTapWithPermission() }
            }
        }
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.syncTapWithPermission() }
        }
    }

    private func syncTapWithPermission() {
        let trusted = AXIsProcessTrusted()
        if trusted != wasTrusted {
            wasTrusted = trusted
            applyWindowHotkeys()
            applyPointerDrag()
        }
        if trusted && !tap.isRunning {
            tap.start()
            statusLine.title = tap.isRunning ? "Active" : "Could not start event tap"
        } else if !trusted && tap.isRunning {
            tap.stop()
            controller.handle(.cancel)
            statusLine.title = "Grant Accessibility access to enable"
        } else if !trusted {
            statusLine.title = "Grant Accessibility access to enable"
        }
    }
}

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.run()
