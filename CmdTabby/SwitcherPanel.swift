import AppKit

/// Non-activating panel that shows the switcher. What's inside it is built by `SwitcherContent`.
final class SwitcherPanel: NSPanel {
    private let preferences: Preferences
    private var content: SwitcherContent?

    init(preferences: Preferences) {
        self.preferences = preferences
        super.init(contentRect: .zero,
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        hidesOnDeactivate = false
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func show(windows: [WindowItem], icons: [UInt32: NSImage], selected: Int) {
        let visible = targetScreen()?.visibleFrame ?? .zero

        sharingType = preferences.hideFromScreenSharing ? .none : .readOnly
        alphaValue = preferences.panelOpacity
        appearance = preferences.colorScheme.appearance

        let content = SwitcherContent(preferences: preferences, windows: windows, icons: icons,
                                      availableWidth: visible.width, blending: .behindWindow)
        self.content = content
        contentView = content.view

        let size = content.size
        setFrame(NSRect(x: visible.midX - size.width / 2, y: originY(in: visible, height: size.height),
                        width: size.width, height: size.height), display: true)
        contentView?.layoutSubtreeIfNeeded()
        content.select(selected, animated: false)
        orderFrontRegardless()
        invalidateShadow()
    }

    func select(_ index: Int) {
        content?.select(index)
    }

    /// Hides the panel and lets go of everything it was showing. The next `show` builds it again.
    func dismiss() {
        orderOut(nil)
        contentView = nil
        content = nil
    }

    // MARK: Placement

    private func targetScreen() -> NSScreen? {
        switch preferences.panelScreen {
        case .primary:
            NSScreen.screens.first
        case .mouse:
            NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
        }
    }

    private func originY(in visible: NSRect, height: CGFloat) -> CGFloat {
        let edgeMargin: CGFloat = 80
        switch preferences.panelPosition {
        case .top: return visible.maxY - edgeMargin - height
        case .center: return visible.midY - height / 2
        case .bottom: return visible.minY + edgeMargin
        }
    }
}
