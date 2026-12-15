import AppKit

/// What every cell needs to look right, resolved from `Preferences` once per show.
struct CellStyle {
    let font: FontDesign
    let textScale: CGFloat
    let selection: SelectionColor
    let radius: CGFloat
    let showNames: Bool
    let showTitles: Bool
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
        ring.layer?.cornerRadius = min(style.radius, (iconSize + 2 * Self.ringOutset) / 2)
        ring.translatesAutoresizingMaskIntoConstraints = false
        addSubview(ring, positioned: .below, relativeTo: icon)
        NSLayoutConstraint.activate([
            ring.leadingAnchor.constraint(equalTo: icon.leadingAnchor, constant: -Self.ringOutset),
            ring.trailingAnchor.constraint(equalTo: icon.trailingAnchor, constant: Self.ringOutset),
            ring.topAnchor.constraint(equalTo: icon.topAnchor, constant: -Self.ringOutset),
            ring.bottomAnchor.constraint(equalTo: icon.bottomAnchor, constant: Self.ringOutset),
        ])
        outline = ring
        nameField = name
        titleField = title
        updateAppearance()
    }

    /// How far the outline sits outside the icon.
    private static let ringOutset: CGFloat = 6

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateAppearance()
    }

    private func updateAppearance() {
        updateOutline()
        nameField?.textColor = isSelected ? .labelColor : .secondaryLabelColor
        titleField?.textColor = isSelected ? NSColor.labelColor.withAlphaComponent(0.75) : .secondaryLabelColor
    }

    /// Glass: a translucent fill with a thin bright edge and a soft glow. Otherwise: a solid colored ring.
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
        // A thin, soft ring floating outside the icon: no fill, just a faint glow.
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let edge = dark ? NSColor.white : NSColor.black
        layer.borderWidth = 1.5
        layer.borderColor = edge.withAlphaComponent(dark ? 0.5 : 0.35).cgColor
        layer.backgroundColor = NSColor.clear.cgColor
        layer.shadowColor = edge.cgColor
        layer.shadowOpacity = dark ? 0.3 : 0.18
        layer.shadowRadius = 6
        layer.shadowOffset = .zero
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
        Self.makeSingleLine(label)
        return label
    }

    /// Window title, prefixed with an "eye.slash" glyph when the window is minimized or its app is hidden.
    fileprivate static func titleLabel(_ item: WindowItem, style: CellStyle, alignment: NSTextAlignment) -> NSTextField {
        let text = NSMutableAttributedString()
        if item.isMinimized || item.isAppHidden {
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
        Self.makeSingleLine(label)
        return label
    }

    /// One line, cut off with "…" when it doesn't fit, never wrapped onto more lines.
    private static func makeSingleLine(_ label: NSTextField) {
        label.maximumNumberOfLines = 1
        label.usesSingleLineMode = true
        label.lineBreakMode = .byTruncatingTail
        label.cell?.truncatesLastVisibleLine = true
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    }
}

/// Icon on top, labels underneath.
private final class StripCell: SwitcherCell {
    init(item: WindowItem, icon: NSImage?, metrics: PanelMetrics, style: CellStyle) {
        super.init(style: style)
        let iconView = Self.iconView(icon, size: metrics.icon)
        let name = style.showNames ? Self.nameLabel(item, style: style, alignment: .center) : nil
        let title = style.showTitles ? Self.titleLabel(item, style: style, alignment: .center) : nil
        let labels = [name, title].compactMap { $0 }

        let stack = NSStackView(views: [iconView] + labels)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 4
        stack.setCustomSpacing(PanelMetrics.iconToLabelGap, after: iconView)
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
