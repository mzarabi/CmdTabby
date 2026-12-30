import AppKit
import ApplicationServices

/// A window plus the live Accessibility handle used to act on it. A placeholder (an app listed
/// although it has no windows) has no `ax`, and no `app` if it isn't running.
struct LiveWindow {
    let item: WindowItem
    let ax: AXUIElement?
    let app: NSRunningApplication?
    /// Where to launch a placeholder from when the app isn't running.
    let appURL: URL?
    let icon: NSImage?

    func with(item: WindowItem) -> LiveWindow {
        LiveWindow(item: item, ax: ax, app: app, appURL: appURL, icon: icon)
    }
}

/// The windows to show and where the focused one sits, so the selection can start one past it.
struct WindowSnapshot {
    var windows: [LiveWindow] = []
    /// Nil when no listed window is on screen.
    var focusedIndex: Int? = 0
}

@MainActor
final class WindowCatalog {
    private(set) var mru: MRUList
    private let store: MRUStore
    private let discovery = WindowDiscovery()
    private var observers: [NSObjectProtocol] = []

    init(store: MRUStore = MRUStore()) {
        self.store = store
        mru = MRUList(ids: store.load())
        discovery.refresh()

        let center = NSWorkspace.shared.notificationCenter
        let names = [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didActivateApplicationNotification,
                     NSWorkspace.didLaunchApplicationNotification]
        observers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.focusMayHaveChanged() }
            }
        }
    }

    /// Records focus changes made with the mouse or trackpad, which the recent order needs once
    /// windows are spread over Spaces, and picks up any new windows.
    private func focusMayHaveChanged() {
        discovery.refresh()
        // The focused window settles a moment after the notification.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, let id = self.focusedWindowID() else { return }
                self.mru.bump(id)
            }
        }
    }

    private func focusedWindowID() -> UInt32? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let axApp = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(axApp, 0.25)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(axApp, kAXFocusedWindowAttribute as CFString, &value) == .success,
              let window = value, CFGetTypeID(window) == AXUIElementGetTypeID() else { return nil }
        let element = unsafeBitCast(window, to: AXUIElement.self)
        guard WindowDiscovery.isSwitchable(element) else { return nil }
        return windowID(of: element)
    }

    /// Enumerates all standard windows (one entry per window, not per app), on all Spaces.
    func snapshot(onlyPID: pid_t? = nil, filter: WindowFilter = WindowFilter(), pinned: [String] = [],
                  order: SortOrder = .recent) -> WindowSnapshot {
        var result: [LiveWindow] = []
        var launchDates: [Int32: Date] = [:]
        let placed = WindowDiscovery.placedWindows()
        let visible = visibleSpaces()
        let active = activeSpace()
        var hasUnknownWindows = false
        var windowless: [String] = []

        // CmdTabby is included too: it's only `.regular` with a window to list while Settings is open.
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            if let onlyPID, app.processIdentifier != onlyPID { continue }

            if let launched = app.launchDate { launchDates[app.processIdentifier] = launched }
            guard let found = windows(of: app, placed: placed, visible: visible, active: active) else { continue }
            hasUnknownWindows = hasUnknownWindows || found.hasUnknown
            if found.windows.isEmpty, filter.includeHiddenApps || !app.isHidden, let id = app.bundleIdentifier {
                windowless.append(id)
            }

            for (id, win, space) in found.windows {
                let item = WindowItem(
                    id: id,
                    pid: app.processIdentifier,
                    appName: app.localizedName ?? "App",
                    title: string(win, kAXTitleAttribute) ?? "",
                    isMinimized: bool(win, kAXMinimizedAttribute) ?? false,
                    isAppHidden: app.isHidden,
                    bundleID: app.bundleIdentifier,
                    space: space
                )
                guard filter.accepts(item) else { continue }
                result.append(LiveWindow(item: item, ax: win, app: app, appURL: nil,
                                         icon: icon(of: app)))
            }
        }

        if hasUnknownWindows { discovery.refresh() }

        let zOrder = onScreenZOrder()
        let ordered = mru.order(items: result.map(\.item), zOrder: zOrder)
        let byID = Dictionary(result.map { ($0.item.id, $0) }, uniquingKeysWith: { a, _ in a })
        let all = ordered.compactMap { byID[$0.id] }
        if onlyPID == nil { mru.replace(with: all.map(\.item.id)) }
        // Only after recording the order, so a narrow scope doesn't erase other Spaces' history.
        let live = all.filter { filter.acceptsSpace($0.item) }

        let combined = onlyPID == nil ? live + placeholders(for: filter.entriesWithoutWindows(running: windowless),
                                                              existing: live) : live
        let byItem = Dictionary(combined.map { ($0.item.id, $0) }, uniquingKeysWith: { a, _ in a })
        let sorted = WindowSorting.apply(combined.map(\.item), order: order, launchDates: launchDates,
                                         dockBundleIDs: order == .dockOrder ? Self.dockBundleIDs() : [])
        let final = PinOrdering.apply(sorted, pinned: pinned).compactMap { byItem[$0.id] }

        // Recent order starts on the previous window (index 1), whatever is pinned. Other orders
        // start one past the focused window, wherever the sort put it.
        let onScreen = Set(zOrder)
        var focusedIndex: Int? = live.contains { onScreen.contains($0.item.id) } ? 0 : nil
        if focusedIndex != nil, order != .recent, let front = live.first {
            focusedIndex = final.firstIndex { $0.item.id == front.item.id } ?? 0
        }
        return WindowSnapshot(windows: final, focusedIndex: focusedIndex)
    }

    /// The app's switchable windows on every Space, and whether it has windows with no handle yet.
    /// Nil if the app didn't answer.
    private func windows(of app: NSRunningApplication, placed: [pid_t: [UInt32: Set<UInt64>]],
                         visible: Set<UInt64>, active: UInt64?)
    -> (windows: [(id: UInt32, ax: AXUIElement, space: WindowSpace)], hasUnknown: Bool)? {
        let axApp = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(axApp, 0.25)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(axApp, kAXWindowsAttribute as CFString, &value) == .success,
              let listed = value as? [AXUIElement] else { return nil }

        let spacesByID = placed[app.processIdentifier] ?? [:]
        // Some apps list windows from other Spaces here too, so ask where each window is.
        var windows: [(id: UInt32, ax: AXUIElement, space: WindowSpace)] = listed.compactMap { win in
            guard WindowDiscovery.isSwitchable(win), let id = windowID(of: win) else { return nil }
            return (id, win, WindowSpace.of(spacesByID[id] ?? [], visible: visible, active: active))
        }
        discovery.remember(windows.map { ($0.id, $0.ax) })
        let listedIDs = Set(windows.map(\.id))
        var hasUnknown = false
        for (id, spaces) in spacesByID where !listedIDs.contains(id) && spaces.isDisjoint(with: visible) {
            if let win = discovery.element(for: id) {
                if WindowDiscovery.isSwitchable(win) { windows.append((id, win, .other)) }
            } else {
                hasUnknown = true
            }
        }
        return (windows, hasUnknown)
    }

    /// Bundle IDs of the apps pinned in the Dock, left to right.
    private static func dockBundleIDs() -> [String] {
        let apps = UserDefaults(suiteName: "com.apple.dock")?.array(forKey: "persistent-apps") as? [[String: Any]] ?? []
        return apps.compactMap { ($0["tile-data"] as? [String: Any])?["bundle-identifier"] as? String }
    }

    private func placeholders(for bundleIDs: [String], existing: [LiveWindow]) -> [LiveWindow] {
        let withWindows = Set(existing.compactMap(\.item.bundleID))
        var nextID = UInt32.max
        var result: [LiveWindow] = []
        for bundleID in bundleIDs where !withWindows.contains(bundleID) {
            let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first
            let url = running?.bundleURL ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
            guard running != nil || url != nil else { continue }
            let name = running?.localizedName ?? url.map { FileManager.default.displayName(atPath: $0.path) } ?? bundleID
            let item = WindowItem(
                id: nextID, pid: running?.processIdentifier ?? 0, appName: name.replacingOccurrences(of: ".app", with: ""),
                title: "", isMinimized: false, isAppHidden: running?.isHidden ?? false,
                bundleID: bundleID, isPlaceholder: true
            )
            let icon = running.flatMap(icon(of:)) ?? RexIcon.image(bundleID: bundleID, appURL: url)
                ?? url.map { NSWorkspace.shared.icon(forFile: $0.path) }
            result.append(LiveWindow(item: item, ax: nil, app: running, appURL: url, icon: icon))
            nextID -= 1
        }
        return result
    }

    private func icon(of app: NSRunningApplication) -> NSImage? {
        RexIcon.image(bundleID: app.bundleIdentifier, appURL: app.bundleURL) ?? app.icon
    }

    func didActivate(_ id: UInt32) {
        mru.bump(id)
        store.save(mru.ids)
    }

    // MARK: helpers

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
