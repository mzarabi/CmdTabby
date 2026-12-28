import AppKit
import ApplicationServices

/// Moves and resizes the frontmost app's focused window. Needs Accessibility.
final class WindowController {
    private var last: (window: AXUIElement, placement: WindowGeometry.Placement)?

    func perform(_ action: WindowAction, repeats: RepeatAction) {
        guard let app = NSWorkspace.shared.frontmostApplication,
            app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
            let window = focusedWindow(of: app.processIdentifier)
        else { return }

        if action == .fullScreen {
            let value: CFBoolean = AXWindow.isFullScreen(window) ? kCFBooleanFalse : kCFBooleanTrue
            AXUIElementSetAttributeValue(window, "AXFullScreen" as CFString, value)
            return
        }

        guard !AXWindow.isFullScreen(window),
            let frame = AXWindow.frame(of: window),
            let screens = Self.visibleScreens()
        else { return }

        let previous = last.flatMap { CFEqual($0.window, window) ? $0.placement : nil }
        let hop = repeats == .nextDisplay && WindowGeometry.isRepeat(action, window: frame, of: previous)
            ? WindowGeometry.hop(action, window: frame, screens: screens) : nil
        let step = WindowGeometry.step(for: action, window: frame, after: previous, repeats: repeats)
        guard let target = hop?.target
            ?? WindowGeometry.target(action, window: frame, screens: screens, step: step, repeats: repeats)
        else { return }

        let fixedSizeOK = [.center, .previousDisplay, .nextDisplay].contains(action)
        guard let placed = place(target, allowsFixedSize: fixedSizeOK, on: window, screens: screens) else { return }
        last = (window, .init(action: hop?.action ?? action, step: step, frame: placed))
    }

    func snap(_ window: AXUIElement, to target: CGRect, action: WindowAction?) {
        guard let screens = Self.visibleScreens(),
            let placed = place(target, allowsFixedSize: false, on: window, screens: screens)
        else { return }
        last = action.map { (window, .init(action: $0, step: 0, frame: placed)) }
    }

    /// Where the window ended up, or `nil` if it can't be placed.
    private func place(
        _ target: CGRect, allowsFixedSize: Bool, on window: AXUIElement, screens: [CGRect]
    ) -> CGRect? {
        let resizable = AXWindow.isResizable(window)
        // A fixed-size window can still be centered or sent to another display.
        guard resizable || allowsFixedSize else { return nil }

        AXWindow.setPosition(target.origin, of: window)
        if resizable {
            AXWindow.setSize(target.size, of: window)
            // The first move may have been held back by the old size.
            AXWindow.setPosition(target.origin, of: window)
        }

        // Apps with a minimum size can end up hanging off the screen.
        guard let result = AXWindow.frame(of: window) else { return nil }
        let screen = screens[WindowGeometry.screenIndex(of: target, in: screens)]
        let nudged = WindowGeometry.nudged(result, into: screen)
        if nudged.origin != result.origin { AXWindow.setPosition(nudged.origin, of: window) }
        return AXWindow.frame(of: window)
    }

    /// The screens' visible frames, in Accessibility's coordinates.
    static func visibleScreens() -> [CGRect]? {
        guard let primary = NSScreen.screens.first else { return nil }
        return NSScreen.screens.map { WindowGeometry.flipped($0.visibleFrame, primaryHeight: primary.frame.height) }
    }

    private func focusedWindow(of pid: pid_t) -> AXUIElement? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, AXWindow.timeout)
        return AXWindow.element(kAXFocusedWindowAttribute, of: app)
    }
}
