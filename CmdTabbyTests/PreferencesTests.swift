import Foundation
import Testing
@testable import CmdTabby

private func item(minimized: Bool = false, hidden: Bool = false, bundle: String? = "com.example.app") -> WindowItem {
    WindowItem(id: 1, pid: 1, appName: "A", title: "t", isMinimized: minimized, isAppHidden: hidden, bundleID: bundle)
}

struct WindowFilterTests {
    @Test(arguments: [
        (SpaceScope.all, [WindowSpace.focused, .visible, .other]),
        (.visible, [.focused, .visible]),
        (.current, [.focused]),
    ])
    func spaceScopeLimitsWindows(scope: SpaceScope, expected: [WindowSpace]) {
        let filter = WindowFilter(spaceScope: scope)
        let accepted = WindowSpace.allCases.filter {
            filter.acceptsSpace(WindowItem(id: 1, pid: 1, appName: "A", title: "", isMinimized: false, space: $0))
        }
        #expect(accepted == expected)
    }

    @Test func classifiesWhereAWindowIs() {
        #expect(WindowSpace.of([1], visible: [1, 2], active: 1) == .focused)
        #expect(WindowSpace.of([2], visible: [1, 2], active: 1) == .visible)
        #expect(WindowSpace.of([3], visible: [1, 2], active: 1) == .other)
        #expect(WindowSpace.of([1, 3], visible: [1, 2], active: 1) == .focused)
        #expect(WindowSpace.of([], visible: [1], active: 1) == .focused)
        #expect(WindowSpace.of([2], visible: [1, 2], active: nil) == .focused)
    }

    @Test func updatingKeepsTheSpace() {
        let item = WindowItem(id: 1, pid: 1, appName: "A", title: "", isMinimized: false, space: .other)
        #expect(item.updating(isMinimized: true).space == .other)
    }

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

    @Test func listsWindowlessAppsOnlyWhenTurnedOn() {
        var filter = WindowFilter(rules: ["com.a": .always, "com.c": .never, "com.d": .withWindows])
        let running = ["com.a", "com.b", "com.c", "com.d", "com.b"]
        #expect(filter.entriesWithoutWindows(running: running) == ["com.a"])
        filter.includeWindowless = true
        #expect(filter.entriesWithoutWindows(running: running) == ["com.a", "com.b"])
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
        #expect(prefs.spaceScope == .all)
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
        prefs.spaceScope = .current
        prefs.appRules = ["com.x": .never]
        #expect(prefs.windowFilter == WindowFilter(includeMinimized: true, includeHiddenApps: false, spaceScope: .current,
                                                    rules: ["com.x": .never]))
    }

    @Test(arguments: [(false, SpaceScope.visible), (true, .all)])
    func migratesTheOldSpacesSwitch(included: Bool, expected: SpaceScope) {
        let name = "CmdTabbyTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(included, forKey: "includeOtherSpaces")
        #expect(Preferences(defaults: defaults).spaceScope == expected)
        #expect(defaults.object(forKey: "includeOtherSpaces") == nil)
        #expect(Preferences(defaults: defaults).spaceScope == expected)
    }

    @Test func spaceScopePersists() {
        let name = "CmdTabbyTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        Preferences(defaults: defaults).spaceScope = .current
        #expect(Preferences(defaults: defaults).spaceScope == .current)
    }

    @Test func selectOnHoverIsOnByDefaultAndPersists() throws {
        let name = "CmdTabbyTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        #expect(Preferences(defaults: defaults).selectOnHover)
        Preferences(defaults: defaults).selectOnHover = false
        #expect(!Preferences(defaults: defaults).selectOnHover)
    }

    @Test func dragSnapIsOffByDefaultAndPersists() {
        let name = "CmdTabbyTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        #expect(!Preferences(defaults: defaults).dragSnapEnabled)
        Preferences(defaults: defaults).dragSnapEnabled = true
        #expect(Preferences(defaults: defaults).dragSnapEnabled)
    }

    @Test func instantSpaceSwitchIsOffByDefaultAndPersists() {
        let name = "CmdTabbyTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        #expect(!Preferences(defaults: defaults).instantSpaceSwitch)
        Preferences(defaults: defaults).instantSpaceSwitch = true
        #expect(Preferences(defaults: defaults).instantSpaceSwitch)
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
