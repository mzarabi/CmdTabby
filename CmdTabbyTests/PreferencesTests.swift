import Foundation
import Testing
@testable import CmdTabby

private func item(minimized: Bool = false, hidden: Bool = false, bundle: String? = "com.example.app") -> WindowItem {
    WindowItem(id: 1, pid: 1, appName: "A", title: "t", isMinimized: minimized, isAppHidden: hidden, bundleID: bundle)
}

struct WindowFilterTests {
    @Test func acceptsEverythingByDefault() {
        let filter = WindowFilter()
        #expect(filter.accepts(item()))
        #expect(filter.accepts(item(minimized: true, hidden: true)))
    }

    @Test func dropsMinimizedAndHiddenWhenTurnedOff() {
        let filter = WindowFilter(includeMinimized: false, includeHiddenApps: false)
        #expect(!filter.accepts(item(minimized: true)))
        #expect(!filter.accepts(item(hidden: true)))
        #expect(filter.accepts(item()))
    }

    @Test func dropsExcludedApps() {
        let filter = WindowFilter(excludedBundleIDs: ["com.example.app"])
        #expect(!filter.accepts(item()))
        #expect(filter.accepts(item(bundle: "com.other")))
        #expect(filter.accepts(item(bundle: nil)))
    }
}

@MainActor
struct PreferencesTests {
    private func makeDefaults() -> UserDefaults {
        let name = "CmdTabbyTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func hasSensibleDefaults() {
        let prefs = Preferences(defaults: makeDefaults())
        #expect(prefs.showDelay == 0.12)
        #expect(prefs.iconSize == .medium)
        #expect(prefs.panelOpacity == 1)
        #expect(prefs.includeMinimized && prefs.includeHiddenApps && prefs.hideFromScreenSharing)
        #expect(prefs.excludedApps.isEmpty)
        #expect(prefs.appVisibility == .menuBar)
    }

    @Test func persistsChanges() {
        let defaults = makeDefaults()
        let prefs = Preferences(defaults: defaults)
        prefs.iconSize = .large
        prefs.excludedApps = ["com.a", "com.b"]
        prefs.includeMinimized = false

        let reloaded = Preferences(defaults: defaults)
        #expect(reloaded.iconSize == .large)
        #expect(reloaded.excludedApps == ["com.a", "com.b"])
        #expect(!reloaded.includeMinimized)
    }

    @Test func clampsRanges() {
        let prefs = Preferences(defaults: makeDefaults())
        prefs.showDelay = 9
        prefs.panelOpacity = 0
        #expect(prefs.showDelay == Preferences.showDelayRange.upperBound)
        #expect(prefs.panelOpacity == Preferences.opacityRange.lowerBound)
    }

    @Test func buildsWindowFilterFromPreferences() {
        let prefs = Preferences(defaults: makeDefaults())
        prefs.includeHiddenApps = false
        prefs.excludedApps = ["com.x"]
        #expect(prefs.windowFilter == WindowFilter(includeMinimized: true, includeHiddenApps: false, excludedBundleIDs: ["com.x"]))
    }

    @Test func appVisibilityCallsBack() {
        let prefs = Preferences(defaults: makeDefaults())
        var calls = 0
        prefs.onAppVisibilityChange = { calls += 1 }
        prefs.appVisibility = .dock
        #expect(calls == 1)
        #expect(prefs.appVisibility.showsDock && !prefs.appVisibility.showsMenuBar)
    }
}
