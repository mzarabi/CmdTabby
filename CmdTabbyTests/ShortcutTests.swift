import Foundation
import Testing
@testable import CmdTabby

struct ShortcutTests {
    @Test func defaultsDisplayLikeMacOS() {
        #expect(Shortcut.defaultSwitch.displayString == "⌘⇥")
        #expect(Shortcut.defaultAppWindows.displayString == "⌘`")
        #expect(Shortcut(keyCode: 49, modifiers: [.control, .option, .command], keyLabel: "Space").displayString == "⌃⌥⌘Space")
    }

    @Test func requiresAHoldableModifier() {
        #expect(!Shortcut(keyCode: 48, modifiers: [], keyLabel: "⇥").isValid)
        #expect(!Shortcut(keyCode: 48, modifiers: [.shift], keyLabel: "⇥").isValid)
        #expect(!Shortcut(keyCode: Shortcut.escapeKeyCode, modifiers: [.command], keyLabel: "⎋").isValid)
        #expect(Shortcut(keyCode: 48, modifiers: [.option], keyLabel: "⇥").isValid)
    }

    @Test func matchesExactModifiersAndIgnoresShift() {
        let s = Shortcut.defaultSwitch
        #expect(s.matches(keyCode: 48, modifiers: [.command]))
        #expect(s.matches(keyCode: 48, modifiers: [.command, .shift]))
        #expect(!s.matches(keyCode: 48, modifiers: [.command, .option]))
        #expect(!s.matches(keyCode: 48, modifiers: [.option]))
        #expect(!s.matches(keyCode: 50, modifiers: [.command]))
    }

    @Test func tellsRightCommandFromLeft() {
        #expect(LeadKeyLeader.isRightCommandOnly(rawFlags: 0x10 | 0x100000))
        #expect(!LeadKeyLeader.isRightCommandOnly(rawFlags: 0x08 | 0x100000))
        #expect(!LeadKeyLeader.isRightCommandOnly(rawFlags: 0x18 | 0x100000))
        #expect(!LeadKeyLeader.isRightCommandOnly(rawFlags: 0))
    }

    @Test func staysHeldWhileAllModifiersDown() {
        let s = Shortcut(keyCode: 48, modifiers: [.option, .command], keyLabel: "⇥")
        #expect(s.isHeld(by: [.option, .command, .shift]))
        #expect(!s.isHeld(by: [.command]))
    }

    @Test func roundTripsThroughStorage() throws {
        for s in [Shortcut.defaultSwitch, .defaultAppWindows, Shortcut(keyCode: 41, modifiers: [.option], keyLabel: ":")] {
            #expect(Shortcut(encoded: s.encoded) == s)
        }
    }

    @Test func rejectsBadStorage() {
        #expect(Shortcut(encoded: "") == nil)
        #expect(Shortcut(encoded: "8:48") == nil)
        #expect(Shortcut(encoded: "0:48:⇥") == nil)   // no modifier
        #expect(Shortcut(encoded: "x:48:⇥") == nil)
    }
}

@MainActor
struct ShortcutPreferencesTests {
    private func makeDefaults() -> UserDefaults {
        let name = "CmdTabbyTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func defaultsAndPersistence() {
        let defaults = makeDefaults()
        let prefs = Preferences(defaults: defaults)
        #expect(prefs.switchShortcut == .defaultSwitch)
        #expect(prefs.appWindowsShortcut == .defaultAppWindows)

        let custom = Shortcut(keyCode: 48, modifiers: [.option], keyLabel: "⇥")
        prefs.switchShortcut = custom
        #expect(Preferences(defaults: defaults).switchShortcut == custom)
    }

    @Test func notifiesOnChangeAndRecording() {
        let prefs = Preferences(defaults: makeDefaults())
        var calls = 0
        prefs.onShortcutsChange = { calls += 1 }
        prefs.switchShortcut = Shortcut(keyCode: 48, modifiers: [.option], keyLabel: "⇥")
        prefs.isRecordingShortcut = true
        prefs.isRecordingShortcut = false
        #expect(calls == 3)
    }

    @Test func corruptStoredShortcutFallsBackToDefault() {
        let defaults = makeDefaults()
        defaults.set("garbage", forKey: "switchShortcut")
        #expect(Preferences(defaults: defaults).switchShortcut == .defaultSwitch)
    }
}
