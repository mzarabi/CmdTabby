import Foundation

/// How the open switcher's list changes after an action on the selected window, so the panel
/// never shows state the user has just changed.
public enum WindowEdits {
    public static func minimized(_ items: [WindowItem], id: UInt32) -> [WindowItem] {
        items.map { $0.id == id ? $0.updating(isMinimized: true) : $0 }
    }

    public static func hidden(_ items: [WindowItem], pid: Int32) -> [WindowItem] {
        items.map { $0.pid == pid && !$0.isPlaceholder ? $0.updating(isAppHidden: true) : $0 }
    }

    /// Drops the quit app's windows. `selected` becomes the index the same position holds after the
    /// removal, so the selection lands on whatever slid into place.
    public static func quit(_ items: [WindowItem], pid: Int32, selected: Int) -> (items: [WindowItem], selected: Int) {
        var kept: [WindowItem] = []
        var removedBefore = 0
        for (i, item) in items.enumerated() {
            if item.pid == pid && !item.isPlaceholder {
                if i < selected { removedBefore += 1 }
            } else {
                kept.append(item)
            }
        }
        let index = min(max(selected - removedBefore, 0), max(kept.count - 1, 0))
        return (kept, index)
    }
}
