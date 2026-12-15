import Foundation

/// Most-recently-used ordering of windows.
///
/// On-screen windows are ordered by their z-order (front to back), which equals MRU
/// among visible windows. Everything else (minimized, hidden apps) follows in the
/// order recorded in the `ids` list (saved between launches by `MRUStore`); unknown windows go last.
public struct MRUList {
    public private(set) var ids: [UInt32] = []

    public init(ids: [UInt32] = []) { self.ids = ids }

    public mutating func bump(_ id: UInt32) {
        ids.removeAll { $0 == id }
        ids.insert(id, at: 0)
    }

    public mutating func replace(with ids: [UInt32]) { self.ids = ids }

    public func order(items: [WindowItem], zOrder: [UInt32]) -> [WindowItem] {
        let z = Dictionary(zOrder.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
        let m = Dictionary(ids.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
        return items.enumerated().sorted { l, r in
            switch (z[l.element.id], z[r.element.id]) {
            case let (a?, b?): return a < b
            case (_?, nil): return true
            case (nil, _?): return false
            default:
                switch (m[l.element.id], m[r.element.id]) {
                case let (a?, b?): return a < b
                case (_?, nil): return true
                case (nil, _?): return false
                default: return l.offset < r.offset
                }
            }
        }.map(\.element)
    }
}
