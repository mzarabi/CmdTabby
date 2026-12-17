import Foundation

/// Which Spaces the switcher lists windows from.
public enum SpaceScope: String, CaseIterable, Identifiable, Sendable {
    case all, visible, current

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all: "All Spaces"
        case .visible: "Visible Spaces"
        case .current: "Current Space"
        }
    }

    public var explanation: String {
        switch self {
        case .all: "All desktops and fullscreen apps."
        case .visible: "What's showing on each display."
        case .current: "Only the Space you're in."
        }
    }

    public func includes(_ space: WindowSpace) -> Bool {
        switch self {
        case .all: true
        case .visible: space != .other
        case .current: space == .focused
        }
    }
}

/// Where a window is, relative to the Spaces on screen.
public enum WindowSpace: Hashable, CaseIterable, Sendable {
    /// On the Space with keyboard focus.
    case focused
    /// On a Space another display is showing.
    case visible
    /// On a Space no display is showing.
    case other

    /// Classifies a window from the Spaces it belongs to. A window whose Spaces are unknown counts
    /// as focused, and so does any visible window when the focused Space itself is unknown.
    public static func of(_ spaces: Set<UInt64>, visible: Set<UInt64>, active: UInt64?) -> WindowSpace {
        guard !spaces.isEmpty else { return .focused }
        if let active, spaces.contains(active) { return .focused }
        if spaces.isDisjoint(with: visible) { return .other }
        return active == nil ? .focused : .visible
    }
}
