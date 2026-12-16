import CoreGraphics
import Foundation
import Testing
@testable import CmdTabby

struct PanelMetricsTests {
    @Test func defaultStripLeavesRoomAroundTheLabels() {
        let m = PanelMetrics(isList: false, icon: 96)
        #expect(m.cellWidth == 132)
        #expect(m.cellHeight == 174)
        // The same inset above the icon and below the last label.
        let content: CGFloat = 96 + 14 + 17 + 4 + 15
        #expect(m.cellHeight - content == 2 * PanelMetrics.stripInset)
    }

    @Test func stripShrinksWhenLabelsAreOff() {
        let both = PanelMetrics(isList: false, icon: 96)
        let namesOnly = PanelMetrics(isList: false, icon: 96, showTitles: false)
        let titlesOnly = PanelMetrics(isList: false, icon: 96, showNames: false)
        let none = PanelMetrics(isList: false, icon: 96, showNames: false, showTitles: false)
        #expect(none.cellHeight < titlesOnly.cellHeight)
        #expect(titlesOnly.cellHeight < both.cellHeight)
        #expect(namesOnly.cellHeight < both.cellHeight)
        #expect(none.cellHeight == 124) // icon + 14 above and below
    }

    @Test func largerTextMakesTallerCells() {
        let medium = PanelMetrics(isList: false, icon: 96, textScale: 1)
        let large = PanelMetrics(isList: false, icon: 96, textScale: 1.2)
        #expect(large.cellHeight > medium.cellHeight)
    }

    @Test func listUsesHalfSizeIconsAndOneItemPerRow() {
        let m = PanelMetrics(isList: true, icon: 96)
        #expect(m.listIcon == 48)
        #expect(m.cellWidth == m.listRowWidth)
        #expect(m.cellHeight >= m.listIcon + 16)
        #expect(m.itemsPerRow(availableWidth: 3000, maxPerRow: 5) == 1)
    }

    @Test func selectionSlidesOnlyBetweenNeighborsOnARow() {
        let m = PanelMetrics(isList: false, icon: 96)
        #expect(m.slides(from: 1, to: 2, perRow: 5))
        #expect(m.slides(from: 2, to: 1, perRow: 5))
        #expect(!m.slides(from: 4, to: 0, perRow: 5), "wrapping forward")
        #expect(!m.slides(from: 0, to: 4, perRow: 5), "wrapping backward")
        #expect(!m.slides(from: 4, to: 5, perRow: 5), "changing rows")
    }

    @Test func selectionSlidesOnlyBetweenNeighborsInTheList() {
        let m = PanelMetrics(isList: true, icon: 96)
        #expect(m.slides(from: 1, to: 2, perRow: 1))
        #expect(!m.slides(from: 4, to: 0, perRow: 1))
        #expect(!m.slides(from: 0, to: 4, perRow: 1))
    }

    @Test func itemsPerRowFitsTheScreen() {
        let m = PanelMetrics(isList: false, icon: 96)
        // (1440 - 120 - 44) / 132 = 9.7 -> 9
        #expect(m.itemsPerRow(availableWidth: 1440, maxPerRow: 0) == 9)
        #expect(m.itemsPerRow(availableWidth: 1440, maxPerRow: 5) == 5)
        #expect(m.itemsPerRow(availableWidth: 1440, maxPerRow: 12) == 9)
    }

    @Test func itemsPerRowIsAtLeastOneAndCountsSpacing() {
        let tiny = PanelMetrics(isList: false, icon: 96)
        #expect(tiny.itemsPerRow(availableWidth: 100, maxPerRow: 0) == 1)
        let loose = PanelMetrics(isList: false, icon: 96, spacing: 24)
        #expect(loose.itemsPerRow(availableWidth: 1440, maxPerRow: 0) < tiny.itemsPerRow(availableWidth: 1440, maxPerRow: 0))
    }
}

struct LiquidDropTests {
    private let origin = CGRect(x: 600, y: 600, width: 104, height: 104)

    /// One step right, left, up and down.
    private var moves: [LiquidDrop] {
        [(132.0, 0.0), (-132, 0), (0, 132), (0, -132)].map {
            LiquidDrop(from: origin, to: origin.offsetBy(dx: $0.0, dy: $0.1), radius: 26)
        }
    }

