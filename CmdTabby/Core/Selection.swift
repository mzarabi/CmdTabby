import Foundation

/// Selection cursor for the switcher list. Pure logic so it can be unit tested.
public struct Selection: Equatable {
    public private(set) var index = 0
    public private(set) var count = 0

    public init() {}

    /// ⌘Tab starts on the *previous* window (index 1); ⌘⇧Tab starts on the last one.
    public mutating func start(count: Int, reverse: Bool) {
        self.count = count
        index = count <= 1 ? 0 : (reverse ? count - 1 : 1)
    }

    public mutating func step(reverse: Bool) {
        guard count >= 1 else { return }
        index = ((index + (reverse ? -1 : 1)) % count + count) % count
    }

    /// Call after the item at the current index was removed from the list.
    public mutating func removeCurrent() {
        count = max(0, count - 1)
        index = min(index, max(count - 1, 0))
    }
}
