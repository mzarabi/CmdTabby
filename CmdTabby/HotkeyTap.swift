import AppKit
import CoreGraphics
import os

enum SwitcherCommand {
    case begin(reverse: Bool, currentAppOnly: Bool)
    case step(reverse: Bool)
    case commit
    case cancel
    case closeWindow, minimizeWindow, hideApp, quitApp
}

extension Shortcut.Modifiers {
    init(_ flags: CGEventFlags) {
        var mods: Shortcut.Modifiers = []
        if flags.contains(.maskCommand) { mods.insert(.command) }
        if flags.contains(.maskAlternate) { mods.insert(.option) }
        if flags.contains(.maskControl) { mods.insert(.control) }
        if flags.contains(.maskShift) { mods.insert(.shift) }
        self = mods
    }

    init(_ flags: NSEvent.ModifierFlags) {
        var mods: Shortcut.Modifiers = []
        if flags.contains(.command) { mods.insert(.command) }
        if flags.contains(.option) { mods.insert(.option) }
        if flags.contains(.control) { mods.insert(.control) }
        if flags.contains(.shift) { mods.insert(.shift) }
        self = mods
    }
}

/// LeadKey can use Right ⌘ as its leader key. Holding it opens a search where Tab moves through
/// the results, so CmdTabby leaves Right ⌘ alone while that is the case.
enum LeadKeyLeader {
    private static let rightCommand: UInt64 = 0x10, leftCommand: UInt64 = 0x08
    private static let defaults = UserDefaults(suiteName: "dev.zarabi.LeadKey")

    /// True when the device-level flags have Right ⌘ down and Left ⌘ up.
    static func isRightCommandOnly(rawFlags: UInt64) -> Bool {
        rawFlags & rightCommand != 0 && rawFlags & leftCommand == 0
    }

    /// Read when Right ⌘ is held with no switcher open, not for every key.
    static var isRightCommand: Bool { defaults?.string(forKey: "modifierKey") == "rightCommand" }
}

/// CGEvent tap on its own thread. It swallows the switcher shortcuts (and the keys that act on
/// the selection while the switcher is open) so the system switcher never appears, and turns
/// them into `SwitcherCommand`s delivered on the main queue.
final class HotkeyTap: @unchecked Sendable {
    private enum Key {
        static let left: Int64 = 123, right: Int64 = 124, down: Int64 = 125, up: Int64 = 126
        static let w: Int64 = 13, m: Int64 = 46, h: Int64 = 4, q: Int64 = 12
    }

    /// `nil` means the binding is off (e.g. while a new shortcut is being recorded).
    private struct Bindings {
        var next: Shortcut?
        var appWindows: Shortcut?
    }

    private let handler: @MainActor (SwitcherCommand) -> Void
    private var tap: CFMachPort?
    private var thread: Thread?
    private let runLoop = OSAllocatedUnfairLock<CFRunLoop?>(initialState: nil)
    private let bindings = OSAllocatedUnfairLock(initialState: Bindings())
    /// Modifiers that must stay held to keep the switcher open. Read and written on the tap thread,
    /// and cleared from the main thread by `stop()` and `endSession()`.
    private let activeModifiers = OSAllocatedUnfairLock<Shortcut.Modifiers?>(initialState: nil)

    init(handler: @escaping @MainActor (SwitcherCommand) -> Void) {
        self.handler = handler
    }

    var isRunning: Bool { tap != nil }

    /// Safe to call from any thread, at any time.
    func update(next: Shortcut?, appWindows: Shortcut?) {
        bindings.withLock { $0 = Bindings(next: next, appWindows: appWindows) }
    }

    func start() {
        guard tap == nil else { return }
        let mask: CGEventMask = (1 << CGEventType.keyDown.rawValue)
            | (1 << CGEventType.keyUp.rawValue)
            | (1 << CGEventType.flagsChanged.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, refcon in
            let me = Unmanaged<HotkeyTap>.fromOpaque(refcon!).takeUnretainedValue()
            return me.handle(type: type, event: event)
        }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return }
        tap = port

