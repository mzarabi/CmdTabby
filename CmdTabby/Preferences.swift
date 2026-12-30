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

extension SortOrder: PreferenceOption {}
extension SpaceScope: PreferenceOption {}

enum AppVisibility: String, PreferenceOption {
    case menuBar, menuBarAndDock, dock, hidden

    var title: String {
        switch self {
        case .menuBar: "Menu bar only"
        case .menuBarAndDock: "Menu bar and Dock"
        case .dock: "Dock only"
        case .hidden: "Neither"
        }
    }

    var showsMenuBar: Bool { self == .menuBar || self == .menuBarAndDock }
    var showsDock: Bool { self == .menuBarAndDock || self == .dock }
}

@MainActor @Observable
final class Preferences {
    static let shared = Preferences()
    static let showDelayRange = 0.0...0.5
    static let opacityRange = 0.5...1.0
    static let cornerRadiusRange = 0.0...50.0
    static let itemSpacingRange = 0.0...24.0

    @ObservationIgnored private let defaults: UserDefaults
    /// Called after `appVisibility` changes so the app can add or remove its menu bar item and Dock icon.
    @ObservationIgnored var onAppVisibilityChange: () -> Void = {}
    /// Called after either shortcut changes or recording starts/stops, so the event tap can pick up the new bindings.
    @ObservationIgnored var onShortcutsChange: () -> Void = {}
    /// Called after a move/resize setting changes, so the pointer tap can be restarted or stopped.
    @ObservationIgnored var onPointerDragChange: () -> Void = {}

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
    /// The window shortcut field that's waiting for keys, so only one records at a time. Not saved.
    var activeHotkeyRecorder: UUID?

    var showDelay: Double {
        didSet {
            let clamped = Self.showDelayRange.clamp(showDelay)
            if clamped != showDelay { showDelay = clamped; return }
            defaults.set(showDelay, forKey: Keys.showDelay)
        }
    }
    var sortOrder: SortOrder { didSet { defaults.set(sortOrder.rawValue, forKey: Keys.sortOrder) } }
    var includeMinimized: Bool { didSet { defaults.set(includeMinimized, forKey: Keys.includeMinimized) } }
    var includeHiddenApps: Bool { didSet { defaults.set(includeHiddenApps, forKey: Keys.includeHiddenApps) } }
    var includeWindowless: Bool { didSet { defaults.set(includeWindowless, forKey: Keys.includeWindowless) } }
    var spaceScope: SpaceScope { didSet { defaults.set(spaceScope.rawValue, forKey: Keys.spaceScope) } }
    var instantSpaceSwitch: Bool { didSet { defaults.set(instantSpaceSwitch, forKey: Keys.instantSpaceSwitch) } }
    var selectOnHover: Bool { didSet { defaults.set(selectOnHover, forKey: Keys.selectOnHover) } }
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
    var panelTheme: PanelTheme { didSet { defaults.set(panelTheme.rawValue, forKey: Keys.panelTheme) } }
    var colorScheme: ColorSchemeOverride { didSet { defaults.set(colorScheme.rawValue, forKey: Keys.colorScheme) } }
    /// Whether the glass selection moves as liquid. Off, it slides.
    var liquidSelection: Bool { didSet { defaults.set(liquidSelection, forKey: Keys.liquidSelection) } }
    var liquidSpeed: LiquidSpeed { didSet { defaults.set(liquidSpeed.rawValue, forKey: Keys.liquidSpeed) } }
    var cornerRadius: Double {
        didSet {
            let clamped = Self.cornerRadiusRange.clamp(cornerRadius)
            if clamped != cornerRadius { cornerRadius = clamped; return }
            defaults.set(cornerRadius, forKey: Keys.cornerRadius)
        }
    }
    var layoutStyle: LayoutStyle { didSet { defaults.set(layoutStyle.rawValue, forKey: Keys.layoutStyle) } }
    var itemSpacing: Double {
        didSet {
            let clamped = Self.itemSpacingRange.clamp(itemSpacing)
            if clamped != itemSpacing { itemSpacing = clamped; return }
            defaults.set(itemSpacing, forKey: Keys.itemSpacing)
        }
    }
    var panelPosition: PanelPosition { didSet { defaults.set(panelPosition.rawValue, forKey: Keys.panelPosition) } }
    var textSize: TextSize { didSet { defaults.set(textSize.rawValue, forKey: Keys.textSize) } }
    var fontDesign: FontDesign { didSet { defaults.set(fontDesign.rawValue, forKey: Keys.fontDesign) } }
    var titleAlignment: TitleAlignment { didSet { defaults.set(titleAlignment.rawValue, forKey: Keys.titleAlignment) } }
    var labelPosition: LabelPosition { didSet { defaults.set(labelPosition.rawValue, forKey: Keys.labelPosition) } }
    var ellipsisPosition: EllipsisPosition { didSet { defaults.set(ellipsisPosition.rawValue, forKey: Keys.ellipsisPosition) } }
    var boldSelectedTitle: Bool { didSet { defaults.set(boldSelectedTitle, forKey: Keys.boldSelectedTitle) } }
    var showStatusIcons: Bool { didSet { defaults.set(showStatusIcons, forKey: Keys.showStatusIcons) } }
    var showAppNames: Bool { didSet { defaults.set(showAppNames, forKey: Keys.showAppNames) } }
    var panelScreen: PanelScreen { didSet { defaults.set(panelScreen.rawValue, forKey: Keys.panelScreen) } }
    var hideFromScreenSharing: Bool { didSet { defaults.set(hideFromScreenSharing, forKey: Keys.hideFromScreenSharing) } }
    var appVisibility: AppVisibility {
        didSet {
            defaults.set(appVisibility.rawValue, forKey: Keys.appVisibility)
            onAppVisibilityChange()
        }
    }

