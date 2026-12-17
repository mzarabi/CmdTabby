import Foundation

/// A single window, as shown in the switcher. A placeholder stands in for an app that has no
/// windows but is set to always show; choosing it opens the app.
public struct WindowItem: Hashable, Identifiable {
    public let id: UInt32          // CGWindowID, or a synthetic id for placeholders
    public let pid: Int32
    public let bundleID: String?
    public let appName: String
    public let title: String
    public let isMinimized: Bool
    public let isAppHidden: Bool
    public let isPlaceholder: Bool
    public let space: WindowSpace

    public init(id: UInt32, pid: Int32, appName: String, title: String, isMinimized: Bool,
                isAppHidden: Bool = false, bundleID: String? = nil, isPlaceholder: Bool = false,
                space: WindowSpace = .focused) {
        self.id = id
        self.pid = pid
        self.bundleID = bundleID
        self.appName = appName
        self.title = title
        self.isMinimized = isMinimized
        self.isAppHidden = isAppHidden
        self.isPlaceholder = isPlaceholder
        self.space = space
    }

    /// A copy with the given state changed. Used to keep the open panel in step with what the user just did.
    public func updating(isMinimized: Bool? = nil, isAppHidden: Bool? = nil) -> WindowItem {
        WindowItem(id: id, pid: pid, appName: appName, title: title,
                   isMinimized: isMinimized ?? self.isMinimized,
                   isAppHidden: isAppHidden ?? self.isAppHidden,
                   bundleID: bundleID, isPlaceholder: isPlaceholder, space: space)
    }
}
