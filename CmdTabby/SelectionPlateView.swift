import AppKit

/// The glass selection: one frosted plate shared by all cells, so it can slide from icon to icon.
/// Covers the panel's content, below the cells. The plate is a plain layer, so AppKit leaves its geometry alone.
final class SelectionPlateView: NSView {
    private let plate = CALayer()

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.addSublayer(plate)
        plate.isHidden = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateColor()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateColor()
    }

    /// Puts the plate behind `anchor`, springing over from wherever it is now if `animated`.
    func move(to anchor: NSView?, cornerRadius: CGFloat, animated: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        guard let anchor else {
            plate.isHidden = true
            return
        }
        // Mid-slide (Tab held down), carry on from where the plate is on screen.
        let from = plate.presentation()?.position ?? plate.position
        let wasVisible = !plate.isHidden
        plate.removeAnimation(forKey: "slide")
        plate.frame = convert(anchor.bounds, from: anchor)
        plate.cornerRadius = cornerRadius
        plate.isHidden = false
        guard animated, wasVisible, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let slide = CASpringAnimation(perceptualDuration: 0.18, bounce: 0)
        slide.keyPath = "position"
        slide.fromValue = from
        slide.toValue = plate.position
        slide.duration = slide.settlingDuration
        plate.add(slide, forKey: "slide")
    }

    private func updateColor() {
        // No edge line. Light mode needs a heavier fill because the glass behind it is lighter.
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        plate.backgroundColor = (dark ? NSColor.white.withAlphaComponent(0.14)
                                      : NSColor.black.withAlphaComponent(0.30)).cgColor
        CATransaction.commit()
    }
}
