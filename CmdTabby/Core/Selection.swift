import Foundation

/// Selection cursor for the switcher list. Pure logic so it can be unit tested.
public struct Selection: Equatable {
    public private(set) var index = 0
    public private(set) var count = 0

    public init() {}

    /// ⌘Tab starts one past the focused window (`from`, which is 0 in recent order, so the previous
    /// window); ⌘⇧Tab starts one before it (the last window in recent order). With no focused window
    /// (`from` is nil, e.g. on an empty desktop) it starts on the first or last window.
    public mutating func start(count: Int, reverse: Bool, from: Int? = 0) {
        self.count = count
        guard count > 1 else { index = 0; return }
        guard let from else { index = reverse ? count - 1 : 0; return }
        index = ((from + (reverse ? -1 : 1)) % count + count) % count
    }

    /// Replaces the list size and index after the list was edited.
    public mutating func reset(count: Int, index: Int) {
        self.count = max(0, count)
        self.index = min(max(index, 0), max(self.count - 1, 0))
    }

    public mutating func step(reverse: Bool) {
        guard count >= 1 else { return }
        index = ((index + (reverse ? -1 : 1)) % count + count) % count
    }

    /// Moves to a specific index, e.g. the window under the pointer. Out-of-range indexes are ignored.
    public mutating func select(_ index: Int) {
        guard (0..<count).contains(index) else { return }
        self.index = index
    }

    /// Call after the item at the current index was removed from the list.
    public mutating func removeCurrent() {
        count = max(0, count - 1)
        index = min(index, max(count - 1, 0))
    }
}
