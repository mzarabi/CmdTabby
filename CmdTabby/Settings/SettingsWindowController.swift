import AppKit
import SwiftUI

/// A sidebar Settings window, managed from AppKit so it can be opened from anywhere
/// (menu bar, ⌘, relaunch from Finder).
final class SettingsWindowController: NSWindowController {
    private let navigation = SettingsNavigation()

    init(preferences: Preferences) {
        let host = NSHostingController(rootView: SettingsRootView(preferences: preferences, navigation: navigation))
        host.sizingOptions = []
        let window = NSWindow(contentViewController: host)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titleVisibility = .visible
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .none
        window.setContentSize(NSSize(width: 860, height: 580))
        window.contentMinSize = NSSize(width: 760, height: 480)
        window.isReleasedWhenClosed = false
        window.setFrameAutosaveName("CmdTabbySettings")
        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    func show(tab: SettingsTab? = nil) {
        if let tab { navigation.selection = tab }
        guard let window else { return }
        if !window.isVisible { window.center() }
        showWindow(nil)
        NSApp.activate()
    }
}
