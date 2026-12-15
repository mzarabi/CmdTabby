import AppKit

/// What every cell needs to look right, resolved from `Preferences` once per show.
struct CellStyle {
    let font: FontDesign
    let textScale: CGFloat
    let selection: SelectionColor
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
/// Selection is shown by an outline around the icon and a brighter app name, not by highlighting the whole cell.
class SwitcherCell: NSView {
    var isSelected = false { didSet { updateAppearance() } }
    private let style: CellStyle
    private var outline: NSView?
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
    fileprivate func finishSetup(icon: NSView, iconSize: CGFloat, name: NSTextField?, title: NSTextField?) {
        let ring = NSView()
        ring.wantsLayer = true
        ring.layer?.cornerRadius = min(style.radius, (iconSize + 2 * ringOutset) / 2)
        ring.translatesAutoresizingMaskIntoConstraints = false
        addSubview(ring, positioned: .below, relativeTo: icon)
        NSLayoutConstraint.activate([
            ring.leadingAnchor.constraint(equalTo: icon.leadingAnchor, constant: -ringOutset),
            ring.trailingAnchor.constraint(equalTo: icon.trailingAnchor, constant: ringOutset),
            ring.topAnchor.constraint(equalTo: icon.topAnchor, constant: -ringOutset),
            ring.bottomAnchor.constraint(equalTo: icon.bottomAnchor, constant: ringOutset),
        ])
        outline = ring
        nameField = name
        titleField = title
        updateAppearance()
    }

    /// How far the outline sits outside the icon.
    /// Glass: the plate sits just outside the icon, a soft frame around it.
    private var ringOutset: CGFloat { style.selection.isGlass ? 4 : 6 }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateAppearance()
    }

    private func updateAppearance() {
        updateOutline()
        nameField?.textColor = isSelected ? .labelColor : .secondaryLabelColor
        // The title is an attributed string, so color and font go on the text itself; the field's own
        // `textColor` would be ignored and the text would fall back to full white.
        if let title = titleField {
            let weight: NSFont.Weight = isSelected && style.boldSelectedTitle ? .bold : .regular
            let text = NSMutableAttributedString(attributedString: title.attributedStringValue)
            text.addAttributes([
                .foregroundColor: NSColor.labelColor.withAlphaComponent(0.38),
                .font: style.font.font(size: 12 * style.textScale, weight: weight),
            ], range: NSRange(location: 0, length: text.length))
            title.attributedStringValue = text
        }
    }

    /// Glass: a soft frosted plate behind the icon. Otherwise: a solid colored ring.
    private func updateOutline() {
        guard let layer = outline?.layer else { return }
        guard isSelected else {
            layer.borderWidth = 0
            layer.backgroundColor = NSColor.clear.cgColor
            layer.shadowOpacity = 0
            return
        }
        guard style.selection.isGlass else {
            layer.borderWidth = 3
            layer.borderColor = style.selection.color.withAlphaComponent(0.95).cgColor
            layer.backgroundColor = NSColor.clear.cgColor
            layer.shadowOpacity = 0
            return
        }
        // A frosted plate behind the icon, with no edge line: it separates from the glass on its own.
        // Light mode needs a heavier fill because the glass behind it is lighter.
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        layer.backgroundColor = (dark ? NSColor.white.withAlphaComponent(0.14)
                                      : NSColor.black.withAlphaComponent(0.30)).cgColor
        layer.borderWidth = 0
        layer.shadowOpacity = 0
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
        finishSetup(icon: iconView, iconSize: metrics.icon, name: name, title: title)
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
        finishSetup(icon: iconView, iconSize: metrics.listIcon, name: name, title: title)
    }

    required init?(coder: NSCoder) { fatalError("not used") }
}
