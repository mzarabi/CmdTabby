import AppKit
import ApplicationServices

/// Window actions: raise, close, minimize, hide, quit.
enum Activator {
    @MainActor
    static func raise(_ w: LiveWindow, instantSpaceSwitch: Bool) {
        guard let ax = w.ax, let app = w.app else {
            open(w)
            return
        }
        // Unminimizing or unhiding can change Space by itself, so those go the normal way.
        // The window is made key before the swipe, so the Space lands with it already in front
        // instead of flashing whatever app was last in front there.
        if instantSpaceSwitch, !w.item.isMinimized, !app.isHidden,
           SpaceSwipe.jump(toWindow: w.item.id,
                           prepare: { _ = focusWindow(pid: app.processIdentifier, windowID: w.item.id) },
                           completion: { focus(w, ax: ax, app: app) }) {
            return
        }
        focus(w, ax: ax, app: app)
    }

    private static func focus(_ w: LiveWindow, ax: AXUIElement, app: NSRunningApplication) {
        if w.item.isMinimized {
            AXUIElementSetAttributeValue(ax, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        }
        if app.isHidden { app.unhide() }
        // Focusing by window id brings only this window forward, and with the raise below it also
        // moves to the window's Space. The fallback activates without `.activateAllWindows`:
        // otherwise the app's other windows come forward too and group together in the recent order.
        let focused = focusWindow(pid: app.processIdentifier, windowID: w.item.id)
        AXUIElementPerformAction(ax, kAXRaiseAction as CFString)
        AXUIElementSetAttributeValue(ax, kAXMainAttribute as CFString, kCFBooleanTrue)
        if !focused { app.activate(from: NSRunningApplication.current, options: []) }
        AXUIElementSetAttributeValue(ax, kAXFocusedAttribute as CFString, kCFBooleanTrue)
    }

    /// Brings a window-less app forward, launching it first if it isn't running.
    private static func open(_ w: LiveWindow) {
        if let app = w.app, !app.isTerminated {
            app.unhide()
            app.activate(from: NSRunningApplication.current, options: [.activateAllWindows])
        } else if let url = w.appURL {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    static func close(_ w: LiveWindow) {
        var v: CFTypeRef?
        guard let ax = w.ax,
              AXUIElementCopyAttributeValue(ax, kAXCloseButtonAttribute as CFString, &v) == .success,
              let button = v, CFGetTypeID(button) == AXUIElementGetTypeID() else { return }
        AXUIElementPerformAction(unsafeBitCast(button, to: AXUIElement.self), kAXPressAction as CFString)
    }

    static func minimize(_ w: LiveWindow) {
        guard let ax = w.ax else { return }
        AXUIElementSetAttributeValue(ax, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
    }

    static func hide(_ w: LiveWindow) { w.app?.hide() }

    static func quit(_ w: LiveWindow) { w.app?.terminate() }
}
