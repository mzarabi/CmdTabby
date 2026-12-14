import AppKit

/// What every cell needs to look right, resolved from `Preferences` once per show.
struct CellStyle {
    let font: FontDesign
    let textScale: CGFloat
    let selection: NSColor
    let radius: CGFloat
    let showNames: Bool
    let showTitles: Bool
}

/// One window in the switcher: an icon with labels, as a tile (strip) or a row (list).
class SwitcherCell: NSView {
    var isSelected = false { didSet { updateAppearance() } }
    private let style: CellStyle

    fileprivate init(style: CellStyle, radius: CGFloat) {
        self.style = style
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = radius
        layer?.borderWidth = 1.5
        translatesAutoresizingMaskIntoConstraints = false
        updateAppearance()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    static func make(item: WindowItem, icon: NSImage?, metrics: PanelMetrics, style: CellStyle) -> SwitcherCell {
        metrics.isList
            ? ListCell(item: item, icon: icon, metrics: metrics, style: style)
            : StripCell(item: item, icon: icon, metrics: metrics, style: style)
    }

    private func updateAppearance() {
        layer?.backgroundColor = isSelected ? style.selection.withAlphaComponent(0.3).cgColor : NSColor.clear.cgColor
        layer?.borderColor = isSelected ? style.selection.withAlphaComponent(0.6).cgColor : NSColor.clear.cgColor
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
        label.lineBreakMode = .byTruncatingTail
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
        label.textColor = .secondaryLabelColor
        label.alignment = alignment
        label.lineBreakMode = .byTruncatingTail
        return label
    }
}

/// Icon on top, labels underneath.
private final class StripCell: SwitcherCell {
    init(item: WindowItem, icon: NSImage?, metrics: PanelMetrics, style: CellStyle) {
        super.init(style: style, radius: style.radius)
        let iconView = Self.iconView(icon, size: metrics.icon)
        var views: [NSView] = [iconView]
        if style.showNames { views.append(Self.nameLabel(item, style: style, alignment: .center)) }
        if style.showTitles { views.append(Self.titleLabel(item, style: style, alignment: .center)) }

        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 4
        stack.setCustomSpacing(10, after: iconView)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        let maxText = metrics.cellWidth - 2 * PanelMetrics.stripInset
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: metrics.cellWidth),
            heightAnchor.constraint(equalToConstant: metrics.cellHeight),
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: PanelMetrics.stripInset),
        ])
        for label in views.dropFirst() {
            label.widthAnchor.constraint(lessThanOrEqualToConstant: maxText).isActive = true
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }
}

/// Icon on the left, labels stacked beside it.
private final class ListCell: SwitcherCell {
    init(item: WindowItem, icon: NSImage?, metrics: PanelMetrics, style: CellStyle) {
        super.init(style: style, radius: min(style.radius, metrics.listRowHeight / 2))
        let iconView = Self.iconView(icon, size: metrics.listIcon)

        var labels: [NSView] = []
        if style.showNames { labels.append(Self.nameLabel(item, style: style, alignment: .left)) }
        if style.showTitles { labels.append(Self.titleLabel(item, style: style, alignment: .left)) }
        let text = NSStackView(views: labels)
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
            text.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 12),
            text.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -14),
            text.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("not used") }
}
