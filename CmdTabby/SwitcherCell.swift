import AppKit

/// What every cell needs to look right, resolved from `Preferences` once per show.
struct CellStyle {
    let font: FontDesign
    let textScale: CGFloat
    let radius: CGFloat
    let showNames: Bool
    let showTitles: Bool
    let titleAlignment: TitleAlignment
    let labelPosition: LabelPosition
    let ellipsis: EllipsisPosition
    let boldSelectedTitle: Bool
    let showStatusIcons: Bool
}

/// One window in the switcher: an icon with labels, as a tile (strip) or a row (list).
/// Selection is shown by the plate behind the icon (see `SelectionPlateView`) and by a brighter app name, not by highlighting the whole cell.
class SwitcherCell: NSView {
    private(set) var isSelected = false
    private let style: CellStyle
    /// The area around the icon that selection is drawn in: the glass plate goes here.
    private(set) var selectionAnchor: NSView?
    private(set) var selectionRadius: CGFloat = 0
    private var icon: NSImageView?
    private var nameField: NSTextField?
    private var titleField: NSTextField?

    fileprivate init(style: CellStyle) {
        self.style = style
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    static func make(item: WindowItem, icon: NSImage?, metrics: PanelMetrics, style: CellStyle) -> SwitcherCell {
        metrics.isList
            ? ListCell(item: item, icon: icon, metrics: metrics, style: style)
            : StripCell(item: item, icon: icon, metrics: metrics, style: style)
    }

    /// Call once, after the subviews are in place.
    fileprivate func finishSetup(item: WindowItem, icon: NSImageView, iconSize: CGFloat,
                                 name: NSTextField?, title: NSTextField?) {
        self.icon = icon
        let ring = NSView()
        ring.wantsLayer = true
        selectionRadius = min(style.radius, (iconSize + 2 * ringOutset) / 2)
        ring.translatesAutoresizingMaskIntoConstraints = false
        addSubview(ring, positioned: .below, relativeTo: icon)
        NSLayoutConstraint.activate([
            ring.leadingAnchor.constraint(equalTo: icon.leadingAnchor, constant: -ringOutset),
            ring.trailingAnchor.constraint(equalTo: icon.trailingAnchor, constant: ringOutset),
            ring.topAnchor.constraint(equalTo: icon.topAnchor, constant: -ringOutset),
            ring.bottomAnchor.constraint(equalTo: icon.bottomAnchor, constant: ringOutset),
        ])
        selectionAnchor = ring
        nameField = name
        titleField = title
        updateAppearance()
    }

    /// How far the selection area reaches outside the icon.
    private var ringOutset: CGFloat { 4 }

    func setSelected(_ selected: Bool, animated: Bool) {
        guard selected != isSelected else { return }
        isSelected = selected
        let animate = animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        NSAnimationContext.runAnimationGroup { context in
            context.duration = animate ? 0.16 : 0
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            context.allowsImplicitAnimation = animate
            CATransaction.begin()
            CATransaction.setDisableActions(!animate)
            updateAppearance()
            CATransaction.commit()
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateAppearance()
    }

    private func updateAppearance() {
        nameField?.textColor = isSelected ? .labelColor : .secondaryLabelColor
        // The title is an attributed string, so color and font go on the text itself; the field's own
        // `textColor` would be ignored and the text would fall back to full white.
        if let title = titleField {
            let weight: NSFont.Weight = isSelected && style.boldSelectedTitle ? .bold : .regular
            let text = NSMutableAttributedString(attributedString: title.attributedStringValue)
            // Adding alpha resolves the color right away, so it has to happen in this view's appearance,
            // which includes the light/dark override.
            var color = NSColor.labelColor
            effectiveAppearance.performAsCurrentDrawingAppearance {
                color = NSColor.labelColor.withAlphaComponent(0.38)
            }
            text.addAttributes([
                .foregroundColor: color,
                .font: style.font.font(size: 12 * style.textScale, weight: weight),
            ], range: NSRange(location: 0, length: text.length))
            title.attributedStringValue = text
        }
    }

    fileprivate static func iconView(_ icon: NSImage?, size: CGFloat) -> NSImageView {
        let view = NSImageView(image: icon ?? NSImage())
        view.imageScaling = .scaleProportionallyUpOrDown
        view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            view.widthAnchor.constraint(equalToConstant: size),
            view.heightAnchor.constraint(equalToConstant: size),
        ])
        return view
    }

