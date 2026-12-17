import AppKit

/// The switcher itself: cells, selection and the themed background, without a window around it.
/// Used by `SwitcherPanel` and by the live preview in Settings, so both always look the same.
@MainActor
final class SwitcherContent {
    private let preferences: Preferences
    private let blending: NSVisualEffectView.BlendingMode
    private var cells: [SwitcherCell] = []
    private var plate: SelectionPlateView?
    private var metrics = PanelMetrics(isList: false, icon: 0)
    private var rowSizes: [Int] = []
    private(set) var selectedIndex = 0

    /// The themed background with the cells inside it.
    private(set) var view = NSView()
    /// The size `view` wants to be.
    private(set) var size = CGSize.zero

    /// - Parameter blending: what the blurred themes blur: the desktop behind the window, or views in the same window.
    init(preferences: Preferences, windows: [WindowItem], icons: [UInt32: NSImage], availableWidth: CGFloat,
         blending: NSVisualEffectView.BlendingMode) {
        self.preferences = preferences
        self.blending = blending
        metrics = currentMetrics()
        let style = CellStyle(font: preferences.fontDesign, textScale: preferences.textSize.scale,
                              radius: CGFloat(preferences.cornerRadius) * 0.65,
                              showNames: metrics.showNames, showTitles: metrics.showTitles,
                              titleAlignment: preferences.titleAlignment, labelPosition: preferences.labelPosition,
                              ellipsis: preferences.ellipsisPosition, boldSelectedTitle: preferences.boldSelectedTitle,
                              showStatusIcons: preferences.showStatusIcons)
        cells = windows.map { SwitcherCell.make(item: $0, icon: icons[$0.id], metrics: metrics, style: style) }
        let content = makeContent(metrics: metrics, availableWidth: availableWidth)
        plate = addPlate(to: content)
        view = makeBackground(around: content)
        size = content.fittingSize
    }

    /// Call with `animated: false` only after `view` has been laid out, so the plate knows where the icons are.
    func select(_ index: Int, animated: Bool = true) {
        for (i, c) in cells.enumerated() { c.setSelected(i == index, animated: animated) }
        let cell = cells.indices.contains(index) ? cells[index] : nil
        let slide = animated && metrics.slides(from: selectedIndex, to: index, rowSizes: rowSizes)
        selectedIndex = index
        plate?.move(to: cell?.selectionAnchor, cornerRadius: cell?.selectionRadius ?? 0, animated: slide)
    }

    /// The index of the cell under `point` (in `view`'s coordinates), or nil over padding and gaps.
    /// `view` must have been laid out.
    func index(at point: NSPoint) -> Int? {
        cells.firstIndex { $0.convert($0.bounds, to: view).contains(point) }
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
        rowSizes = PanelMetrics.rowSizes(count: cells.count,
                                         perRow: metrics.itemsPerRow(availableWidth: availableWidth))
        let rows = NSStackView()
        rows.orientation = .vertical
        rows.alignment = .centerX
        rows.spacing = metrics.isList ? max(metrics.spacing, 2) : 6 + metrics.spacing
        rows.edgeInsets = NSEdgeInsets(top: metrics.padding, left: metrics.padding,
                                       bottom: metrics.padding, right: metrics.padding)
        var start = 0
        for size in rowSizes {
            let row = NSStackView(views: Array(cells[start..<start + size]))
            start += size
            row.orientation = .horizontal
            row.spacing = metrics.spacing
            rows.addArrangedSubview(row)
        }
        return rows
    }

    private func addPlate(to content: NSStackView) -> SelectionPlateView {
        let plate = SelectionPlateView(liquid: preferences.liquidSelection,
                                       duration: preferences.liquidSpeed.duration)
        plate.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(plate, positioned: .below, relativeTo: nil)
        NSLayoutConstraint.activate([
            plate.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            plate.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            plate.topAnchor.constraint(equalTo: content.topAnchor),
            plate.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])
        return plate
    }

    /// Wraps the content in the chosen theme's background.
    private func makeBackground(around content: NSStackView) -> NSView {
        let radius = CGFloat(preferences.cornerRadius)
        switch preferences.panelTheme {
        case .glass:
            return makeGlass(around: content, radius: radius)
        case .frosted:
            let effect = NSVisualEffectView()
            effect.material = .hudWindow
            effect.blendingMode = blending
            effect.state = .active
            round(effect, radius: radius)
            pin(content, in: effect)
            return effect
        case .solid:
            let solid = SolidBackgroundView()
            solid.wantsLayer = true
            round(solid, radius: radius)
            pin(content, in: solid)
            return solid
        }
    }

    /// Clear Liquid Glass, tuned like the system HUDs: clear style so the wallpaper refracts, a light blur
    /// and a dim underneath for legibility, a specular rim on top, and the glass grown 1pt past the panel and
    /// clipped back so its own window-like border is cut off.
    private func makeGlass(around content: NSView, radius: CGFloat) -> NSView {
        let inner = NSView()
        let haze = NSVisualEffectView()
        haze.material = .hudWindow
        haze.blendingMode = blending
        haze.state = .active
        haze.alphaValue = 0.85
        let dim = BackdropDimView()
        dim.wantsLayer = true
        let rim = GlassRimView()
        rim.cornerRadius = radius
        for layer in [haze, dim, content, rim] { pin(layer, in: inner) }

        let bleed: CGFloat = 1
        let glass = NSGlassEffectView()
        glass.style = .clear
        glass.cornerRadius = radius + bleed
        glass.contentView = inner
        glass.translatesAutoresizingMaskIntoConstraints = false

        let host = NSView()
        host.wantsLayer = true
        host.layer?.cornerRadius = radius
        host.layer?.cornerCurve = .continuous
        host.layer?.masksToBounds = true
        host.addSubview(glass)
        NSLayoutConstraint.activate([
            glass.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: -bleed),
            glass.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: bleed),
            glass.topAnchor.constraint(equalTo: host.topAnchor, constant: -bleed),
            glass.bottomAnchor.constraint(equalTo: host.bottomAnchor, constant: bleed),
        ])
        return host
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
}

/// The solid theme's fill. A `CGColor` doesn't adapt, so it's resolved in the view's own appearance, which
/// includes the light/dark override, and again whenever that changes.
private final class SolidBackgroundView: NSView {
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateColor()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateColor()
    }

    private func updateColor() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        }
    }
}

/// A flat dim behind the labels: dark in dark mode, light in light mode, so text stays readable on clear glass.
private final class BackdropDimView: NSView {
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateColor()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateColor()
    }

    private func updateColor() {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        layer?.backgroundColor = (dark ? NSColor.black : NSColor.white).withAlphaComponent(0.2).cgColor
    }
}
