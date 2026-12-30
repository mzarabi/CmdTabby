import Foundation

/// Which windows the switcher lists. Pure logic so it can be unit tested.
public struct WindowFilter: Equatable {
    public var includeMinimized: Bool
    public var includeHiddenApps: Bool
    public var spaceScope: SpaceScope
    public var rules: [String: AppSwitchRule]
    public var includeWindowless: Bool

    public init(includeMinimized: Bool = true, includeHiddenApps: Bool = true, spaceScope: SpaceScope = .all,
                rules: [String: AppSwitchRule] = [:], includeWindowless: Bool = false) {
        self.includeMinimized = includeMinimized
        self.includeHiddenApps = includeHiddenApps
        self.spaceScope = spaceScope
        self.rules = rules
        self.includeWindowless = includeWindowless
    }

    public func accepts(_ item: WindowItem) -> Bool {
        if let id = item.bundleID, rules[id] == .never { return false }
        if item.isMinimized && !includeMinimized { return false }
        if item.isAppHidden && !includeHiddenApps { return false }
        return true
    }

    /// Kept separate from `accepts`: windows outside the scope still take part in the recent order.
    public func acceptsSpace(_ item: WindowItem) -> Bool {
        spaceScope.includes(item.space)
    }

    /// Bundle IDs of apps that should be listed even with no windows.
    public var alwaysShown: [String] {
        rules.filter { $0.value == .always }.map(\.key).sorted()
    }

    /// An app with its own rule ignores `includeWindowless`.
    public func entriesWithoutWindows(running windowless: [String]) -> [String] {
        var seen = Set(alwaysShown)
        let others = includeWindowless ? windowless.filter { rules[$0] == nil && seen.insert($0).inserted } : []
        return alwaysShown + others
    }
}
