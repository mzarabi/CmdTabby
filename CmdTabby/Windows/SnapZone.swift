import CoreGraphics

/// Which action dragging a window to the edge of a screen means. Points and screens are in
/// Accessibility's coordinates, and `screens` are visible frames.
nonisolated enum SnapZone {
    static let edgeMargin: CGFloat = 8
    static let cornerSize: CGFloat = 40

    struct Zone: Equatable {
        /// `nil` for the thirds and two-thirds along the sides, which have no shortcut.
        let action: WindowAction?
        /// Where the window goes, on the screen the pointer is at.
        let frame: CGRect
    }

    private enum Region {
        case action(WindowAction)
        case third(Int)
        case twoThirds(onLeft: Bool)
    }

    static func zone(at point: CGPoint, screens: [CGRect]) -> Zone? {
        guard let screen = screens.first(where: { $0.insetBy(dx: -edgeMargin, dy: -edgeMargin).contains(point) }),
            let region = region(at: point, in: screen)
        else { return nil }
        switch region {
        case .action(let action):
            return WindowGeometry.target(action, window: screen, screens: [screen]).map { Zone(action: action, frame: $0) }
        case .third(let index):
            return Zone(action: nil, frame: third(index, of: screen))
        case .twoThirds(let onLeft):
            let first = third(onLeft ? 0 : 1, of: screen), last = third(onLeft ? 1 : 2, of: screen)
            return Zone(action: nil, frame: first.union(last))
        }
    }

    /// A full-height third of the screen, the last one taking what the others leave.
    private static func third(_ index: Int, of screen: CGRect) -> CGRect {
        let start = screen.minX + (screen.width * CGFloat(index) / 3).rounded(.down)
        let end = index == 2 ? screen.maxX : screen.minX + (screen.width * CGFloat(index + 1) / 3).rounded(.down)
        return CGRect(x: start, y: screen.minY, width: end - start, height: screen.height)
    }

    private static func region(at point: CGPoint, in screen: CGRect) -> Region? {
        let left = point.x <= screen.minX + edgeMargin
        let right = point.x >= screen.maxX - edgeMargin
        let top = point.y <= screen.minY + edgeMargin
        let bottom = point.y >= screen.maxY - edgeMargin
        let nearLeft = point.x <= screen.minX + cornerSize
        let nearRight = point.x >= screen.maxX - cornerSize
        let nearTop = point.y <= screen.minY + cornerSize
        let nearBottom = point.y >= screen.maxY - cornerSize

        if (left && nearTop) || (top && nearLeft) { return .action(.topLeft) }
        if (right && nearTop) || (top && nearRight) { return .action(.topRight) }
        if (left && nearBottom) || (bottom && nearLeft) { return .action(.bottomLeft) }
        if (right && nearBottom) || (bottom && nearRight) { return .action(.bottomRight) }
        if left || right {
            let offset = point.y - screen.midY
            let reach = screen.height / 6
            if offset < -reach { return .twoThirds(onLeft: left) }
            if offset > reach { return .third(left ? 0 : 2) }
            return .action(left ? .leftHalf : .rightHalf)
        }
        if top { return .action(.maximize) }
        if bottom { return .action(.bottomHalf) }
        return nil
    }
}
