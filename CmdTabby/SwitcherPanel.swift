import AppKit

/// Non-activating Liquid Glass panel: a horizontal strip of large icons, one per window,
/// with the app name and window title underneath (wraps to more rows when the screen is full).
final class SwitcherPanel: NSPanel {
    /// Sizes derived from the icon size and whether window titles are shown.
    private struct Layout {
        let icon: CGFloat
        let showTitles: Bool

        var cellWidth: CGFloat { icon + 36 }
        var cellHeight: CGFloat { icon + (showTitles ? 60 : 38) }
        var cellRadius: CGFloat { icon * 0.27 }
        var panelRadius: CGFloat { icon * 0.42 }
        let padding: CGFloat = 22
        let screenMargin: CGFloat = 60
    }

    private let preferences: Preferences
    private let glass = NSGlassEffectView()
    private let rowsStack = NSStackView()
    private var cells: [CellView] = []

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

        rowsStack.orientation = .vertical
        rowsStack.alignment = .centerX
        rowsStack.spacing = 6

        glass.contentView = rowsStack
        contentView = glass
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func show(windows: [WindowItem], icons: [UInt32: NSImage], selected: Int) {
        let layout = Layout(icon: preferences.iconSize.points, showTitles: preferences.showWindowTitles)
        let visible = targetScreen()?.visibleFrame ?? .zero

        sharingType = preferences.hideFromScreenSharing ? .none : .readOnly
        alphaValue = preferences.panelOpacity
        glass.cornerRadius = layout.panelRadius
        rowsStack.edgeInsets = NSEdgeInsets(top: layout.padding, left: layout.padding,
                                            bottom: layout.padding, right: layout.padding)

        let usable = visible.width - 2 * layout.screenMargin - 2 * layout.padding
        let perRow = max(1, Int(usable / layout.cellWidth))

        cells = windows.map { CellView(item: $0, icon: icons[$0.id], layout: layout) }
        rowsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for start in stride(from: 0, to: cells.count, by: perRow) {
            let row = NSStackView(views: Array(cells[start..<min(start + perRow, cells.count)]))
            row.orientation = .horizontal
            row.spacing = 0
            rowsStack.addArrangedSubview(row)
        }
        select(selected)

        let size = rowsStack.fittingSize
        setFrame(NSRect(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2,
                        width: size.width, height: size.height), display: true)
        orderFrontRegardless()
    }

    func select(_ index: Int) {
        for (i, c) in cells.enumerated() { c.isSelected = i == index }
    }

    private func targetScreen() -> NSScreen? {
        switch preferences.panelScreen {
        case .primary:
            NSScreen.screens.first
        case .mouse:
            NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
        }
    }

    // MARK: - Cell

    private final class CellView: NSView {
        var isSelected = false { didSet { updateAppearance() } }

        init(item: WindowItem, icon: NSImage?, layout: Layout) {
            super.init(frame: .zero)
            wantsLayer = true
            layer?.cornerRadius = layout.cellRadius
            layer?.borderWidth = 1.5
            translatesAutoresizingMaskIntoConstraints = false

            let iconView = NSImageView(image: icon ?? NSImage())
            iconView.imageScaling = .scaleProportionallyUpOrDown
            iconView.translatesAutoresizingMaskIntoConstraints = false

            let name = NSTextField(labelWithString: item.appName)
            name.font = .systemFont(ofSize: 14, weight: .semibold)
            name.alignment = .center
            name.lineBreakMode = .byTruncatingTail

            var views: [NSView] = [iconView, name]
            if layout.showTitles { views.append(Self.detailLabel(for: item)) }

            let stack = NSStackView(views: views)
            stack.orientation = .vertical
            stack.alignment = .centerX
            stack.spacing = 4
            stack.setCustomSpacing(8, after: iconView)
            stack.translatesAutoresizingMaskIntoConstraints = false
            addSubview(stack)

            let maxText = layout.cellWidth - 16
            NSLayoutConstraint.activate([
                widthAnchor.constraint(equalToConstant: layout.cellWidth),
                heightAnchor.constraint(equalToConstant: layout.cellHeight),
                iconView.widthAnchor.constraint(equalToConstant: layout.icon),
                iconView.heightAnchor.constraint(equalToConstant: layout.icon),
                name.widthAnchor.constraint(lessThanOrEqualToConstant: maxText),
                stack.centerXAnchor.constraint(equalTo: centerXAnchor),
                stack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            ])
            if layout.showTitles, let detail = views.last, detail !== name {
                detail.widthAnchor.constraint(lessThanOrEqualToConstant: maxText).isActive = true
            }
            updateAppearance()
        }

        required init?(coder: NSCoder) { fatalError("not used") }

        /// Window title, prefixed with an "eye.slash" glyph when the window is minimized or its app is hidden.
        private static func detailLabel(for item: WindowItem) -> NSTextField {
            let text = NSMutableAttributedString()
            if item.isMinimized || item.isAppHidden {
                let attachment = NSTextAttachment()
                attachment.image = NSImage(systemSymbolName: "eye.slash", accessibilityDescription: "Hidden")?
                    .withSymbolConfiguration(.init(pointSize: 11, weight: .regular))
                text.append(NSAttributedString(attachment: attachment))
                text.append(NSAttributedString(string: " "))
            }
            text.append(NSAttributedString(string: item.title))
            let label = NSTextField(labelWithAttributedString: text)
            label.font = .systemFont(ofSize: 12)
            label.textColor = .secondaryLabelColor
            label.alignment = .center
            label.lineBreakMode = .byTruncatingTail
            return label
        }

        private func updateAppearance() {
            layer?.backgroundColor = isSelected ? NSColor.white.withAlphaComponent(0.16).cgColor : NSColor.clear.cgColor
            layer?.borderColor = isSelected ? NSColor.white.withAlphaComponent(0.35).cgColor : NSColor.clear.cgColor
        }
    }
}
