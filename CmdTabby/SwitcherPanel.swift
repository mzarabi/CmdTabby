import AppKit

/// Non-activating panel that shows the switcher. What's inside it is built by `SwitcherContent`.
final class SwitcherPanel: NSPanel {
    private let preferences: Preferences
    private var content: SwitcherContent?
    /// The pointer moved onto the window at this index.
    var onHover: (Int) -> Void = { _ in }
    /// The window at this index was clicked.
    var onClick: (Int) -> Void = { _ in }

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
        addMouseView(to: content)
        contentView?.layoutSubtreeIfNeeded()
        content.select(selected, animated: false)
        orderFrontRegardless()
        invalidateShadow()
    }

    func select(_ index: Int) {
        content?.select(index)
    }

    private func addMouseView(to content: SwitcherContent) {
        let mouse = SwitcherMouseView(restingAt: NSEvent.mouseLocation)
        mouse.onHover = { [weak self, weak content] point in
            guard let self, let content, let index = content.index(at: content.view.convert(point, from: nil)) else { return }
            onHover(index)
        }
        mouse.onClick = { [weak self, weak content] point in
            guard let self, let content, let index = content.index(at: content.view.convert(point, from: nil)) else { return }
            onClick(index)
        }
        mouse.translatesAutoresizingMaskIntoConstraints = false
        content.view.addSubview(mouse)
        NSLayoutConstraint.activate([
            mouse.leadingAnchor.constraint(equalTo: content.view.leadingAnchor),
            mouse.trailingAnchor.constraint(equalTo: content.view.trailingAnchor),
            mouse.topAnchor.constraint(equalTo: content.view.topAnchor),
            mouse.bottomAnchor.constraint(equalTo: content.view.bottomAnchor),
        ])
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

/// Invisible layer over the switcher that reports pointer movement and clicks, in window coordinates.
private final class SwitcherMouseView: NSView {
    var onHover: (NSPoint) -> Void = { _ in }
    var onClick: (NSPoint) -> Void = { _ in }
    /// Where the pointer was when the panel appeared, until it has really moved. A pointer that just
    /// happens to be where the panel opens shouldn't take the selection.
    private var restingAt: NSPoint?

    init(restingAt: NSPoint) {
        self.restingAt = restingAt
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect],
                                       owner: self))
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseMoved(with event: NSEvent) {
        if let start = restingAt {
            let now = NSEvent.mouseLocation
            guard hypot(now.x - start.x, now.y - start.y) > 3 else { return }
            restingAt = nil
        }
        onHover(event.locationInWindow)
    }

    override func mouseDown(with event: NSEvent) {
        onClick(event.locationInWindow)
    }

    // ⌃-click can arrive as a right click, and ⌃ may be held for the switcher shortcut.
    override func rightMouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { onClick(event.locationInWindow) }
    }
}
