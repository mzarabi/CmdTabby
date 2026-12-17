import AppKit
import ApplicationServices

/// Finds Accessibility handles for windows on other Spaces, which `kAXWindowsAttribute` leaves out,
/// and keeps them so opening the switcher only has to read a cache. Searching happens off the main thread.
final class WindowDiscovery: @unchecked Sendable {
    private let lock = NSLock()
    private var elements: [UInt32: AXUIElement] = [:]
    /// Windows a search couldn't find a handle for (usually helper windows), and when it gave up.
    private var failures: [UInt32: Date] = [:]
    private var isRefreshing = false
    private var needsAnotherPass = false
    private let queue = DispatchQueue(label: "dev.zarabi.CmdTabby.discovery", qos: .userInitiated)

    private static let retryAfter: TimeInterval = 30
    private static let probeBudget: TimeInterval = 0.25
    private static let probeLimit: UInt64 = 20_000

    static func isSwitchable(_ win: AXUIElement) -> Bool {
        guard string(win, kAXRoleAttribute) == kAXWindowRole else { return false }
        let sub = string(win, kAXSubroleAttribute)
        return sub == kAXStandardWindowSubrole || sub == kAXDialogSubrole
    }

    /// Normal-layer windows that belong to at least one Space, with their Spaces, by owning process.
    static func placedWindows() -> [pid_t: [UInt32: Set<UInt64>]] {
        let opts: CGWindowListOption = [.optionAll, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(opts, kCGNullWindowID) as? [[String: Any]] else { return [:] }
        var result: [pid_t: [UInt32: Set<UInt64>]] = [:]
        for info in list {
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  let id = info[kCGWindowNumber as String] as? UInt32,
                  let pid = info[kCGWindowOwnerPID as String] as? pid_t else { continue }
            let found = spaces(of: id)
            if !found.isEmpty { result[pid, default: [:]][id] = found }
        }
        return result
    }

    func element(for id: UInt32) -> AXUIElement? {
        lock.withLock { elements[id] }
    }

    func remember(_ windows: [(UInt32, AXUIElement)]) {
        lock.withLock {
            for (id, element) in windows {
                elements[id] = element
                failures[id] = nil
            }
        }
    }

    /// Looks for handles to any windows not known yet. A call during a search queues one more pass.
    func refresh() {
        let start = lock.withLock {
            if isRefreshing {
                needsAnotherPass = true
                return false
            }
            isRefreshing = true
            return true
        }
        guard start else { return }
        queue.async { [self] in
            var again = true
            while again {
                search()
                again = lock.withLock {
                    let again = needsAnotherPass
                    needsAnotherPass = false
                    isRefreshing = again
                    return again
                }
            }
        }
    }

    private func search() {
        guard AXIsProcessTrusted() else { return }
        let placed = Self.placedWindows()
        let existing = Set(placed.values.flatMap(\.keys))
        let now = Date()
        let known = lock.withLock {
            elements = elements.filter { existing.contains($0.key) }
            failures = failures.filter { existing.contains($0.key) && now.timeIntervalSince($0.value) < Self.retryAfter }
            return Set(elements.keys).union(failures.keys)
        }

        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            let pid = app.processIdentifier
            var wanted = Set((placed[pid] ?? [:]).keys).subtracting(known)
            guard !wanted.isEmpty else { continue }
            let found = Self.find(&wanted, pid: pid)
            remember(found)
            let gaveUp = wanted
            lock.withLock {
                for id in gaveUp { failures[id] = now }
            }
        }
    }

    /// Returns handles for as many of `wanted` as can be found, removing those from the set.
    private static func find(_ wanted: inout Set<UInt32>, pid: pid_t) -> [(UInt32, AXUIElement)] {
        var found: [(UInt32, AXUIElement)] = []
        func take(_ element: AXUIElement) {
            AXUIElementSetMessagingTimeout(element, 0.25)
            guard let id = windowID(of: element), wanted.contains(id), isSwitchable(element) else { return }
            wanted.remove(id)
            found.append((id, element))
        }

        // The cheap ways first. The main and focused window are returned even from another Space.
        let axApp = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(axApp, 0.25)
        for attribute in [kAXWindowsAttribute, kAXMainWindowAttribute, kAXFocusedWindowAttribute] {
            var value: CFTypeRef?
            guard AXUIElementCopyAttributeValue(axApp, attribute as CFString, &value) == .success, let value else { continue }
            if let list = value as? [AXUIElement] {
                list.forEach(take)
            } else if CFGetTypeID(value) == AXUIElementGetTypeID() {
                take(unsafeBitCast(value, to: AXUIElement.self))
            }
        }

        let deadline = Date() + probeBudget
        for number in 0..<probeLimit {
            if wanted.isEmpty || Date() > deadline { break }
            guard let element = axElement(pid: pid, elementID: number) else { continue }
            // Most numbers are dead or aren't windows; this is the cheapest way to rule them out.
            guard string(element, kAXSubroleAttribute) != nil else { continue }
            take(element)
        }
        return found
    }
}
