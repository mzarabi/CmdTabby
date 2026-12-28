import ApplicationServices

/// Reading and changing another app's window through Accessibility. Usable from any thread, since
/// these calls wait on the other app.
nonisolated enum AXWindow {
    /// An app that has hung mustn't hang CmdTabby.
    static let timeout: Float = 0.5

    static func attribute(_ name: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    static func element(_ name: String, of element: AXUIElement) -> AXUIElement? {
        guard let value = attribute(name, of: element), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        let result = unsafeDowncast(value, to: AXUIElement.self)
        AXUIElementSetMessagingTimeout(result, timeout)
        return result
    }

    static func isFullScreen(_ window: AXUIElement) -> Bool {
        attribute("AXFullScreen", of: window) as? Bool ?? false
    }

    static func isResizable(_ window: AXUIElement) -> Bool {
        var resizable: DarwinBoolean = false
        AXUIElementIsAttributeSettable(window, kAXSizeAttribute as CFString, &resizable)
        return resizable.boolValue
    }

    static func frame(of window: AXUIElement) -> CGRect? {
        var origin = CGPoint.zero
        var size = CGSize.zero
        guard read(kAXPositionAttribute, of: window, .cgPoint, into: &origin),
            read(kAXSizeAttribute, of: window, .cgSize, into: &size)
        else { return nil }
        return CGRect(origin: origin, size: size)
    }

    static func setPosition(_ position: CGPoint, of window: AXUIElement) {
        var position = position
        guard let value = AXValueCreate(.cgPoint, &position) else { return }
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value)
    }

    static func setSize(_ size: CGSize, of window: AXUIElement) {
        var size = size
        guard let value = AXValueCreate(.cgSize, &size) else { return }
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value)
    }

    /// The element under a point, in Accessibility's coordinates.
    static func element(at point: CGPoint) -> AXUIElement? {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, timeout)
        var found: AXUIElement?
        guard AXUIElementCopyElementAtPosition(system, Float(point.x), Float(point.y), &found) == .success else { return nil }
        return found
    }

    /// The window an element is, or is inside.
    static func window(containing element: AXUIElement) -> AXUIElement? {
        AXUIElementSetMessagingTimeout(element, timeout)
        if attribute(kAXRoleAttribute, of: element) as? String == kAXWindowRole { return element }
        return Self.element(kAXWindowAttribute, of: element)
    }

    static func pid(of element: AXUIElement) -> pid_t? {
        var pid: pid_t = 0
        return AXUIElementGetPid(element, &pid) == .success ? pid : nil
    }

    private static func read<T>(_ name: String, of element: AXUIElement, _ type: AXValueType, into result: inout T) -> Bool {
        guard let value = attribute(name, of: element), CFGetTypeID(value) == AXValueGetTypeID() else { return false }
        return withUnsafeMutablePointer(to: &result) { AXValueGetValue(unsafeDowncast(value, to: AXValue.self), type, $0) }
    }
}
