import Foundation

public enum PinOrdering {
    /// Moves windows of pinned apps to the front, in the pinned order. Everything keeps its
    /// relative order otherwise, so one app's windows stay in recent-first order.
    public static func apply(_ items: [WindowItem], pinned: [String]) -> [WindowItem] {
        guard !pinned.isEmpty else { return items }
        let rank = Dictionary(pinned.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        let pinnedItems = items.enumerated()
            .filter { $0.element.bundleID.flatMap { rank[$0] } != nil }
        let sortedPinned = pinnedItems.sorted { lhs, rhs in
            let l = rank[lhs.element.bundleID ?? ""] ?? 0
            let r = rank[rhs.element.bundleID ?? ""] ?? 0
            return l == r ? lhs.offset < rhs.offset : l < r
        }.map(\.element)
        let rest = items.filter { $0.bundleID.flatMap { rank[$0] } == nil }
        return sortedPinned + rest
    }
}
