import CoreGraphics
import Foundation

/// How the glass selection moves from one icon to the next, as water: the plate around the old icon drains, a stream
/// runs across from the middle of its side, and the plate around the new icon fills up from that side and sloshes until it settles. The plates
/// themselves stay put; only the water moves. Pure geometry.
///
/// The liquid is a few parts blended into one another, traced as a single outline. Every frame traces it with the
/// same number of points, which is what lets Core Animation interpolate between them.
public struct LiquidDrop: Equatable {
    public var from: CGRect
    public var to: CGRect
    public var radius: CGFloat
    public static let duration: Double = 0.8
    /// The share of `duration` the water takes to get across. The rest is left for it to settle.
    static let travel: CGFloat = 0.75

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
            /// How far the middle is pinched in, from 0 (not at all) to 1 (all the way through).
            var waist: CGFloat = 0
            func distance(_ x: CGFloat, _ y: CGFloat) -> CGFloat {
                var height = half.height
                let straight = half.width - radius
                if waist > 0, straight > 0.01 {
                    let pinch = cos(min(1, abs(x - along) / straight) * .pi / 2)
                    height *= 1 - waist * pinch * pinch
                }
                let r = min(radius, height)
                let qx = abs(x - along) - half.width + r, qy = abs(y) - height + r
                return hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - r
            }
        }

        /// A small bump in the surface.
        struct Ripple {
            var along: CGFloat = 0
            var width: CGFloat = 1
            var height: CGFloat = 0

            func offset(at x: CGFloat) -> CGFloat {
                guard height > 0 else { return 0 }
                let d = (x - along) / width
                return height * exp(-d * d)
            }
        }

        let origin: CGPoint
        let direction: CGVector
        var parts: [Part] = []
        var ripple = Ripple()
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
            // Progress of the pour, which is over before the animation is.
            let v = min(1, u / LiquidDrop.travel)
            let source = half(from.size), full = half(to.size)
            blend = 0.2 * thickness * ease(v, 0, 0.15) * (1 - ease(v, 0.78, 1))

            // The old plate's water funnels out through the middle of its exit side, getting thinner faster than
            // it gets shorter, and rounder as it goes.
            let drained = ease(v, 0.10, 0.70)
            let left = 1 - drained
            let remaining = CGSize(width: source.width * left, height: source.height * pow(left, 1.6))
            if remaining.height > 0.5 {
                let round = min(remaining.width, remaining.height)
                parts.append(Part(along: source.width - remaining.width, half: remaining,
                                  radius: min(round, round + (radius - round) * left * left)))
            }

            // The new one fills the opposite way: a drop at the middle of its entry side that grows longer first
            // and taller after, so it never meets the icon as a wall. Once it's nearly full it sloshes against
            // the far wall: longer and flatter, shorter and taller, less each time.
            let filled = ease(v, 0.22, 0.74)
            let settle = max(0, (u - 0.56) / 0.44)
            let slosh = 0.14 * sin(settle * 3 * .pi) * exp(-2.3 * settle) * (1 - ease(settle, 0.7, 1))
            let tall = pow(filled, 1.5)
            let size = CGSize(width: full.width * (1 + slosh) * pow(filled, 0.7),
                              height: full.height * (1 - slosh / 2) * tall)
            if size.height > 0.5 {
                let round = min(size.width, size.height)
                parts.append(Part(along: length - full.width + size.width, half: size,
                                  radius: min(round, round + (radius - round) * tall * tall)))
            }

            // The stream between them, as thin going out as it is at the end. It leaves from the middle of the
            // old plate's side, reaches across first, and lets go of the old plate once that's empty.
            let stream = 0.16 * thickness * ease(v, 0, 0.12) * (1 - ease(v, 0.62, 0.86))
            if stream > 0.5, length > 0.01 {
                let mouth = length - full.width * 0.75
                let exit = source.width - stream
                let head = exit + (mouth - exit) * ease(v, 0, 0.30)
                let tail = min(head, max(min(exit, source.width * drained), mouth * ease(v, 0.57, 0.85)))
                let span = (head - tail) / 2
                parts.append(Part(along: (head + tail) / 2, half: CGSize(width: span + stream, height: stream),
                                  radius: stream, waist: 0.2 * ease(v, 0.25, 0.55)))
            }

            // The last of the old water arriving sends a bump through the new glass.
            let wave = (u - 0.60) / 0.30
            if length > 0.01, wave > 0, wave < 1 {
                ripple = Ripple(along: length + (wave - 0.5) * 2.2 * full.width, width: 0.2 * thickness,
                                height: 0.045 * thickness * sin(wave * .pi))
            }
        }

        func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
            CGPoint(x: origin.x + direction.dx * along - direction.dy * across,
                    y: origin.y + direction.dy * along + direction.dx * across)
        }

        /// Signed distance to the liquid's surface: negative inside.
        func distance(_ x: CGFloat, _ y: CGFloat) -> CGFloat {
            guard !parts.isEmpty else { return .greatestFiniteMagnitude }
            let body = parts.dropFirst().reduce(parts[0].distance(x, y)) { sum, part in
                let d = part.distance(x, y)
                guard blend > 0.01 else { return min(sum, d) }
                let h = max(blend - abs(sum - d), 0) / blend
                return min(sum, d) - h * h * blend / 4
            }
            return body - ripple.offset(at: x)
        }

        /// Where the liquid starts and ends along the direction of travel.
        var extent: (CGFloat, CGFloat) {
            guard !parts.isEmpty else { return (0, 0) }
            let low = parts.map { $0.along - $0.half.width }.min()! - blend - ripple.height
            let high = parts.map { $0.along + $0.half.width }.max()! + blend + ripple.height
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
            var (a, b): (CGFloat, CGFloat) = (0, parts.map(\.half.height).max()! + blend + ripple.height)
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
