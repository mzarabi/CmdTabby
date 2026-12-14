import Foundation
import Observation

/// A setting with a fixed set of choices, stored by raw value.
protocol PreferenceOption: RawRepresentable, CaseIterable, Identifiable where RawValue == String {
    var title: String { get }
}

extension PreferenceOption {
    var id: String { rawValue }
}

enum IconSize: String, PreferenceOption {
    case small, medium, large

    var title: String { rawValue.capitalized }

    var points: CGFloat {
        switch self {
        case .small: 72
        case .medium: 96
        case .large: 120
        }
    }
}

enum PanelScreen: String, PreferenceOption {
    case mouse, primary

    var title: String { self == .mouse ? "Screen with the pointer" : "Primary screen" }
}

enum AppVisibility: String, PreferenceOption {
    case menuBar, menuBarAndDock, dock

    var title: String {
        switch self {
        case .menuBar: "Menu bar only"
        case .menuBarAndDock: "Menu bar and Dock"
        case .dock: "Dock only"
        }
    }

    var showsMenuBar: Bool { self != .dock }
    var showsDock: Bool { self != .menuBar }
}

@MainActor @Observable
final class Preferences {
    static let shared = Preferences()
    static let showDelayRange = 0.0...0.5
    static let opacityRange = 0.5...1.0

    @ObservationIgnored private let defaults: UserDefaults
    /// Called after `appVisibility` changes so the app can add or remove its menu bar item and Dock icon.
    @ObservationIgnored var onAppVisibilityChange: () -> Void = {}
    /// Called after either shortcut changes or recording starts/stops, so the event tap can pick up the new bindings.
    @ObservationIgnored var onShortcutsChange: () -> Void = {}

    var switchShortcut: Shortcut {
        didSet {
            defaults.set(switchShortcut.encoded, forKey: Keys.switchShortcut)
            onShortcutsChange()
        }
    }
    var appWindowsShortcut: Shortcut {
        didSet {
            defaults.set(appWindowsShortcut.encoded, forKey: Keys.appWindowsShortcut)
            onShortcutsChange()
        }
    }
    /// True while a shortcut field is waiting for a key press. The switcher is turned off meanwhile,
    /// so pressing the current shortcut doesn't open it.
    var isRecordingShortcut = false { didSet { onShortcutsChange() } }

    var showDelay: Double {
        didSet {
            let clamped = Self.showDelayRange.clamp(showDelay)
            if clamped != showDelay { showDelay = clamped; return }
            defaults.set(showDelay, forKey: Keys.showDelay)
        }
    }
    var includeMinimized: Bool { didSet { defaults.set(includeMinimized, forKey: Keys.includeMinimized) } }
    var includeHiddenApps: Bool { didSet { defaults.set(includeHiddenApps, forKey: Keys.includeHiddenApps) } }
    /// Per-app "show in switcher" rules, by bundle ID. Apps without a rule behave as `.withWindows`.
    var appRules: [String: AppSwitchRule] {
        didSet { defaults.set(appRules.mapValues(\.rawValue), forKey: Keys.appRules) }
    }
    /// Pinned apps (bundle IDs), in the order their windows come first in the switcher.
    var pinnedApps: [String] { didSet { defaults.set(pinnedApps, forKey: Keys.pinnedApps) } }
    var iconSize: IconSize { didSet { defaults.set(iconSize.rawValue, forKey: Keys.iconSize) } }
    var showWindowTitles: Bool { didSet { defaults.set(showWindowTitles, forKey: Keys.showWindowTitles) } }
    var panelOpacity: Double {
        didSet {
            let clamped = Self.opacityRange.clamp(panelOpacity)
            if clamped != panelOpacity { panelOpacity = clamped; return }
            defaults.set(panelOpacity, forKey: Keys.panelOpacity)
        }
    }
    var panelScreen: PanelScreen { didSet { defaults.set(panelScreen.rawValue, forKey: Keys.panelScreen) } }
    var hideFromScreenSharing: Bool { didSet { defaults.set(hideFromScreenSharing, forKey: Keys.hideFromScreenSharing) } }
    var appVisibility: AppVisibility {
        didSet {
            defaults.set(appVisibility.rawValue, forKey: Keys.appVisibility)
            onAppVisibilityChange()
        }
    }

    var windowFilter: WindowFilter {
        WindowFilter(includeMinimized: includeMinimized, includeHiddenApps: includeHiddenApps,
                     rules: appRules)
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        showDelay = Self.showDelayRange.clamp(defaults.object(forKey: Keys.showDelay) as? Double ?? 0.12)
        includeMinimized = defaults.object(forKey: Keys.includeMinimized) as? Bool ?? true
        includeHiddenApps = defaults.object(forKey: Keys.includeHiddenApps) as? Bool ?? true
        appRules = Self.loadRules(defaults)
        pinnedApps = defaults.stringArray(forKey: Keys.pinnedApps) ?? []
        iconSize = Self.option(defaults, Keys.iconSize, default: .medium)
        showWindowTitles = defaults.object(forKey: Keys.showWindowTitles) as? Bool ?? true
        panelOpacity = Self.opacityRange.clamp(defaults.object(forKey: Keys.panelOpacity) as? Double ?? 1)
        panelScreen = Self.option(defaults, Keys.panelScreen, default: .mouse)
        hideFromScreenSharing = defaults.object(forKey: Keys.hideFromScreenSharing) as? Bool ?? true
        appVisibility = Self.option(defaults, Keys.appVisibility, default: .menuBar)
        switchShortcut = defaults.string(forKey: Keys.switchShortcut).flatMap(Shortcut.init(encoded:)) ?? .defaultSwitch
        appWindowsShortcut = defaults.string(forKey: Keys.appWindowsShortcut).flatMap(Shortcut.init(encoded:))
            ?? .defaultAppWindows
    }

    /// Reads the saved rules. Apps excluded by the old on/off list become `.never` rules once.
    private static func loadRules(_ defaults: UserDefaults) -> [String: AppSwitchRule] {
        var rules = (defaults.dictionary(forKey: Keys.appRules) as? [String: String] ?? [:])
            .compactMapValues(AppSwitchRule.init(rawValue:))
        if let legacy = defaults.stringArray(forKey: Keys.legacyExcludedApps) {
            for id in legacy where rules[id] == nil { rules[id] = .never }
            defaults.set(rules.mapValues(\.rawValue), forKey: Keys.appRules)
            defaults.removeObject(forKey: Keys.legacyExcludedApps)
        }
        return rules
    }

    private static func option<T: RawRepresentable<String>>(_ defaults: UserDefaults, _ key: String, default value: T) -> T {
        defaults.string(forKey: key).flatMap(T.init(rawValue:)) ?? value
    }

    private enum Keys {
        static let showDelay = "showDelay"
        static let includeMinimized = "includeMinimized"
        static let includeHiddenApps = "includeHiddenApps"
        static let appRules = "appRules"
        static let pinnedApps = "pinnedApps"
        static let legacyExcludedApps = "excludedApps"
        static let iconSize = "iconSize"
        static let showWindowTitles = "showWindowTitles"
        static let panelOpacity = "panelOpacity"
        static let panelScreen = "panelScreen"
        static let hideFromScreenSharing = "hideFromScreenSharing"
        static let appVisibility = "appVisibility"
        static let switchShortcut = "switchShortcut"
        static let appWindowsShortcut = "appWindowsShortcut"
    }
}

extension ClosedRange where Bound == Double {
    func clamp(_ value: Double) -> Double { Swift.min(Swift.max(value, lowerBound), upperBound) }
}
