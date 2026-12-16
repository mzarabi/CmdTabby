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

    @Test func dropsNeverApps() {
        let filter = WindowFilter(rules: ["com.example.app": .never])
        #expect(!filter.accepts(item()))
        #expect(filter.accepts(item(bundle: "com.other")))
        #expect(filter.accepts(item(bundle: nil)))
    }

    @Test func keepsAlwaysAndWithWindowsApps() {
        let filter = WindowFilter(rules: ["com.a": .always, "com.b": .withWindows, "com.c": .never])
        #expect(filter.accepts(item(bundle: "com.a")))
        #expect(filter.accepts(item(bundle: "com.b")))
        #expect(filter.alwaysShown == ["com.a"])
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
        #expect(prefs.appRules.isEmpty && prefs.pinnedApps.isEmpty)
        #expect(prefs.appVisibility == .menuBar)
    }

    @Test func persistsChanges() {
        let defaults = makeDefaults()
        let prefs = Preferences(defaults: defaults)
        prefs.iconSize = .large
        prefs.appRules = ["com.a": .never, "com.b": .always]
        prefs.pinnedApps = ["com.b", "com.a"]
        prefs.includeMinimized = false

        let reloaded = Preferences(defaults: defaults)
        #expect(reloaded.iconSize == .large)
        #expect(reloaded.appRules == ["com.a": .never, "com.b": .always])
        #expect(reloaded.pinnedApps == ["com.b", "com.a"])
        #expect(!reloaded.includeMinimized)
    }

    @Test func sortOrderDefaultsToRecentAndPersists() {
        let d = makeDefaults()
        let prefs = Preferences(defaults: d)
        #expect(prefs.sortOrder == .recent)
        prefs.sortOrder = .dockOrder
        #expect(Preferences(defaults: d).sortOrder == .dockOrder)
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
        prefs.appRules = ["com.x": .never]
        #expect(prefs.windowFilter == WindowFilter(includeMinimized: true, includeHiddenApps: false, rules: ["com.x": .never]))
    }

    @Test func migratesOldExcludedApps() {
        let defaults = makeDefaults()
        defaults.set(["com.old", "com.older"], forKey: "excludedApps")
        let prefs = Preferences(defaults: defaults)
        #expect(prefs.appRules == ["com.old": .never, "com.older": .never])
        #expect(defaults.stringArray(forKey: "excludedApps") == nil)
        #expect(Preferences(defaults: defaults).appRules == prefs.appRules)
    }

    @Test func ignoresCorruptRules() {
        let defaults = makeDefaults()
        defaults.set(["com.a": "bogus", "com.b": "always"], forKey: "appRules")
        #expect(Preferences(defaults: defaults).appRules == ["com.b": .always])
    }

    @Test func hiddenVisibilityShowsNeitherAndPersists() {
        let defaults = makeDefaults()
        Preferences(defaults: defaults).appVisibility = .hidden
        let visibility = Preferences(defaults: defaults).appVisibility
        #expect(visibility == .hidden)
        #expect(!visibility.showsDock && !visibility.showsMenuBar)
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
