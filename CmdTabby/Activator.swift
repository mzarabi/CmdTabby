import AppKit
import ApplicationServices

/// Window actions: raise, close, minimize, hide, quit.
enum Activator {
    static func raise(_ w: LiveWindow) {
        if w.item.isMinimized {
            AXUIElementSetAttributeValue(w.ax, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        }
        w.app.activate(from: NSRunningApplication.current, options: [.activateAllWindows])
        AXUIElementPerformAction(w.ax, kAXRaiseAction as CFString)
        AXUIElementSetAttributeValue(w.ax, kAXMainAttribute as CFString, kCFBooleanTrue)
        AXUIElementSetAttributeValue(w.ax, kAXFocusedAttribute as CFString, kCFBooleanTrue)
    }

    static func close(_ w: LiveWindow) {
        var v: CFTypeRef?
        guard AXUIElementCopyAttributeValue(w.ax, kAXCloseButtonAttribute as CFString, &v) == .success,
              let button = v, CFGetTypeID(button) == AXUIElementGetTypeID() else { return }
        AXUIElementPerformAction(unsafeBitCast(button, to: AXUIElement.self), kAXPressAction as CFString)
    }

    static func minimize(_ w: LiveWindow) {
        AXUIElementSetAttributeValue(w.ax, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
    }

    static func hide(_ w: LiveWindow) { w.app.hide() }

    static func quit(_ w: LiveWindow) { w.app.terminate() }
}