        let t = Thread { [port, runLoop] in
            let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
            runLoop.withLock { $0 = CFRunLoopGetCurrent() }
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: port, enable: true)
            CFRunLoopRun()
        }
        t.name = "CmdTabby.HotkeyTap"
        t.qualityOfService = .userInteractive
        t.start()
        thread = t
    }

    /// Turns the tap off and lets the thread exit, so the system switcher works again. `start()` can
    /// be called afterwards. Call from the main thread.
    func stop() {
        guard let port = tap else { return }
        CGEvent.tapEnable(tap: port, enable: false)
        CFMachPortInvalidate(port)
        runLoop.withLock { loop in
            if let loop { CFRunLoopStop(loop) }
            loop = nil
        }
        tap = nil
        thread = nil
        endSession()
    }

    /// Forgets the open switcher, for when it was closed by something other than the keyboard.
    /// Keys go back to the front app, and the next shortcut press opens the switcher again.
    func endSession() {
        activeModifiers.withLock { $0 = nil }
    }

    private func send(_ cmd: SwitcherCommand) {
        let h = handler
        DispatchQueue.main.async { MainActor.assumeIsolated { h(cmd) } }
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap, AXIsProcessTrusted() { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)

        case .flagsChanged:
            let flags = Shortcut.Modifiers(event.flags)
            let released = activeModifiers.withLock { held in
                guard let modifiers = held, !modifiers.isSubset(of: flags) else { return false }
                held = nil
                return true
            }
            if released { send(.commit) }
            return Unmanaged.passUnretained(event)

        case .keyDown, .keyUp:
            return handleKey(event: event, isDown: type == .keyDown)

        default:
            return Unmanaged.passUnretained(event)
        }
    }

    private func handleKey(event: CGEvent, isDown: Bool) -> Unmanaged<CGEvent>? {
        // Right ⌘ belongs to LeadKey when it is the leader, unless a switcher is already open.
        if LeadKeyLeader.isRightCommandOnly(rawFlags: event.flags.rawValue),
           activeModifiers.withLock({ $0 == nil }),
           LeadKeyLeader.isRightCommand {
            return Unmanaged.passUnretained(event)
        }
        let code = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = Shortcut.Modifiers(event.flags)
        let reverse = flags.contains(.shift)
        let current = bindings.withLock { $0 }

        let trigger: (shortcut: Shortcut, appOnly: Bool)?
        if let next = current.next, next.matches(keyCode: code, modifiers: flags) {
            trigger = (next, false)
        } else if let app = current.appWindows, app.matches(keyCode: code, modifiers: flags) {
            trigger = (app, true)
        } else {
            trigger = nil
        }

        if let trigger {
            if isDown {
                let modifiers = trigger.shortcut.modifiers
                let wasOpen = activeModifiers.withLock { held in
                    if held != nil { return true }
                    held = modifiers
                    return false
                }
                send(wasOpen ? .step(reverse: reverse) : .begin(reverse: reverse, currentAppOnly: trigger.appOnly))
            }
            return nil
        }

        guard activeModifiers.withLock({ $0 != nil }), let command = activeCommand(for: code) else {
            return Unmanaged.passUnretained(event)
        }
        if isDown {
            if case .cancel = command { endSession() }
            send(command)
        }
        return nil
    }

    /// Keys that act on the selection while the switcher is open.
    private func activeCommand(for code: Int64) -> SwitcherCommand? {
        switch code {
        case Shortcut.escapeKeyCode: return .cancel
        case Key.right, Key.down: return .step(reverse: false)
        case Key.left, Key.up: return .step(reverse: true)
        case Key.w: return .closeWindow
        case Key.m: return .minimizeWindow
        case Key.h: return .hideApp
        case Key.q: return .quitApp
        default: return nil
        }
    }
}
