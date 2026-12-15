import Foundation

public enum SortOrder: String, CaseIterable, Identifiable {
    case recent, name, launchOrder, dockOrder

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .recent: "Most recently used"
        case .name: "App name"
        case .launchOrder: "Launch order"
        case .dockOrder: "Dock order"
        }
    }
}

public enum WindowSorting {
    /// Reorders windows that arrive in recent-first order. Sorts are stable, so one app's windows
    /// (and apps that tie) stay in recent-first order.
    public static func apply(_ items: [WindowItem], order: SortOrder, launchDates: [Int32: Date] = [:],
                             dockBundleIDs: [String] = []) -> [WindowItem] {
        switch order {
        case .recent:
            return items
        case .name:
            return stable(items) { l, r in
                let c = l.appName.localizedStandardCompare(r.appName)
                return c == .orderedSame ? nil : c == .orderedAscending
            }
        case .launchOrder:
            return stable(items) { l, r in
                let a = launchDates[l.pid] ?? .distantFuture, b = launchDates[r.pid] ?? .distantFuture
                return a == b ? nil : a < b
            }
        case .dockOrder:
            let rank = Dictionary(dockBundleIDs.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
            return stable(items) { l, r in
                let a = l.bundleID.flatMap { rank[$0] } ?? Int.max
                let b = r.bundleID.flatMap { rank[$0] } ?? Int.max
                return a == b ? nil : a < b
            }
        }
    }

    /// `before` returns nil when two items tie, which keeps their incoming order.
    private static func stable(_ items: [WindowItem], before: (WindowItem, WindowItem) -> Bool?) -> [WindowItem] {
        items.enumerated().sorted { l, r in
            before(l.element, r.element) ?? (l.offset < r.offset)
        }.map(\.element)
    }
}
