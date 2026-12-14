import Foundation
import Testing
@testable import CmdTabby

struct PanelMetricsTests {
    @Test func defaultStripLeavesRoomAroundTheLabels() {
        let m = PanelMetrics(isList: false, icon: 96)
        #expect(m.cellWidth == 140)
        #expect(m.cellHeight == 170)
        // The same inset above the icon and below the last label.
        let content: CGFloat = 96 + 10 + 17 + 4 + 15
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

    @Test func itemsPerRowFitsTheScreen() {
        let m = PanelMetrics(isList: false, icon: 96)
        // (1440 - 120 - 44) / 140 = 9.1 -> 9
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
        #expect(p.panelTheme == .glass && p.colorScheme == .system && p.selectionColor == .system)
        #expect(p.cornerRadius == 40 && p.itemSpacing == 0 && p.maxPerRow == 0)
        #expect(p.layoutStyle == .strip && p.panelPosition == .center)
        #expect(p.textSize == .medium && p.fontDesign == .system && p.showAppNames)
    }

    @Test func persistsAppearanceChanges() {
        let defaults = makeDefaults()
        let p = Preferences(defaults: defaults)
        p.panelTheme = .solid
        p.colorScheme = .dark
        p.selectionColor = .purple
        p.cornerRadius = 12
        p.layoutStyle = .list
        p.itemSpacing = 8
        p.maxPerRow = 6
        p.panelPosition = .bottom
        p.textSize = .large
        p.fontDesign = .rounded
        p.showAppNames = false

        let r = Preferences(defaults: defaults)
        #expect(r.panelTheme == .solid && r.colorScheme == .dark && r.selectionColor == .purple)
        #expect(r.cornerRadius == 12 && r.itemSpacing == 8 && r.maxPerRow == 6)
        #expect(r.layoutStyle == .list && r.panelPosition == .bottom)
        #expect(r.textSize == .large && r.fontDesign == .rounded && !r.showAppNames)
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
