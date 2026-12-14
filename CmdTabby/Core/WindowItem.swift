import Foundation

/// A single window, as shown in the switcher.
public struct WindowItem: Hashable, Identifiable {
    public let id: UInt32          // CGWindowID
    public let pid: Int32
    public let bundleID: String?
    public let appName: String
    public let title: String
    public let isMinimized: Bool
    public let isAppHidden: Bool

    public init(id: UInt32, pid: Int32, appName: String, title: String, isMinimized: Bool,
                isAppHidden: Bool = false, bundleID: String? = nil) {
        self.id = id
        self.pid = pid
        self.bundleID = bundleID
        self.appName = appName
        self.title = title
        self.isMinimized = isMinimized
        self.isAppHidden = isAppHidden
    }
}
