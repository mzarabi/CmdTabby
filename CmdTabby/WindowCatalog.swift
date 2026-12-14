import AppKit
import ApplicationServices

/// A window plus the live Accessibility handle used to act on it. A placeholder (an app that is
/// set to always show but has no windows) has no `ax`, and no `app` if it isn't running.
struct LiveWindow {
    let item: WindowItem
    let ax: AXUIElement?
    let app: NSRunningApplication?
    /// Where to launch a placeholder from when the app isn't running.
    let appURL: URL?
    let icon: NSImage?
}

@MainActor
final class WindowCatalog {
    private(set) var mru = MRUList()

    /// Enumerates all standard windows (one entry per window, not per app) on the current Space.
    func snapshot(onlyPID: pid_t? = nil, filter: WindowFilter = WindowFilter(), pinned: [String] = []) -> [LiveWindow] {
        var result: [LiveWindow] = []
        let myPID = ProcessInfo.processInfo.processIdentifier

        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            if app.processIdentifier == myPID { continue }
            if let onlyPID, app.processIdentifier != onlyPID { continue }

            let axApp = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetMessagingTimeout(axApp, 0.25)
            var value: CFTypeRef?
            guard AXUIElementCopyAttributeValue(axApp, kAXWindowsAttribute as CFString, &value) == .success,
                  let windows = value as? [AXUIElement] else { continue }

            for win in windows {
                guard isSwitchable(win), let id = windowID(of: win) else { continue }
                let item = WindowItem(
                    id: id,
                    pid: app.processIdentifier,
                    appName: app.localizedName ?? "App",
                    title: string(win, kAXTitleAttribute) ?? "",
                    isMinimized: bool(win, kAXMinimizedAttribute) ?? false,
                    isAppHidden: app.isHidden,
                    bundleID: app.bundleIdentifier
                )
                guard filter.accepts(item) else { continue }
                result.append(LiveWindow(item: item, ax: win, app: app, appURL: nil, icon: app.icon))
            }
        }

        let ordered = mru.order(items: result.map(\.item), zOrder: onScreenZOrder())
        let byID = Dictionary(result.map { ($0.item.id, $0) }, uniquingKeysWith: { a, _ in a })
        let live = ordered.compactMap { byID[$0.id] }
        if onlyPID == nil { mru.replace(with: live.map(\.item.id)) }

        let combined = onlyPID == nil ? live + placeholders(for: filter, existing: live) : live
        let byItem = Dictionary(combined.map { ($0.item.id, $0) }, uniquingKeysWith: { a, _ in a })
        return PinOrdering.apply(combined.map(\.item), pinned: pinned).compactMap { byItem[$0.id] }
    }

    /// One entry for each "always show" app that has no windows right now.
    private func placeholders(for filter: WindowFilter, existing: [LiveWindow]) -> [LiveWindow] {
        let withWindows = Set(existing.compactMap(\.item.bundleID))
        var nextID = UInt32.max
        var result: [LiveWindow] = []
        for bundleID in filter.alwaysShown where !withWindows.contains(bundleID) {
            let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first
            let url = running?.bundleURL ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
            guard running != nil || url != nil else { continue } // no longer installed
            let name = running?.localizedName ?? url.map { FileManager.default.displayName(atPath: $0.path) } ?? bundleID
            let item = WindowItem(
                id: nextID, pid: running?.processIdentifier ?? 0, appName: name.replacingOccurrences(of: ".app", with: ""),
                title: "", isMinimized: false, isAppHidden: running?.isHidden ?? false,
                bundleID: bundleID, isPlaceholder: true
            )
            let icon = running?.icon ?? url.map { NSWorkspace.shared.icon(forFile: $0.path) }
            result.append(LiveWindow(item: item, ax: nil, app: running, appURL: url, icon: icon))
            nextID -= 1
        }
        return result
    }

    func didActivate(_ id: UInt32) { mru.bump(id) }

    // MARK: helpers

    private func isSwitchable(_ win: AXUIElement) -> Bool {
        guard string(win, kAXRoleAttribute) == kAXWindowRole else { return false }
        let sub = string(win, kAXSubroleAttribute)
        return sub == kAXStandardWindowSubrole || sub == kAXDialogSubrole
    }

    /// CGWindowIDs of normal-layer on-screen windows, front to back.
    private func onScreenZOrder() -> [UInt32] {
        let opts: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(opts, kCGNullWindowID) as? [[String: Any]] else { return [] }
        return list.compactMap { info in
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  let n = info[kCGWindowNumber as String] as? UInt32 else { return nil }
            return n
        }
    }
}

func string(_ el: AXUIElement, _ attr: String) -> String? {
    var v: CFTypeRef?
    guard AXUIElementCopyAttributeValue(el, attr as CFString, &v) == .success else { return nil }
    return v as? String
}

func bool(_ el: AXUIElement, _ attr: String) -> Bool? {
    var v: CFTypeRef?
    guard AXUIElementCopyAttributeValue(el, attr as CFString, &v) == .success else { return nil }
    return (v as? Bool) ?? (v as? NSNumber)?.boolValue
}
