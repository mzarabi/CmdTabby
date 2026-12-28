import CoreGraphics
import Testing
@testable import CmdTabby

struct SnapZoneTests {
    /// A primary screen's visible area, below a menu bar.
    let screen = CGRect(x: 0, y: 25, width: 1000, height: 775)

    @Test(arguments: [
        (CGPoint(x: 0, y: 400), WindowAction.leftHalf),
        (CGPoint(x: 1000, y: 400), .rightHalf),
        (CGPoint(x: 500, y: 25), .maximize),
        (CGPoint(x: 500, y: 800), .bottomHalf),
        (CGPoint(x: 50, y: 800), .bottomHalf),
        (CGPoint(x: 0, y: 25), .topLeft),
        (CGPoint(x: 20, y: 25), .topLeft),
        (CGPoint(x: 0, y: 60), .topLeft),
        (CGPoint(x: 1000, y: 25), .topRight),
        (CGPoint(x: 0, y: 800), .bottomLeft),
        (CGPoint(x: 1000, y: 800), .bottomRight),
        (CGPoint(x: 990, y: 800), .bottomRight),
    ])
    func zones(point: CGPoint, expected: WindowAction) {
        #expect(SnapZone.zone(at: point, screens: [screen])?.action == expected)
    }

    @Test(arguments: [
        CGPoint(x: 500, y: 400), CGPoint(x: 50, y: 400), CGPoint(x: 500, y: 40),
        CGPoint(x: -500, y: 400),
    ])
    func noZone(point: CGPoint) {
        #expect(SnapZone.zone(at: point, screens: [screen]) == nil)
    }

    @Test(arguments: [
        (CGPoint(x: 0, y: 150), CGRect(x: 0, y: 25, width: 666, height: 775)),
        (CGPoint(x: 1000, y: 150), CGRect(x: 333, y: 25, width: 667, height: 775)),
        (CGPoint(x: 0, y: 650), CGRect(x: 0, y: 25, width: 333, height: 775)),
        (CGPoint(x: 1000, y: 650), CGRect(x: 666, y: 25, width: 334, height: 775)),
    ])
    func sidesAreSplitByHeight(point: CGPoint, expected: CGRect) {
        let zone = SnapZone.zone(at: point, screens: [screen])
        #expect(zone?.action == nil)
        #expect(zone?.frame == expected)
    }

    @Test func secondDisplayEdgeBetweenScreens() {
        let right = CGRect(x: 1000, y: 0, width: 800, height: 600)
        #expect(SnapZone.zone(at: CGPoint(x: 1000, y: 300), screens: [screen, right])?.action == .rightHalf)
        #expect(SnapZone.zone(at: CGPoint(x: 1800, y: 300), screens: [screen, right])?.action == .rightHalf)
        #expect(SnapZone.zone(at: CGPoint(x: 1400, y: 0), screens: [screen, right]) == SnapZone.Zone(action: .maximize, frame: right))
    }

    @Test func framePicksTheScreenUnderThePointer() {
        let right = CGRect(x: 1000, y: 0, width: 800, height: 600)
        let zone = SnapZone.zone(at: CGPoint(x: 1800, y: 300), screens: [screen, right])
        #expect(zone?.frame == CGRect(x: 1400, y: 0, width: 400, height: 600))
    }
}
