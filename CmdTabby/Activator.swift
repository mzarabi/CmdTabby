import AppKit
import ApplicationServices

/// Window actions: raise, close, minimize, hide, quit.
enum Activator {
    static func raise(_ w: LiveWindow) {
        guard let ax = w.ax, let app = w.app else {
            open(w)
            return
        }
        if w.item.isMinimized {
            AXUIElementSetAttributeValue(ax, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        }
        // Make it the main window first, and activate without `.activateAllWindows`: otherwise the
        // app's other windows come forward too and end up grouped together in the recent order.
        AXUIElementPerformAction(ax, kAXRaiseAction as CFString)
        AXUIElementSetAttributeValue(ax, kAXMainAttribute as CFString, kCFBooleanTrue)
        app.activate(from: NSRunningApplication.current, options: [])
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