    var windowsEnabled: Bool { didSet { defaults.set(windowsEnabled, forKey: Keys.windowsEnabled); onShortcutsChange() } }
    var windowsRepeatAction: RepeatAction {
        didSet { defaults.set(windowsRepeatAction.rawValue, forKey: Keys.windowsRepeatAction) }
    }
    private var windowShortcuts: [String: HotkeyShortcut] {
        didSet {
            defaults.set(try? JSONEncoder().encode(windowShortcuts), forKey: Keys.windowShortcuts)
            onShortcutsChange()
        }
    }

    subscript(windowShortcut action: WindowAction) -> HotkeyShortcut {
        get { windowShortcuts[action.rawValue] ?? action.defaultShortcut }
        set { windowShortcuts[action.rawValue] = newValue }
    }

    /// Whether giving an action `candidate` in place of `current` would clash with another one.
    /// Works by keys, not labels, and still sees a clash that's already saved.
    func isWindowShortcutTaken(_ candidate: HotkeyShortcut, replacing current: HotkeyShortcut) -> Bool {
        func same(_ a: HotkeyShortcut, _ b: HotkeyShortcut) -> Bool { a.keyCode == b.keyCode && a.modifiers == b.modifiers }
        let users = WindowAction.allCases.filter { same(self[windowShortcut: $0], candidate) }.count
        return users > (same(candidate, current) ? 1 : 0)
    }

    var dragSnapEnabled: Bool {
        didSet { defaults.set(dragSnapEnabled, forKey: Keys.dragSnapEnabled); onPointerDragChange() }
    }

    var pointerDragEnabled: Bool {
        didSet { defaults.set(pointerDragEnabled, forKey: Keys.pointerDragEnabled); onPointerDragChange() }
    }
    private(set) var pointerMoveModifiers: Set<DragModifier> {
        didSet {
            defaults.set(pointerMoveModifiers.map(\.rawValue).sorted(), forKey: Keys.pointerMoveModifiers)
            onPointerDragChange()
        }
    }
    private(set) var pointerResizeModifiers: Set<DragModifier> {
        didSet {
            defaults.set(pointerResizeModifiers.map(\.rawValue).sorted(), forKey: Keys.pointerResizeModifiers)
            onPointerDragChange()
        }
    }
    var pointerResizeMode: ResizeMode {
        didSet { defaults.set(pointerResizeMode.rawValue, forKey: Keys.pointerResizeMode); onPointerDragChange() }
    }

    var pointerDragConfiguration: PointerDragConfiguration {
        PointerDragConfiguration(
            move: pointerMoveModifiers, resize: pointerResizeModifiers, resizeMode: pointerResizeMode)
    }

    /// Adds or removes a key for moving or resizing. Refused if it would leave no keys, or make the two alike.
    func toggle(_ modifier: DragModifier, for mode: DragMode) {
        let current = mode == .move ? pointerMoveModifiers : pointerResizeModifiers
        let other = mode == .move ? pointerResizeModifiers : pointerMoveModifiers
        let changed = current.symmetricDifference([modifier])
        guard !changed.isEmpty, changed != other else { return }
        if mode == .move { pointerMoveModifiers = changed } else { pointerResizeModifiers = changed }
    }

