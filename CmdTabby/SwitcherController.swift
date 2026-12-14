import AppKit

/// Drives the switch: enumerates windows on begin, shows the panel after a short
/// delay (a quick tap switches with no UI), and raises the selection on commit.
@MainActor
final class SwitcherController {
    private let preferences: Preferences
    private let catalog = WindowCatalog()
    private let panel: SwitcherPanel
    private var windows: [LiveWindow] = []
    private var selection = Selection()
    private var isOpen = false
    private var showTask: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?

    init(preferences: Preferences) {
        self.preferences = preferences
        self.panel = SwitcherPanel(preferences: preferences)
    }

    func handle(_ cmd: SwitcherCommand) {
        switch cmd {
        case let .begin(reverse, currentAppOnly):
            begin(reverse: reverse, currentAppOnly: currentAppOnly)
        case let .step(reverse):
            guard isOpen else { return }
            selection.step(reverse: reverse)
            panel.select(selection.index)
        case .commit:
            commit()
        case .cancel:
            close()
        case .closeWindow:
            act(Activator.close, removeFromList: true)
        case .minimizeWindow:
            act(Activator.minimize, removeFromList: false)
        case .hideApp:
            act(Activator.hide, removeFromList: false)
        case .quitApp:
            act(Activator.quit, removeFromList: false)
        }
    }

    /// Shows the panel for a few seconds with the current windows, so appearance changes can be seen
    /// without pressing the shortcut. Never takes focus.
    func preview() {
        guard !isOpen else { return }
        let found = catalog.snapshot(filter: preferences.windowFilter, pinned: preferences.pinnedApps)
        guard !found.isEmpty else { return }
        windows = found
        selection.start(count: found.count, reverse: false)
        presentPanel()
        previewTask?.cancel()
        previewTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, let self, !self.isOpen else { return }
            self.panel.orderOut(nil)
        }
    }

    private func begin(reverse: Bool, currentAppOnly: Bool) {
        previewTask?.cancel()
        let onlyPID = currentAppOnly ? NSWorkspace.shared.frontmostApplication?.processIdentifier : nil
        windows = catalog.snapshot(onlyPID: onlyPID, filter: preferences.windowFilter,
                                  pinned: preferences.pinnedApps)
        guard !windows.isEmpty else { return }
        selection.start(count: windows.count, reverse: reverse)
        isOpen = true

        showTask?.cancel()
        showTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(self?.preferences.showDelay ?? 0.12))
            guard !Task.isCancelled, let self, self.isOpen else { return }
            self.presentPanel()
        }
    }

    private func presentPanel() {
        var icons: [UInt32: NSImage] = [:]
        for w in windows { icons[w.item.id] = w.icon }
        panel.show(windows: windows.map(\.item), icons: icons, selected: selection.index)
    }

    private func commit() {
        guard isOpen else { return }
        if windows.indices.contains(selection.index) {
            let target = windows[selection.index]
            Activator.raise(target)
            if !target.item.isPlaceholder { catalog.didActivate(target.item.id) }
        }
        close()
    }

    private func close() {
        isOpen = false
        showTask?.cancel()
        panel.orderOut(nil)
    }

    private func act(_ action: (LiveWindow) -> Void, removeFromList: Bool) {
        guard isOpen, windows.indices.contains(selection.index) else { return }
        let target = windows[selection.index]
        action(target)
        if removeFromList && !target.item.isPlaceholder {
            windows.remove(at: selection.index)
            selection.removeCurrent()
            if windows.isEmpty { close(); return }
        }
        presentPanel() // act key may arrive before the delay; show so the user sees the result
    }
}
