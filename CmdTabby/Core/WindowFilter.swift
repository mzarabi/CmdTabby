import Foundation

/// Which windows the switcher lists. Pure logic so it can be unit tested.
public struct WindowFilter: Equatable {
    public var includeMinimized: Bool
    public var includeHiddenApps: Bool
    public var excludedBundleIDs: Set<String>

    public init(includeMinimized: Bool = true, includeHiddenApps: Bool = true, excludedBundleIDs: Set<String> = []) {
        self.includeMinimized = includeMinimized
        self.includeHiddenApps = includeHiddenApps
        self.excludedBundleIDs = excludedBundleIDs
    }

    public func accepts(_ item: WindowItem) -> Bool {
        if let id = item.bundleID, excludedBundleIDs.contains(id) { return false }
        if item.isMinimized && !includeMinimized { return false }
        if item.isAppHidden && !includeHiddenApps { return false }
        return true
    }
}
