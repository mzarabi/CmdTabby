import AppKit

/// Non-activating Liquid Glass panel: a horizontal strip of large icons, one per window,
/// with the app name and window title underneath (wraps to more rows when the screen is full).
final class SwitcherPanel: NSPanel {
    private enum Metrics {
        static let cellWidth: CGFloat = 132
        static let cellHeight: CGFloat = 156
        static let iconSize: CGFloat = 96
        static let padding: CGFloat = 22
        static let cornerRadius: CGFloat = 40
        static let screenMargin: CGFloat = 60
    }

    private let glass = NSGlassEffectView()
    private let rowsStack = NSStackView()
    private var cells: [CellView] = []

    init() {
        super.init(contentRect: .zero,
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        hidesOnDeactivate = false
        sharingType = .none // hidden from screen sharing/recording

        rowsStack.orientation = .vertical
        rowsStack.alignment = .centerX
        rowsStack.spacing = 6
        rowsStack.edgeInsets = NSEdgeInsets(top: Metrics.padding, left: Metrics.padding,
                                            bottom: Metrics.padding, right: Metrics.padding)

        glass.cornerRadius = Metrics.cornerRadius
        glass.contentView = rowsStack
        contentView = glass
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func show(windows: [WindowItem], icons: [UInt32: NSImage], selected: Int) {
        let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? .zero

        let usable = visible.width - 2 * Metrics.screenMargin - 2 * Metrics.padding
        let perRow = max(1, Int(usable / Metrics.cellWidth))

        cells = windows.map { CellView(item: $0, icon: icons[$0.id]) }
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

    // MARK: - Cell

    private final class CellView: NSView {
        var isSelected = false { didSet { updateAppearance() } }

        init(item: WindowItem, icon: NSImage?) {
            super.init(frame: .zero)
            wantsLayer = true
            layer?.cornerRadius = 26
            layer?.borderWidth = 1.5
            translatesAutoresizingMaskIntoConstraints = false

            let iconView = NSImageView(image: icon ?? NSImage())
            iconView.imageScaling = .scaleProportionallyUpOrDown
            iconView.translatesAutoresizingMaskIntoConstraints = false

            let name = NSTextField(labelWithString: item.appName)
            name.font = .systemFont(ofSize: 14, weight: .semibold)
            name.alignment = .center
            name.lineBreakMode = .byTruncatingTail

            let detail = Self.detailLabel(for: item)

            let stack = NSStackView(views: [iconView, name, detail])
            stack.orientation = .vertical
            stack.alignment = .centerX
            stack.spacing = 4
            stack.setCustomSpacing(8, after: iconView)
            stack.translatesAutoresizingMaskIntoConstraints = false
            addSubview(stack)

            NSLayoutConstraint.activate([
                widthAnchor.constraint(equalToConstant: Metrics.cellWidth),
                heightAnchor.constraint(equalToConstant: Metrics.cellHeight),
                iconView.widthAnchor.constraint(equalToConstant: Metrics.iconSize),
                iconView.heightAnchor.constraint(equalToConstant: Metrics.iconSize),
                name.widthAnchor.constraint(lessThanOrEqualToConstant: Metrics.cellWidth - 16),
                detail.widthAnchor.constraint(lessThanOrEqualToConstant: Metrics.cellWidth - 16),
                stack.centerXAnchor.constraint(equalTo: centerXAnchor),
                stack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            ])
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
