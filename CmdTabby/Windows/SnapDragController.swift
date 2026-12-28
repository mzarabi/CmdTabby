import AppKit
import ApplicationServices
import Synchronization

final class SnapDragController {
    private let windows: WindowController
    private let tap = MouseTap()
    private let worker = SnapDragWorker()
    private let preview = SnapPreviewWindow()
    private var isOn = false

    init(windows: WindowController) {
        self.windows = windows
        worker.onZone = { [weak self] zone in
            guard let self else { return }
            if let zone { preview.show(zone.frame) } else { preview.hide() }
        }
        worker.onSnap = { [weak self] window, zone in
            guard let self else { return }
            preview.hide()
            windows.snap(window.value, to: zone.frame, action: zone.action)
        }
        tap.onEvent = { [weak self] event, point in self?.handle(event, point) }
    }

    func apply(enabled: Bool) {
        guard enabled != isOn else { return }
        isOn = enabled
        tap.stop()
        worker.reset()
        preview.hide()
        guard enabled else { return }
        if !tap.start() { isOn = false }
    }

    private func handle(_ event: MouseTap.Event, _ point: CGPoint) {
        switch event {
        case .down: worker.down(point, screens: WindowController.visibleScreens() ?? [])
        case .dragged: worker.dragged(point)
        case .up: worker.up()
        }
    }
}

/// An `AXUIElement` handed between threads. Accessibility calls are safe from any thread.
nonisolated struct SendableElement: @unchecked Sendable {
    let value: AXUIElement
}

/// Works out, off the main thread, whether a drag is moving a window and where it is headed, so
/// that a slow app can't hold up the pointer. Only the latest position is kept while it's busy.
nonisolated final class SnapDragWorker: Sendable {
    private static let titleBarHeight: CGFloat = 40

    private struct Drag {
        var window: SendableElement
        var origin: CGPoint
        var screens: [CGRect]
        var moved = false
        var zone: SnapZone.Zone?
    }

    /// Called on the main thread as the zone under the pointer changes.
    nonisolated(unsafe) var onZone: @MainActor (SnapZone.Zone?) -> Void = { _ in }
    /// Called on the main thread when the button is let go over a zone.
    nonisolated(unsafe) var onSnap: @MainActor (SendableElement, SnapZone.Zone) -> Void = { _, _ in }

    private let pending = Mutex<CGPoint?>(nil)
    private let queue = DispatchQueue(label: "dev.zarabi.CmdTabby.snap-drag", qos: .userInteractive)
    /// Only touched on `queue`.
    nonisolated(unsafe) private var drag: Drag?

    func down(_ point: CGPoint, screens: [CGRect]) {
        queue.async { [self] in
            drag = grab(at: point, screens: screens)
        }
    }

    func dragged(_ point: CGPoint) {
        let isIdle = pending.withLock { latest in
            defer { latest = point }
            return latest == nil
        }
        guard isIdle else { return }
        queue.async { [self] in
            guard let point = pending.withLock({ latest in defer { latest = nil }; return latest }) else { return }
            follow(point)
        }
    }

    func up() {
        queue.async { [self] in
            defer { drag = nil }
            guard let drag else { return }
            let window = drag.window
            if let zone = drag.zone {
                DispatchQueue.main.async { MainActor.assumeIsolated { self.onSnap(window, zone) } }
            } else if drag.moved {
                DispatchQueue.main.async { MainActor.assumeIsolated { self.onZone(nil) } }
            }
        }
    }

    func reset() {
        pending.withLock { $0 = nil }
        queue.async { [self] in drag = nil }
    }

    private func follow(_ point: CGPoint) {
        guard var current = drag else { return }
        defer { drag = current }
        if !current.moved {
            guard let frame = AXWindow.frame(of: current.window.value), frame.origin != current.origin else { return }
            current.moved = true
        }
        let zone = SnapZone.zone(at: point, screens: current.screens)
        guard zone != current.zone else { return }
        current.zone = zone
        DispatchQueue.main.async { MainActor.assumeIsolated { self.onZone(zone) } }
    }

    private func grab(at point: CGPoint, screens: [CGRect]) -> Drag? {
        guard let element = AXWindow.element(at: point),
            AXWindow.pid(of: element) != ProcessInfo.processInfo.processIdentifier,
            let window = AXWindow.window(containing: element),
            !AXWindow.isFullScreen(window), AXWindow.isResizable(window),
            let frame = AXWindow.frame(of: window),
            frame.contains(point), point.y - frame.minY <= Self.titleBarHeight
        else { return nil }
        return Drag(window: SendableElement(value: window), origin: frame.origin, screens: screens)
    }
}
