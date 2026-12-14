import Foundation

/// A key combination that opens the switcher: held modifiers plus one key.
/// Shift is never part of the binding; it reverses the direction instead.
public struct Shortcut: Equatable, Hashable {
    public struct Modifiers: OptionSet, Hashable {
        public let rawValue: UInt8
        public init(rawValue: UInt8) { self.rawValue = rawValue }

        public static let control = Modifiers(rawValue: 1 << 0)
        public static let option = Modifiers(rawValue: 1 << 1)
        public static let shift = Modifiers(rawValue: 1 << 2)
        public static let command = Modifiers(rawValue: 1 << 3)

        /// The modifiers that can be held to keep the switcher open.
        public static let holdable: Modifiers = [.control, .option, .command]

        /// Symbols in the order macOS shows them.
        var symbols: String {
            var out = ""
            if contains(.control) { out += "⌃" }
            if contains(.option) { out += "⌥" }
            if contains(.shift) { out += "⇧" }
            if contains(.command) { out += "⌘" }
            return out
        }
    }

    public static let escapeKeyCode: Int64 = 53

    public var keyCode: Int64
    /// Held modifiers, limited to `Modifiers.holdable`.
    public var modifiers: Modifiers
    /// What to show for the key, e.g. "⇥" or "`".
    public var keyLabel: String

    public init(keyCode: Int64, modifiers: Modifiers, keyLabel: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers.intersection(.holdable)
        self.keyLabel = keyLabel
    }

    public static let defaultSwitch = Shortcut(keyCode: 48, modifiers: [.command], keyLabel: "⇥")
    public static let defaultAppWindows = Shortcut(keyCode: 50, modifiers: [.command], keyLabel: "`")

    /// A usable shortcut holds ⌘, ⌥ or ⌃ (so plain typing is never hijacked) and isn't Esc.
    public var isValid: Bool {
        !modifiers.isEmpty && keyCode != Self.escapeKeyCode
    }

    public var displayString: String { modifiers.symbols + keyLabel }

    /// True when `keyCode` is pressed with exactly this shortcut's modifiers held. Shift is ignored.
    public func matches(keyCode: Int64, modifiers held: Modifiers) -> Bool {
        keyCode == self.keyCode && held.intersection(.holdable) == modifiers
    }

    /// True while every modifier of this shortcut is still held.
    public func isHeld(by held: Modifiers) -> Bool {
        held.isSuperset(of: modifiers)
    }

    // MARK: Storage

    public var encoded: String { "\(modifiers.rawValue):\(keyCode):\(keyLabel)" }

    public init?(encoded: String) {
        let parts = encoded.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3, let mods = UInt8(parts[0]), let code = Int64(parts[1]), !parts[2].isEmpty else { return nil }
        let shortcut = Shortcut(keyCode: code, modifiers: Modifiers(rawValue: mods), keyLabel: String(parts[2]))
        guard shortcut.isValid else { return nil }
        self = shortcut
    }
}
