import Foundation

/// Whether an app shows up in the switcher.
public enum AppSwitchRule: String, CaseIterable, Identifiable {
    /// Listed even when it has no windows (or isn't running). Choosing it opens the app.
    case always
    /// The default: listed only while it has windows.
    case withWindows
    /// Never listed.
    case never

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .always: "Always"
        case .withWindows: "With windows"
        case .never: "Never"
        }
    }
}
