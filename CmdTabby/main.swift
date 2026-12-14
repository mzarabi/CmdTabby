import AppKit
import ApplicationServices

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let preferences = Preferences.shared
    private var statusItem: NSStatusItem?
    private let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private lazy var controller = SwitcherController(preferences: preferences)
    private lazy var settings = SettingsWindowController(preferences: preferences)
    private var tap: HotkeyTap!
    private var permissionTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusLine.isEnabled = false
        preferences.onAppVisibilityChange = { [weak self] in self?.applyVisibility() }
        applyVisibility()

        tap = HotkeyTap { [controller] cmd in controller.handle(cmd) }
        preferences.onPreview = { [controller] in controller.preview() }
        preferences.onShortcutsChange = { [weak self] in self?.pushShortcuts() }
        pushShortcuts()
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
    }

    @objc private func showSettings() { settings.show() }

    private func applyVisibility() {
        let visibility = preferences.appVisibility
        NSApp.setActivationPolicy(visibility.showsDock ? .regular : .accessory)

        if visibility.showsMenuBar {
            if statusItem == nil { statusItem = makeStatusItem() }
        } else if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
    }

    private func makeStatusItem() -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "rectangle.on.rectangle", accessibilityDescription: "CmdTabby")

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

    /// Never swallow ⌘Tab without Accessibility: keep the system switcher until granted.
    private func startWhenTrusted() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        if AXIsProcessTrustedWithOptions(opts) {
            startTap()
            return
        }
        statusLine.title = "Grant Accessibility access to enable"
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self, AXIsProcessTrusted() else { return }
                timer.invalidate()
                self.startTap()
            }
        }
    }

    private func startTap() {
        tap.start()
        statusLine.title = tap.isRunning ? "Active" : "Could not start event tap"
    }
}

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.run()