    fileprivate static func nameLabel(_ item: WindowItem, style: CellStyle, alignment: NSTextAlignment) -> NSTextField {
        let label = NSTextField(labelWithString: item.appName)
        label.font = style.font.font(size: 14 * style.textScale, weight: .semibold)
        label.alignment = alignment
        Self.makeSingleLine(label, style: style)
        return label
    }

    /// Window title, prefixed with an "eye.slash" glyph when the window is minimized or its app is hidden.
    fileprivate static func titleLabel(_ item: WindowItem, style: CellStyle, alignment: NSTextAlignment) -> NSTextField {
        let text = NSMutableAttributedString()
        if style.showStatusIcons && (item.isMinimized || item.isAppHidden) {
            let attachment = NSTextAttachment()
            attachment.image = NSImage(systemSymbolName: "eye.slash", accessibilityDescription: "Hidden")?
                .withSymbolConfiguration(.init(pointSize: 11 * style.textScale, weight: .regular))
            text.append(NSAttributedString(attachment: attachment))
            text.append(NSAttributedString(string: " "))
        }
        text.append(NSAttributedString(string: item.title))
        let label = NSTextField(labelWithAttributedString: text)
        label.font = style.font.font(size: 12 * style.textScale, weight: .regular)
        label.alignment = alignment
        Self.makeSingleLine(label, style: style)
        return label
    }

    /// One line, cut off with "…" when it doesn't fit, never wrapped onto more lines.
    private static func makeSingleLine(_ label: NSTextField, style: CellStyle) {
        label.maximumNumberOfLines = 1
        label.usesSingleLineMode = true
        label.lineBreakMode = style.ellipsis.lineBreakMode
        label.cell?.truncatesLastVisibleLine = true
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    }
}

/// Icon on top, labels underneath.
private final class StripCell: SwitcherCell {
    init(item: WindowItem, icon: NSImage?, metrics: PanelMetrics, style: CellStyle) {
        super.init(style: style)
        let iconView = Self.iconView(icon, size: metrics.icon)
        let name = style.showNames ? Self.nameLabel(item, style: style, alignment: style.titleAlignment.textAlignment) : nil
        let title = style.showTitles ? Self.titleLabel(item, style: style, alignment: style.titleAlignment.textAlignment) : nil
        let labels = [name, title].compactMap { $0 }
        let labelsOnTop = style.labelPosition == .top

        let stack = NSStackView(views: labelsOnTop ? labels + [iconView] : [iconView] + labels)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 4
        if let adjacent = labelsOnTop ? labels.last : iconView {
            stack.setCustomSpacing(PanelMetrics.iconToLabelGap, after: adjacent)
        }
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        let maxText = metrics.cellWidth - 2 * PanelMetrics.stripLabelInset
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: metrics.cellWidth),
            heightAnchor.constraint(equalToConstant: metrics.cellHeight),
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: PanelMetrics.stripInset),
        ])
        for label in labels {
            label.widthAnchor.constraint(lessThanOrEqualToConstant: maxText).isActive = true
            // Left/right alignment needs the label to span the tile, or it would hug the center.
            if style.titleAlignment != .center { label.widthAnchor.constraint(equalToConstant: maxText).isActive = true }
        }
        finishSetup(item: item, icon: iconView, iconSize: metrics.icon, name: name, title: title)
    }

    required init?(coder: NSCoder) { fatalError("not used") }
}

/// Icon on the left, labels stacked beside it.
private final class ListCell: SwitcherCell {
    init(item: WindowItem, icon: NSImage?, metrics: PanelMetrics, style: CellStyle) {
        super.init(style: style)
        let iconView = Self.iconView(icon, size: metrics.listIcon)
        let name = style.showNames ? Self.nameLabel(item, style: style, alignment: .left) : nil
        let title = style.showTitles ? Self.titleLabel(item, style: style, alignment: .left) : nil

        let text = NSStackView(views: [name, title].compactMap { $0 })
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 1
        text.translatesAutoresizingMaskIntoConstraints = false

        addSubview(iconView)
        addSubview(text)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: metrics.listRowWidth),
            heightAnchor.constraint(equalToConstant: metrics.listRowHeight),
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            text.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 14),
            text.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -14),
            text.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        finishSetup(item: item, icon: iconView, iconSize: metrics.listIcon, name: name, title: title)
    }

    required init?(coder: NSCoder) { fatalError("not used") }
}
