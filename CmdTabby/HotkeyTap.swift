import AppKit
import CoreGraphics

enum SwitcherCommand {
    case begin(reverse: Bool, currentAppOnly: Bool)
    case step(reverse: Bool)
    case commit
    case cancel
    case closeWindow, minimizeWindow, hideApp, quitApp
}

/// CGEvent tap on its own thread. It swallows ⌘Tab / ⌘` (and the keys that act on the
/// selection while the switcher is open) so the system switcher never appears, and turns
/// them into `SwitcherCommand`s delivered on the main queue.
final class HotkeyTap: @unchecked Sendable {
    private enum Key {
        static let tab: Int64 = 48, grave: Int64 = 50, escape: Int64 = 53
        static let left: Int64 = 123, right: Int64 = 124, down: Int64 = 125, up: Int64 = 126
        static let w: Int64 = 13, m: Int64 = 46, h: Int64 = 4, q: Int64 = 12
    }

    private let handler: @MainActor (SwitcherCommand) -> Void
    private var tap: CFMachPort?
    private var thread: Thread?
    /// Only touched on the tap thread.
    private var active = false

    init(handler: @escaping @MainActor (SwitcherCommand) -> Void) {
        self.handler = handler
    }

    var isRunning: Bool { tap != nil }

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

        let t = Thread { [port] in
            let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: port, enable: true)
            CFRunLoopRun()
        }
        t.name = "CmdTabby.HotkeyTap"
        t.qualityOfService = .userInteractive
        t.start()
        thread = t
    }

    private func send(_ cmd: SwitcherCommand) {
        let h = handler
        DispatchQueue.main.async { MainActor.assumeIsolated { h(cmd) } }
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)

        case .flagsChanged:
            if active, !event.flags.contains(.maskCommand) {
                active = false
                send(.commit)
            }
            return Unmanaged.passUnretained(event)

        case .keyDown, .keyUp:
            return handleKey(event: event, isDown: type == .keyDown)

        default:
            return Unmanaged.passUnretained(event)
        }
    }

    private func handleKey(event: CGEvent, isDown: Bool) -> Unmanaged<CGEvent>? {
        let code = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = event.flags
        let cmd = flags.contains(.maskCommand)
        let others = flags.intersection([.maskControl, .maskAlternate])
        let shift = flags.contains(.maskShift)

        if cmd, others.isEmpty, code == Key.tab || code == Key.grave {
            if isDown {
                if active {
                    send(.step(reverse: shift))
                } else {
                    active = true
                    send(.begin(reverse: shift, currentAppOnly: code == Key.grave))
                }
            }
            return nil
        }

        guard active else { return Unmanaged.passUnretained(event) }
        guard let command = activeCommand(for: code) else { return Unmanaged.passUnretained(event) }
        if isDown {
            if case .cancel = command { active = false }
            send(command)
        }
        return nil
    }

    /// Keys that act on the selection while the switcher is open.
    private func activeCommand(for code: Int64) -> SwitcherCommand? {
        switch code {
        case Key.escape: return .cancel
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
