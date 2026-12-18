import ApplicationServices
import Foundation

/// Maps an Accessibility window element to its CGWindowID.
@_silgen_name("_AXUIElementGetWindow")
private func _AXUIElementGetWindow(_ element: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>) -> AXError

func windowID(of element: AXUIElement) -> CGWindowID? {
    var id: CGWindowID = 0
    guard _AXUIElementGetWindow(element, &id) == .success, id != 0 else { return nil }
    return id
}

// MARK: Spaces

// The calls below are looked up at runtime. If a macOS update removes one, its function returns
// nothing and CmdTabby falls back to the current Space only.

private func privateSymbol<T>(_ name: String, as type: T.Type) -> T? {
    _ = skyLight
    guard let pointer = dlsym(UnsafeMutableRawPointer(bitPattern: -2), name) else { return nil } // RTLD_DEFAULT
    return unsafeBitCast(pointer, to: T.self)
}

private let skyLight = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)

private typealias MainConnectionFn = @convention(c) () -> Int32
private typealias SpacesForWindowsFn = @convention(c) (Int32, Int32, CFArray) -> Unmanaged<CFArray>?
private typealias DisplaySpacesFn = @convention(c) (Int32) -> Unmanaged<CFArray>?
private typealias ActiveSpaceFn = @convention(c) (Int32) -> UInt64
private typealias RemoteElementFn = @convention(c) (CFData) -> Unmanaged<AXUIElement>?
private typealias ProcessForPIDFn = @convention(c) (pid_t, UnsafeMutablePointer<ProcessSerialNumber>) -> OSStatus
private typealias SetFrontProcessFn = @convention(c) (UnsafeMutablePointer<ProcessSerialNumber>, CGWindowID, UInt32) -> CGError
private typealias PostEventRecordFn = @convention(c) (UnsafeMutablePointer<ProcessSerialNumber>, UnsafeMutablePointer<UInt8>) -> CGError

private let mainConnection = privateSymbol("CGSMainConnectionID", as: MainConnectionFn.self)
private let spacesForWindows = privateSymbol("CGSCopySpacesForWindows", as: SpacesForWindowsFn.self)
private let copyDisplaySpaces = privateSymbol("CGSCopyManagedDisplaySpaces", as: DisplaySpacesFn.self)
private let getActiveSpace = privateSymbol("CGSGetActiveSpace", as: ActiveSpaceFn.self)
private let remoteElement = privateSymbol("_AXUIElementCreateWithRemoteToken", as: RemoteElementFn.self)
private let processForPID = privateSymbol("GetProcessForPID", as: ProcessForPIDFn.self)
private let setFrontProcess = privateSymbol("_SLPSSetFrontProcessWithOptions", as: SetFrontProcessFn.self)
private let postEventRecord = privateSymbol("SLPSPostEventRecordTo", as: PostEventRecordFn.self)

/// The Spaces a window belongs to. Empty for windows that aren't placed anywhere, such as
/// background tabs and ordered-out helper windows.
func spaces(of id: CGWindowID) -> Set<UInt64> {
    guard let mainConnection, let spacesForWindows,
          let found = spacesForWindows(mainConnection(), 7, [NSNumber(value: id)] as CFArray)?
              .takeRetainedValue() as? [NSNumber] else { return [] }
    return Set(found.map(\.uint64Value))
}

/// The Space showing on each display right now.
func visibleSpaces() -> Set<UInt64> {
    guard let mainConnection, let copyDisplaySpaces,
          let displays = copyDisplaySpaces(mainConnection())?.takeRetainedValue() as? [[String: Any]] else { return [] }
    return Set(displays.compactMap { ($0["Current Space"] as? [String: Any])?["id64"] as? UInt64 })
}

/// The Space with keyboard focus, or nil if it can't be read.
func activeSpace() -> UInt64? {
    guard let mainConnection, let getActiveSpace else { return nil }
    let space = getActiveSpace(mainConnection())
    return space == 0 ? nil : space
}

/// Builds an element from an app's internal element number. Unlike `kAXWindowsAttribute`, this
/// reaches windows on other Spaces; the caller has to probe numbers and check what comes back.
func axElement(pid: pid_t, elementID: UInt64) -> AXUIElement? {
    guard let remoteElement else { return nil }
    var token = Data(count: 20)
    token.withUnsafeMutableBytes {
        $0.storeBytes(of: pid, toByteOffset: 0, as: Int32.self)
        $0.storeBytes(of: Int32(0x636f_636f), toByteOffset: 8, as: Int32.self)
        $0.storeBytes(of: elementID, toByteOffset: 12, as: UInt64.self)
    }
    return remoteElement(token as CFData)?.takeRetainedValue()
}

/// Makes the app frontmost with this one window as its key window. Follow with `kAXRaiseAction`,
/// which is what moves to the window's Space. Returns false if the calls aren't available.
func focusWindow(pid: pid_t, windowID id: CGWindowID) -> Bool {
    guard let processForPID, let setFrontProcess, let postEventRecord else { return false }
    var psn = ProcessSerialNumber()
    let userGenerated: UInt32 = 0x200
    guard processForPID(pid, &psn) == noErr, setFrontProcess(&psn, id, userGenerated) == .success else { return false }
    // SkyLight can read past the record's declared 0xf8 bytes, so the buffer is larger.
    var event = [UInt8](repeating: 0, count: 0x100)
    event[0x04] = 0xf8
    event[0x3a] = 0x10
    withUnsafeBytes(of: id) { event.replaceSubrange(0x3c..<0x40, with: $0) }
    // The click location, far outside the window so it hits nothing. It must be a real number: some apps crash on NaN.
    withUnsafeBytes(of: CGPoint(x: 300_000, y: 300_000)) {
        event.replaceSubrange(0x10..<0x20, with: $0)
        event.replaceSubrange(0x20..<0x30, with: $0)
    }
    for kind: UInt8 in [0x01, 0x02] {
        event[0x08] = kind
        _ = postEventRecord(&psn, &event)
    }
    return true
}
