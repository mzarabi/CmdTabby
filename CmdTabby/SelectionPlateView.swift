import AppKit

/// The glass selection: one frosted plate shared by all cells, so it can flow from icon to icon.
/// Covers the panel's content, below the cells. The plate is a bare layer, so AppKit leaves its geometry alone.
final class SelectionPlateView: NSView {
    private let plate = CAShapeLayer()
    private let liquid: Bool
    private let duration: Double
    /// The last animated move, so a press that interrupts it knows where it was headed.
    private var drop: LiquidDrop?

    /// - Parameters:
    ///   - liquid: whether the plate flows between icons as liquid, or just slides.
    ///   - duration: how long the liquid takes, in seconds.
    init(liquid: Bool, duration: Double) {
        self.liquid = liquid
        self.duration = duration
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

    /// Puts the plate behind `anchor`, flowing or sliding over if `animated`.
    func move(to anchor: NSView?, cornerRadius: CGFloat, animated: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let previous = drop
        // Mid-slide (Tab held down), the slide carries on from where the plate is on screen.
        let onScreen = plate.presentation()?.path ?? plate.path
        let wasMoving = plate.animation(forKey: "drop") != nil
        plate.removeAnimation(forKey: "drop")
        drop = nil
        guard let anchor else {
            plate.isHidden = true
            return
        }
        let target = convert(anchor.bounds, from: anchor)
        let from = plate.path?.boundingBoxOfPath
        let wasVisible = !plate.isHidden
        plate.frame = bounds
        plate.path = LiquidDrop.resting(target, radius: cornerRadius)
        plate.isHidden = false
        guard animated, wasVisible, let from,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        guard liquid else {
            plate.add(slide(from: onScreen), forKey: "drop")
            return
        }
        let next = if wasMoving, let previous {
            previous.continuing(to: target, radius: cornerRadius)
        } else {
            LiquidDrop(from: from, to: target, radius: cornerRadius)
        }
        drop = next
        plate.add(animation(for: next), forKey: "drop")
    }

    private func slide(from path: CGPath?) -> CAAnimation {
        let slide = CASpringAnimation(perceptualDuration: 0.18, bounce: 0)
        slide.keyPath = "path"
        slide.fromValue = path
        slide.toValue = plate.path
        slide.duration = slide.settlingDuration
        return slide
    }

    private func animation(for drop: LiquidDrop) -> CAAnimation {
        let steps = 66
        let animation = CAKeyframeAnimation(keyPath: "path")
        animation.values = (0...steps).map { drop.path(at: Double($0) / Double(steps)) }
        animation.duration = duration
        return animation
    }

    private func updateColor() {
        // No edge line. Light mode needs a heavier fill because the glass behind it is lighter.
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        plate.fillColor = (dark ? NSColor.white.withAlphaComponent(0.14)
                                      : NSColor.black.withAlphaComponent(0.30)).cgColor
        CATransaction.commit()
    }
}
