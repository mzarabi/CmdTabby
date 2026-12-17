import Foundation

/// Most-recently-used ordering of windows.
///
/// The recorded `ids` (saved between launches by `MRUStore`) decide where windows that aren't on
/// screen go: other Spaces, minimized, hidden apps. On-screen windows always keep their z-order
/// among themselves, and the frontmost one always comes first. Unknown windows go last.
public struct MRUList {
    public private(set) var ids: [UInt32] = []

    public init(ids: [UInt32] = []) { self.ids = ids }

    public mutating func bump(_ id: UInt32) {
        ids.removeAll { $0 == id }
        ids.insert(id, at: 0)
    }

    public mutating func replace(with ids: [UInt32]) { self.ids = ids }

    public func order(items: [WindowItem], zOrder: [UInt32]) -> [WindowItem] {
        let byID = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let visible = zOrder.filter { byID[$0] != nil }
        var ranked = ids.filter { byID[$0] != nil }
        if let front = visible.first {
            ranked.removeAll { $0 == front }
            ranked.insert(front, at: 0)
        }

        // The recorded order picks which positions on-screen windows take; z-order says who gets which.
        let known = Set(ranked)
        let visibleSet = Set(visible)
        var knownVisible = visible.filter(known.contains).makeIterator()
        ranked = ranked.map { visibleSet.contains($0) ? knownVisible.next() ?? $0 : $0 }

        // An on-screen window with no history goes right behind the window it sits behind.
        for (above, id) in zip(visible, visible.dropFirst()) where !known.contains(id) {
            ranked.insert(id, at: ranked.firstIndex(of: above).map { $0 + 1 } ?? ranked.endIndex)
        }

        let placed = Set(ranked)
        return ranked.compactMap { byID[$0] } + items.filter { !placed.contains($0.id) }
    }
}