    var windowFilter: WindowFilter {
        WindowFilter(includeMinimized: includeMinimized, includeHiddenApps: includeHiddenApps,
                     spaceScope: spaceScope, rules: appRules, includeWindowless: includeWindowless)
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        showDelay = Self.showDelayRange.clamp(defaults.object(forKey: Keys.showDelay) as? Double ?? 0.12)
        sortOrder = Self.option(defaults, Keys.sortOrder, default: .recent)
        includeMinimized = defaults.object(forKey: Keys.includeMinimized) as? Bool ?? true
        includeHiddenApps = defaults.object(forKey: Keys.includeHiddenApps) as? Bool ?? true
        includeWindowless = defaults.bool(forKey: Keys.includeWindowless)
        spaceScope = Self.loadSpaceScope(defaults)
        instantSpaceSwitch = defaults.object(forKey: Keys.instantSpaceSwitch) as? Bool ?? false
        selectOnHover = defaults.object(forKey: Keys.selectOnHover) as? Bool ?? true
        appRules = Self.loadRules(defaults)
        pinnedApps = defaults.stringArray(forKey: Keys.pinnedApps) ?? []
        iconSize = Self.option(defaults, Keys.iconSize, default: .medium)
        showWindowTitles = defaults.object(forKey: Keys.showWindowTitles) as? Bool ?? true
        panelOpacity = Self.opacityRange.clamp(defaults.object(forKey: Keys.panelOpacity) as? Double ?? 1)
        panelTheme = Self.option(defaults, Keys.panelTheme, default: .glass)
        colorScheme = Self.option(defaults, Keys.colorScheme, default: .system)
        liquidSelection = defaults.object(forKey: Keys.liquidSelection) as? Bool ?? true
        liquidSpeed = Self.option(defaults, Keys.liquidSpeed, default: .normal)
        cornerRadius = Self.cornerRadiusRange.clamp(defaults.object(forKey: Keys.cornerRadius) as? Double ?? 40)
        layoutStyle = Self.option(defaults, Keys.layoutStyle, default: .strip)
        itemSpacing = Self.itemSpacingRange.clamp(defaults.object(forKey: Keys.itemSpacing) as? Double ?? 0)
        panelPosition = Self.option(defaults, Keys.panelPosition, default: .center)
        textSize = Self.option(defaults, Keys.textSize, default: .medium)
        fontDesign = Self.option(defaults, Keys.fontDesign, default: .system)
        titleAlignment = Self.option(defaults, Keys.titleAlignment, default: .center)
        labelPosition = Self.option(defaults, Keys.labelPosition, default: .bottom)
        ellipsisPosition = Self.option(defaults, Keys.ellipsisPosition, default: .end)
        boldSelectedTitle = defaults.object(forKey: Keys.boldSelectedTitle) as? Bool ?? false
        showStatusIcons = defaults.object(forKey: Keys.showStatusIcons) as? Bool ?? true
        showAppNames = defaults.object(forKey: Keys.showAppNames) as? Bool ?? true
        panelScreen = Self.option(defaults, Keys.panelScreen, default: .mouse)
        hideFromScreenSharing = defaults.object(forKey: Keys.hideFromScreenSharing) as? Bool ?? true
        appVisibility = Self.option(defaults, Keys.appVisibility, default: .menuBar)
        windowsEnabled = defaults.bool(forKey: Keys.windowsEnabled)
        windowsRepeatAction = Self.option(defaults, Keys.windowsRepeatAction, default: .nothing)
        windowShortcuts = defaults.data(forKey: Keys.windowShortcuts)
            .flatMap { try? JSONDecoder().decode([String: HotkeyShortcut].self, from: $0) } ?? [:]
        dragSnapEnabled = defaults.bool(forKey: Keys.dragSnapEnabled)
        pointerDragEnabled = defaults.bool(forKey: Keys.pointerDragEnabled)
        pointerMoveModifiers = Self.modifiers(defaults, Keys.pointerMoveModifiers, default: [.command, .shift])
        pointerResizeModifiers = Self.modifiers(defaults, Keys.pointerResizeModifiers, default: [.option, .shift])
        pointerResizeMode = Self.option(defaults, Keys.pointerResizeMode, default: .classic)
        switchShortcut = defaults.string(forKey: Keys.switchShortcut).flatMap(Shortcut.init(encoded:)) ?? .defaultSwitch
        appWindowsShortcut = defaults.string(forKey: Keys.appWindowsShortcut).flatMap(Shortcut.init(encoded:))
            ?? .defaultAppWindows
    }

