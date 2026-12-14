import AppKit

/// Non-activating panel listing windows, one cell per window. Look, layout and text follow `Preferences`.
final class SwitcherPanel: NSPanel {
    private let preferences: Preferences
    private var cells: [SwitcherCell] = []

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
        let screen = targetScreen()
        let visible = screen?.visibleFrame ?? .zero
        let metrics = currentMetrics()
        let style = CellStyle(font: preferences.fontDesign, textScale: preferences.textSize.scale,
                              selection: preferences.selectionColor.color,
                              radius: CGFloat(preferences.cornerRadius) * 0.65,
                              showNames: metrics.showNames, showTitles: metrics.showTitles)

        sharingType = preferences.hideFromScreenSharing ? .none : .readOnly
        alphaValue = preferences.panelOpacity
        appearance = preferences.colorScheme.appearance

        cells = windows.map { SwitcherCell.make(item: $0, icon: icons[$0.id], metrics: metrics, style: style) }
        let content = makeContent(metrics: metrics, availableWidth: visible.width)
        contentView = makeBackground(around: content)

        let size = content.fittingSize
        setFrame(NSRect(x: visible.midX - size.width / 2, y: originY(in: visible, height: size.height),
                        width: size.width, height: size.height), display: true)
        select(selected)
        orderFrontRegardless()
        invalidateShadow()
    }

    func select(_ index: Int) {
        for (i, c) in cells.enumerated() { c.isSelected = i == index }
    }

    // MARK: Building

    private func currentMetrics() -> PanelMetrics {
        let isList = preferences.layoutStyle == .list
        // A list with no text at all would be a column of identical-looking icons, so it always names the app.
        let names = preferences.showAppNames || (isList && !preferences.showWindowTitles)
        return PanelMetrics(isList: isList, icon: preferences.iconSize.points, textScale: preferences.textSize.scale,
                            showNames: names, showTitles: preferences.showWindowTitles, spacing: preferences.itemSpacing)
    }

    private func makeContent(metrics: PanelMetrics, availableWidth: CGFloat) -> NSStackView {
        let perRow = metrics.itemsPerRow(availableWidth: availableWidth, maxPerRow: preferences.maxPerRow)
        let rows = NSStackView()
        rows.orientation = .vertical
        rows.alignment = .centerX
        rows.spacing = metrics.isList ? max(metrics.spacing, 2) : 6 + metrics.spacing
        rows.edgeInsets = NSEdgeInsets(top: metrics.padding, left: metrics.padding,
                                       bottom: metrics.padding, right: metrics.padding)
        for start in stride(from: 0, to: cells.count, by: perRow) {
            let row = NSStackView(views: Array(cells[start..<min(start + perRow, cells.count)]))
            row.orientation = .horizontal
            row.spacing = metrics.spacing
            rows.addArrangedSubview(row)
        }
        return rows
    }

    /// Wraps the content in the chosen theme's background.
    private func makeBackground(around content: NSStackView) -> NSView {
        let radius = CGFloat(preferences.cornerRadius)
        switch preferences.panelTheme {
        case .glass:
            let glass = NSGlassEffectView()
            glass.cornerRadius = radius
            glass.contentView = content
            return glass
        case .frosted:
            let effect = NSVisualEffectView()
            effect.material = .hudWindow
            effect.blendingMode = .behindWindow
            effect.state = .active
            round(effect, radius: radius)
            pin(content, in: effect)
            return effect
        case .solid:
            let solid = NSView()
            solid.wantsLayer = true
            solid.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
            round(solid, radius: radius)
            pin(content, in: solid)
            return solid
        }
    }

    private func round(_ view: NSView, radius: CGFloat) {
        view.wantsLayer = true
        view.layer?.cornerRadius = radius
        view.layer?.masksToBounds = true
    }

    private func pin(_ content: NSView, in container: NSView) {
        content.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            content.topAnchor.constraint(equalTo: container.topAnchor),
            content.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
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
