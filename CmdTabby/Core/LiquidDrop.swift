import CoreGraphics
import Foundation

/// How the glass selection moves from one icon to the next, as water: the plate softens, pours over to the new
/// icon, fills up around it, and drags what's left of itself out of the old one. Pure geometry.
///
/// The liquid is a few parts blended into one another, traced as a single outline. Every frame traces it with the
/// same number of points, which is what lets Core Animation interpolate between them.
public struct LiquidDrop: Equatable {
    public var from: CGRect
    public var to: CGRect
    public var radius: CGFloat
    public static let duration: Double = 0.6

    public init(from: CGRect, to: CGRect, radius: CGFloat) {
        self.from = from
        self.to = to
        self.radius = radius
    }

    /// A move that interrupts one still running, as when Tab is held down. It starts over from the icon the
    /// last move was headed for, so the liquid never trails further back than that.
    public func continuing(to next: CGRect, radius: CGFloat) -> LiquidDrop {
        LiquidDrop(from: to, to: next, radius: radius)
    }

    /// The plate when nothing is moving.
    public static func resting(_ rect: CGRect, radius: CGFloat) -> CGPath {
        let r = min(radius, min(rect.width, rect.height) / 2)
        return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
    }

    /// Points along each side of the outline.
    static let samples = 72

    /// The shape at `progress`, from 0 (around `from`) to 1 (around `to`).
    public func path(at progress: Double) -> CGPath {
        let liquid = Liquid(from: from, to: to, radius: radius, u: CGFloat(progress))
        let (back, front) = liquid.extent
        var upper: [CGPoint] = [], lower: [CGPoint] = []
        for i in 0...Self.samples {
            // Closer together toward the ends, where the outline curves the most.
            let t = (1 - cos(CGFloat(i) / CGFloat(Self.samples) * .pi)) / 2
            let along = back + (front - back) * t
            let across = liquid.halfWidth(at: along)
            upper.append(liquid.point(along, across))
            lower.append(liquid.point(along, -across))
        }
        let path = CGMutablePath()
        path.addLines(between: lower + upper.reversed())
        path.closeSubpath()
        return path
    }

    /// One frame of the liquid, in coordinates that run along the direction of travel and across it.
    private struct Liquid {
        /// A rounded box centered on the line of travel.
        struct Part {
            var along: CGFloat
            var half: CGSize
            var radius: CGFloat

            func distance(_ x: CGFloat, _ y: CGFloat) -> CGFloat {
                let qx = abs(x - along) - half.width + radius, qy = abs(y) - half.height + radius
                return hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - radius
            }
        }

        let origin: CGPoint
        let direction: CGVector
        var parts: [Part] = []
        /// How far apart two parts can be and still flow together.
        let blend: CGFloat

        init(from: CGRect, to: CGRect, radius: CGFloat, u: CGFloat) {
            origin = from.center
            let dx = to.midX - from.midX, dy = to.midY - from.midY
            let length = hypot(dx, dy)
            direction = length > 0.01 ? CGVector(dx: dx / length, dy: dy / length) : CGVector(dx: 1, dy: 0)
            let horizontal = abs(direction.dx) > abs(direction.dy)
            func half(_ size: CGSize) -> CGSize {
                horizontal ? CGSize(width: size.width / 2, height: size.height / 2)
                           : CGSize(width: size.height / 2, height: size.width / 2)
            }
            let thickness = min(to.width, to.height)
            blend = 0.42 * thickness * ease(u, 0, 0.18) * (1 - ease(u, 0.78, 1))

            let head = length * ease(u, 0.02, 0.48)
            let tail = length * ease(u, 0.38, 0.94)

            // What's left in the old plate: it sags as it empties, then gets dragged along.
            let old = (1 - 0.42 * ease(u, 0.08, 0.50)) * (1 - ease(u, 0.50, 0.93))
            add(along: tail, half: half(from.size), radius: radius, scale: old)
            // The new plate, filling up from the front of the stream.
            let new = ease(u, 0.26, 0.86)
            add(along: head + (length - head) * new, half: half(to.size), radius: radius, scale: new)
            // The stream between them, with a full, round front.
            let stream = 0.29 * thickness * ease(u, 0, 0.16) * (1 - ease(u, 0.72, 0.96))
            if stream > 0.5 {
                let span = max(0, head - tail) / 2
                parts.append(Part(along: (head + tail) / 2, half: CGSize(width: span + stream, height: stream),
                                  radius: stream))
            }
        }

        private mutating func add(along: CGFloat, half: CGSize, radius: CGFloat, scale: CGFloat) {
            guard scale > 0.02 else { return }
            let size = CGSize(width: half.width * scale, height: half.height * scale)
            // Rounder as it gets smaller, the way less water pulls itself into a drop.
            let round = min(size.width, size.height)
            parts.append(Part(along: along, half: size, radius: min(round, round + (radius - round) * scale * scale)))
        }

        func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
            CGPoint(x: origin.x + direction.dx * along - direction.dy * across,
                    y: origin.y + direction.dy * along + direction.dx * across)
        }

        /// Signed distance to the liquid's surface: negative inside.
        func distance(_ x: CGFloat, _ y: CGFloat) -> CGFloat {
            parts.dropFirst().reduce(parts[0].distance(x, y)) { sum, part in
                let d = part.distance(x, y)
                guard blend > 0.01 else { return min(sum, d) }
                let h = max(blend - abs(sum - d), 0) / blend
                return min(sum, d) - h * h * blend / 4
            }
        }

        /// Where the liquid starts and ends along the direction of travel.
        var extent: (CGFloat, CGFloat) {
            let low = parts.map { $0.along - $0.half.width }.min()! - blend
            let high = parts.map { $0.along + $0.half.width }.max()! + blend
            let inside = stride(from: low, through: high, by: 1).filter { distance($0, 0) < 0 }
            guard let first = inside.first, let last = inside.last else { return (low, high) }
            return (edge(inside: first, outside: first - 1), edge(inside: last, outside: last + 1))
        }

        private func edge(inside: CGFloat, outside: CGFloat) -> CGFloat {
            var (a, b) = (inside, outside)
            for _ in 0..<12 {
                let mid = (a + b) / 2
                if distance(mid, 0) < 0 { a = mid } else { b = mid }
            }
            return (a + b) / 2
        }

        func halfWidth(at along: CGFloat) -> CGFloat {
            guard distance(along, 0) < 0 else { return 0 }
            var (a, b): (CGFloat, CGFloat) = (0, parts.map(\.half.height).max()! + blend)
            for _ in 0..<16 {
                let mid = (a + b) / 2
                if distance(along, mid) < 0 { a = mid } else { b = mid }
            }
            return (a + b) / 2
        }
    }
}

/// 0 before `start`, 1 after `end`, smooth in between.
private func ease(_ u: CGFloat, _ start: CGFloat, _ end: CGFloat) -> CGFloat {
    let t = min(1, max(0, (u - start) / (end - start)))
    return t * t * (3 - 2 * t)
}

private extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
}