    /// Puts the look, layout and text settings back to their defaults. Screen and privacy are left alone.
    func resetAppearance() {
        panelTheme = .glass
        colorScheme = .system
        liquidSelection = true
        liquidSpeed = .normal
        cornerRadius = 40
        panelOpacity = 1
        layoutStyle = .strip
        iconSize = .medium
        itemSpacing = 0
        panelPosition = .center
        textSize = .medium
        fontDesign = .system
        titleAlignment = .center
        labelPosition = .bottom
        ellipsisPosition = .end
        boldSelectedTitle = false
        showStatusIcons = true
        showAppNames = true
        showWindowTitles = true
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

    /// Reads the saved scope. The old "include other Spaces" switch, if it was off, becomes `.visible` once.
    private static func loadSpaceScope(_ defaults: UserDefaults) -> SpaceScope {
        if let included = defaults.object(forKey: Keys.legacyIncludeOtherSpaces) as? Bool {
            if !included && defaults.object(forKey: Keys.spaceScope) == nil {
                defaults.set(SpaceScope.visible.rawValue, forKey: Keys.spaceScope)
            }
            defaults.removeObject(forKey: Keys.legacyIncludeOtherSpaces)
        }
        return option(defaults, Keys.spaceScope, default: .all)
    }

    private static func option<T: RawRepresentable<String>>(_ defaults: UserDefaults, _ key: String, default value: T) -> T {
        defaults.string(forKey: key).flatMap(T.init(rawValue:)) ?? value
    }

    private static func modifiers(_ defaults: UserDefaults, _ key: String, default value: Set<DragModifier>) -> Set<DragModifier> {
        let saved = Set(defaults.stringArray(forKey: key)?.compactMap(DragModifier.init(rawValue:)) ?? [])
        return saved.isEmpty ? value : saved
    }

    private enum Keys {
        static let showDelay = "showDelay"
        static let sortOrder = "sortOrder"
        static let includeMinimized = "includeMinimized"
        static let includeHiddenApps = "includeHiddenApps"
        static let includeWindowless = "includeWindowless"
        static let spaceScope = "spaceScope"
        static let instantSpaceSwitch = "instantSpaceSwitch"
        static let legacyIncludeOtherSpaces = "includeOtherSpaces"
        static let selectOnHover = "selectOnHover"
        static let appRules = "appRules"
        static let pinnedApps = "pinnedApps"
        static let legacyExcludedApps = "excludedApps"
        static let iconSize = "iconSize"
        static let showWindowTitles = "showWindowTitles"
        static let panelOpacity = "panelOpacity"
        static let panelScreen = "panelScreen"
        static let panelTheme = "panelTheme"
        static let colorScheme = "colorScheme"
        static let liquidSelection = "liquidSelection"
        static let liquidSpeed = "liquidSpeed"
        static let cornerRadius = "cornerRadius"
        static let layoutStyle = "layoutStyle"
        static let itemSpacing = "itemSpacing"
        static let panelPosition = "panelPosition"
        static let textSize = "textSize"
        static let fontDesign = "fontDesign"
        static let showAppNames = "showAppNames"
        static let titleAlignment = "titleAlignment"
        static let labelPosition = "labelPosition"
        static let ellipsisPosition = "ellipsisPosition"
        static let boldSelectedTitle = "boldSelectedTitle"
        static let showStatusIcons = "showStatusIcons"
        static let hideFromScreenSharing = "hideFromScreenSharing"
        static let appVisibility = "appVisibility"
        static let switchShortcut = "switchShortcut"
        static let appWindowsShortcut = "appWindowsShortcut"
        static let windowsEnabled = "windowsEnabled"
        static let windowsRepeatAction = "windowsRepeatAction"
        static let windowShortcuts = "windowShortcuts"
        static let dragSnapEnabled = "dragSnapEnabled"
        static let pointerDragEnabled = "pointerDragEnabled"
        static let pointerMoveModifiers = "pointerMoveModifiers"
        static let pointerResizeModifiers = "pointerResizeModifiers"
        static let pointerResizeMode = "pointerResizeMode"
    }
}

extension ClosedRange where Bound == Double {
    func clamp(_ value: Double) -> Double { Swift.min(Swift.max(value, lowerBound), upperBound) }
}
