import AppKit
import ApplicationServices

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let controller = SwitcherController()
    private var tap: HotkeyTap!
    private var permissionTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "rectangle.on.rectangle", accessibilityDescription: "CmdTabby")

        let menu = NSMenu()
        statusLine.isEnabled = false
        menu.addItem(statusLine)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit CmdTabby", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu

        tap = HotkeyTap { [controller] cmd in controller.handle(cmd) }
        startWhenTrusted()
    }

    /// Never swallow ⌘Tab without Accessibility: keep the system switcher until granted.
    private func startWhenTrusted() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        if AXIsProcessTrustedWithOptions(opts) {
            tap.start()
            statusLine.title = tap.isRunning ? "Active" : "Could not start event tap"
            return
        }
        statusLine.title = "Grant Accessibility access to enable"
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] t in
            MainActor.assumeIsolated {
                guard let self, AXIsProcessTrusted() else { return }
                t.invalidate()
                self.tap.start()
                self.statusLine.title = self.tap.isRunning ? "Active" : "Could not start event tap"
            }
        }
    }
}

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