    private func matches(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) < 0.5 && abs(a.maxX - b.maxX) < 0.5 && abs(a.minY - b.minY) < 0.5 && abs(a.maxY - b.maxY) < 0.5
    }

    private func elements(of path: CGPath) -> [Int32] {
        var types: [Int32] = []
        path.applyWithBlock { types.append($0.pointee.type.rawValue) }
        return types
    }

    @Test func startsAroundTheOldIconAndEndsAroundTheNewOne() {
        for move in moves {
            #expect(matches(move.path(at: 0).boundingBoxOfPath, move.from))
            #expect(matches(move.path(at: 1).boundingBoxOfPath, move.to))
        }
    }

    /// Core Animation can only interpolate between paths built from the same elements.
    @Test func everyFrameHasTheSameElements() {
        let expected = elements(of: moves[0].path(at: 0))
        for move in moves {
            for step in 0...100 {
                #expect(elements(of: move.path(at: Double(step) / 100)) == expected)
            }
        }
    }

    @Test func reachesTowardTheNewIconFirst() {
        for move in moves {
            let early = move.path(at: 0.17)
            let dx = (move.to.midX - origin.midX) / 132, dy = (move.to.midY - origin.midY) / 132
            #expect(early.contains(CGPoint(x: origin.midX + dx * 68, y: origin.midY + dy * 68)))
            #expect(!early.contains(CGPoint(x: origin.midX + dx * 68 - dy * 28, y: origin.midY + dy * 68 + dx * 28)))
        }
    }

    @Test func fillsFromTheSideTheWaterComesIn() {
        for move in moves {
            let pour = move.path(at: 0.39)
            let dx = (move.to.midX - origin.midX) / 132, dy = (move.to.midY - origin.midY) / 132
            #expect(pour.contains(CGPoint(x: move.to.midX - dx * 42, y: move.to.midY - dy * 42)), "near side has water")
            #expect(!pour.contains(CGPoint(x: move.to.midX + dx * 42, y: move.to.midY + dy * 42)), "far side is still empty")
        }
    }

    @Test func meetsTheNewIconAsADropNotAWall() {
        for move in moves {
            let pour = move.path(at: 0.39)
            let dx = (move.to.midX - origin.midX) / 132, dy = (move.to.midY - origin.midY) / 132
            for across in [-42.0, 42.0] {
                let corner = CGPoint(x: move.to.midX - dx * 42 - dy * across, y: move.to.midY - dy * 42 + dx * across)
                #expect(!pour.contains(corner), "near corners fill last")
            }
        }
    }

    @Test func funnelsOutThroughTheMiddleOfTheExitSide() {
        for move in moves {
            let drain = move.path(at: 0.345)
            let dx = (move.to.midX - origin.midX) / 132, dy = (move.to.midY - origin.midY) / 132
            func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
                CGPoint(x: origin.midX + dx * along - dy * across, y: origin.midY + dy * along + dx * across)
            }
            #expect(drain.contains(point(46, 0)), "water at the exit")
            #expect(!drain.contains(point(-42, 42)) && !drain.contains(point(-42, -42)), "back corners are empty")
        }
    }

    @Test func letsGoOfTheOldIcon() {
        for move in moves {
            #expect(!move.path(at: 0.85).contains(CGPoint(x: origin.midX, y: origin.midY)))
        }
    }

    @Test func overshootsTheNewIconALittleBeforeSettling() {
        for move in moves {
            let horizontal = move.to.midX != move.from.midX
            let forward = (horizontal ? move.to.midX - origin.midX : move.to.midY - origin.midY) > 0
            let past = (50...99).map { step -> CGFloat in
                let box = move.path(at: Double(step) / 100).boundingBoxOfPath
                if horizontal { return forward ? box.maxX - move.to.maxX : move.to.minX - box.minX }
                return forward ? box.maxY - move.to.maxY : move.to.minY - box.minY
            }.max() ?? 0
            #expect(past > 3, "it has some momentum")
            #expect(past < 18, "but stays clear of the panel's edge")
        }
    }

    @Test func holdingTabStartsFromTheIconItWasHeadedFor() {
        var move = moves[0]
        for _ in 0..<12 {
            let target = move.to
            move = move.continuing(to: target.offsetBy(dx: 132, dy: 0), radius: 26)
            #expect(move.from == target)
        }
    }
}

@MainActor
struct AppearancePreferencesTests {
    private func makeDefaults() -> UserDefaults {
        let name = "CmdTabbyTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func defaultsKeepTheCurrentLook() {
        let p = Preferences(defaults: makeDefaults())
        #expect(p.panelTheme == .glass && p.colorScheme == .system && p.selectionStyle == .glass)
        #expect(p.cornerRadius == 40 && p.itemSpacing == 0 && p.maxPerRow == 0)
        #expect(p.layoutStyle == .strip && p.panelPosition == .center)
        #expect(p.textSize == .medium && p.fontDesign == .system && p.showAppNames)
    }

