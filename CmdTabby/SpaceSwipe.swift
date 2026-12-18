import AppKit

/// Jumps to a window's Space without the slide animation.
@MainActor
enum SpaceSwipe {
    private static var inFlight: Task<Void, Never>?

    /// Runs `prepare`, then starts moving to the window's Space and calls `completion` once there,
    /// or once it's clear the swipe didn't take. Returns false, without calling either, if this
    /// window needs no jump or can't be jumped to. A jump still running is cancelled and its
    /// completion never runs.
    static func jump(toWindow id: CGWindowID, prepare: () -> Void,
                     completion: @escaping @MainActor () -> Void) -> Bool {
        if let running = inFlight {
            // Another switch came in mid-jump. Let that one go the normal way.
            running.cancel()
            inFlight = nil
            return false
        }
        let displays = displaySpaces()
        let target = spaces(of: id)
        guard let active = activeSpace(),
              let steps = SpaceSteps.between(active: active, target: target, displays: displays),
              let destination = target.first,
              swipeWouldMove(active, displays: displays) else { return false }

        prepare()
        inFlight = Task { @MainActor in
            await move(to: destination, maxSteps: abs(steps))
            guard !Task.isCancelled else { return }
            inFlight = nil
            completion()
        }
        return true
    }

    /// One Space at a time, each step worked out from where we actually are and only taken once the
    /// previous one has landed, so a slow or dropped swipe can't carry us past the last Space.
    private static func move(to destination: UInt64, maxSteps: Int) async {
        for _ in 0..<maxSteps {
            guard !Task.isCancelled, let from = activeSpace(),
                  let steps = SpaceSteps.between(active: from, target: [destination], displays: displaySpaces()),
                  DockSwipe.step(right: steps > 0) else { return }
            let deadline = ContinuousClock.now + .milliseconds(500)
            while activeSpace() == from {
                guard ContinuousClock.now < deadline,
                      (try? await Task.sleep(for: .milliseconds(10))) != nil else { return }
            }
        }
    }

    /// The Dock applies a swipe to the display under the pointer, so with several displays the
    /// pointer has to be on the one we mean to move.
    private static func swipeWouldMove(_ active: UInt64, displays: [DisplaySpaces]) -> Bool {
        guard displays.count > 1 else { return true }
        guard let point = CGEvent(source: nil)?.location else { return false }
        var display: CGDirectDisplayID = 0
        var count: UInt32 = 0
        guard CGGetDisplaysWithPoint(point, 1, &display, &count) == .success, count > 0,
              let uuid = CGDisplayCreateUUIDFromDisplayID(display)?.takeRetainedValue(),
              let identifier = CFUUIDCreateString(nil, uuid) as String? else { return false }
        return displays.first { $0.identifier == identifier }?.spaces.contains(active) ?? false
    }
}
