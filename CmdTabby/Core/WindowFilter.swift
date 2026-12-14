import Foundation

/// Which windows the switcher lists. Pure logic so it can be unit tested.
public struct WindowFilter: Equatable {
    public var includeMinimized: Bool
    public var includeHiddenApps: Bool
    public var rules: [String: AppSwitchRule]

    public init(includeMinimized: Bool = true, includeHiddenApps: Bool = true, rules: [String: AppSwitchRule] = [:]) {
        self.includeMinimized = includeMinimized
        self.includeHiddenApps = includeHiddenApps
        self.rules = rules
    }

    public func accepts(_ item: WindowItem) -> Bool {
        if let id = item.bundleID, rules[id] == .never { return false }
        if item.isMinimized && !includeMinimized { return false }
        if item.isAppHidden && !includeHiddenApps { return false }
        return true
    }

    /// Bundle IDs of apps that should be listed even with no windows.
    public var alwaysShown: [String] {
        rules.filter { $0.value == .always }.map(\.key).sorted()
    }
}
