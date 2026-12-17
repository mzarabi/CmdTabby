import Foundation

/// One display's Spaces, in the order they sit left to right.
public struct DisplaySpaces: Equatable, Sendable {
    public let identifier: String
    public let spaces: [UInt64]

    public init(identifier: String, spaces: [UInt64]) {
        self.identifier = identifier
        self.spaces = spaces
    }
}

public enum SpaceSteps {
    /// How many Spaces to move to get from `active` to a window on `target`: negative is left.
    /// Nil when there is nothing to do or no safe answer: already there, a window on several
    /// Spaces or none, or a Space on another display.
    public static func between(active: UInt64, target: Set<UInt64>, displays: [DisplaySpaces]) -> Int? {
        guard target.count == 1, let destination = target.first, destination != active,
              let display = displays.first(where: { $0.spaces.contains(active) }),
              let from = display.spaces.firstIndex(of: active),
              let to = display.spaces.firstIndex(of: destination) else { return nil }
        return to - from
    }
}