    @Test func persistsAppearanceChanges() {
        let defaults = makeDefaults()
        let p = Preferences(defaults: defaults)
        p.panelTheme = .solid
        p.colorScheme = .dark
        p.selectionStyle = .lift
        p.cornerRadius = 12
        p.layoutStyle = .list
        p.itemSpacing = 8
        p.maxPerRow = 6
        p.panelPosition = .bottom
        p.textSize = .large
        p.fontDesign = .rounded
        p.showAppNames = false

        let r = Preferences(defaults: defaults)
        #expect(r.panelTheme == .solid && r.colorScheme == .dark && r.selectionStyle == .lift)
        #expect(r.cornerRadius == 12 && r.itemSpacing == 8 && r.maxPerRow == 6)
        #expect(r.layoutStyle == .list && r.panelPosition == .bottom)
        #expect(r.textSize == .large && r.fontDesign == .rounded && !r.showAppNames)
    }

    @Test func liquidSelectionIsOnByDefaultPersistsAndResets() {
        let defaults = makeDefaults()
        let p = Preferences(defaults: defaults)
        #expect(p.liquidSelection)
        p.liquidSelection = false
        #expect(!Preferences(defaults: defaults).liquidSelection)
        p.resetAppearance()
        #expect(p.liquidSelection)
    }

    @Test func liquidSpeedDefaultsToNormalPersistsAndResets() {
        let defaults = makeDefaults()
        let p = Preferences(defaults: defaults)
        #expect(p.liquidSpeed == .normal)
        p.liquidSpeed = .fast
        #expect(Preferences(defaults: defaults).liquidSpeed == .fast)
        p.resetAppearance()
        #expect(p.liquidSpeed == .normal)
    }

    @Test func oldSelectionColorFallsBackToGlass() {
        let defaults = makeDefaults()
        defaults.set("purple", forKey: "selectionColor")
        #expect(Preferences(defaults: defaults).selectionStyle == .glass)
    }

    @Test func clampsSliders() {
        let p = Preferences(defaults: makeDefaults())
        p.cornerRadius = 500
        p.itemSpacing = -5
        #expect(p.cornerRadius == Preferences.cornerRadiusRange.upperBound)
        #expect(p.itemSpacing == Preferences.itemSpacingRange.lowerBound)
    }

    @Test func badStoredValuesFallBack() {
        let defaults = makeDefaults()
        defaults.set("neon", forKey: "panelTheme")
        defaults.set(99, forKey: "maxPerRow")
        defaults.set(9000.0, forKey: "cornerRadius")
        let p = Preferences(defaults: defaults)
        #expect(p.panelTheme == .glass)
        #expect(p.maxPerRow == 0)
        #expect(p.cornerRadius == Preferences.cornerRadiusRange.upperBound)
    }

    @Test func resetRestoresDefaultsButKeepsScreenAndPrivacy() {
        let p = Preferences(defaults: makeDefaults())
        p.panelTheme = .frosted
        p.layoutStyle = .list
        p.iconSize = .large
        p.panelOpacity = 0.6
        p.showWindowTitles = false
        p.panelScreen = .primary
        p.hideFromScreenSharing = false

        p.resetAppearance()

        #expect(p.panelTheme == .glass && p.layoutStyle == .strip && p.iconSize == .medium)
        #expect(p.panelOpacity == 1 && p.showWindowTitles)
        #expect(p.panelScreen == .primary)
        #expect(!p.hideFromScreenSharing)
    }
}

struct DominantColorTests {
    private func pixels(_ runs: [(count: Int, rgba: [UInt8])]) -> [UInt8] {
        runs.flatMap { run in Array([[UInt8]](repeating: run.rgba, count: run.count).joined()) }
    }

    @Test func grayHasNoColor() {
        #expect(DominantColor.of(premultipliedRGBA: pixels([(100, [128, 128, 128, 255]), (50, [250, 250, 250, 255])])) == nil)
    }

    @Test func transparentHasNoColor() {
        #expect(DominantColor.of(premultipliedRGBA: pixels([(100, [0, 0, 0, 0])])) == nil)
    }

    @Test func picksTheLargestVividHue() throws {
        let color = try #require(DominantColor.of(premultipliedRGBA: pixels([
            (60, [30, 215, 96, 255]), (15, [220, 30, 30, 255]), (100, [20, 20, 20, 255]),
        ])))
        #expect(color.green > 0.8 && color.red < 0.2 && color.blue < 0.5)
    }
}
