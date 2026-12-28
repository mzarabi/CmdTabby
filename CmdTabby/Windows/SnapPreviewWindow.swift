import AppKit

/// The outline of where a dragged window will go. Clicks pass through it.
final class SnapPreviewWindow: NSWindow {
    private static let inset: CGFloat = 6

    init() {
        super.init(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        isReleasedWhenClosed = false
        sharingType = .none

        let effect = NSVisualEffectView()
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 14
        effect.layer?.cornerCurve = .continuous
        effect.layer?.masksToBounds = true
        effect.layer?.borderWidth = 1.5
        effect.layer?.borderColor = NSColor.white.withAlphaComponent(0.35).cgColor
        contentView = effect
    }

    /// `frame` is in Accessibility's coordinates.
    func show(_ frame: CGRect) {
        guard let primary = NSScreen.screens.first else { return }
        let target = WindowGeometry.flipped(frame, primaryHeight: primary.frame.height)
            .insetBy(dx: Self.inset, dy: Self.inset)
        if isVisible {
            animator().setFrame(target, display: true)
        } else {
            setFrame(target, display: true)
            alphaValue = 0
            orderFrontRegardless()
            animator().alphaValue = 1
        }
    }

    func hide() {
        guard isVisible else { return }
        orderOut(nil)
    }
}
