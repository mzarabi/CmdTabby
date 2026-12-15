import Foundation
import Testing
@testable import CmdTabby

private func item(_ id: UInt32, pid: Int32 = 1, app: String = "A", bundle: String? = nil,
                  placeholder: Bool = false) -> WindowItem {
    WindowItem(id: id, pid: pid, appName: app, title: "t\(id)", isMinimized: false,
               bundleID: bundle, isPlaceholder: placeholder)
}

@Suite struct WindowSortingTests {
    private let items = [
        item(1, pid: 10, app: "Zed", bundle: "z"), item(2, pid: 20, app: "Arc", bundle: "a"),
        item(3, pid: 10, app: "Zed", bundle: "z"), item(4, pid: 30, app: "Mail", bundle: "m"),
    ]

    @Test func recentIsUnchanged() {
        #expect(WindowSorting.apply(items, order: .recent).map(\.id) == [1, 2, 3, 4])
    }

    @Test func nameSortsAppsAndKeepsRecentOrderWithinAnApp() {
        #expect(WindowSorting.apply(items, order: .name).map(\.id) == [2, 4, 1, 3])
    }

    @Test func launchOrderPutsOldestFirstAndUnknownLast() {
        let dates: [Int32: Date] = [10: Date(timeIntervalSince1970: 300), 20: Date(timeIntervalSince1970: 100)]
        #expect(WindowSorting.apply(items, order: .launchOrder, launchDates: dates).map(\.id) == [2, 1, 3, 4])
    }

    @Test func dockOrderFollowsDockThenRecent() {
        let out = WindowSorting.apply(items, order: .dockOrder, dockBundleIDs: ["m", "z"])
        #expect(out.map(\.id) == [4, 1, 3, 2])
    }

    @Test func pinsStillComeFirst() {
        let sorted = WindowSorting.apply(items, order: .name)
        #expect(PinOrdering.apply(sorted, pinned: ["z"]).map(\.id) == [1, 3, 2, 4])
    }
}

@Suite struct WindowEditsTests {
    @Test func minimizeMarksOnlyThatWindow() {
        let out = WindowEdits.minimized([item(1), item(2)], id: 2)
        #expect(out.map(\.isMinimized) == [false, true])
    }

    @Test func hideMarksEveryWindowOfTheApp() {
        let out = WindowEdits.hidden([item(1, pid: 5), item(2, pid: 6), item(3, pid: 5)], pid: 5)
        #expect(out.map(\.isAppHidden) == [true, false, true])
    }

    @Test func quitDropsTheAppAndKeepsSelectionInPlace() {
        let items = [item(1, pid: 5), item(2, pid: 6), item(3, pid: 5), item(4, pid: 7)]
        let out = WindowEdits.quit(items, pid: 5, selected: 2)
        #expect(out.items.map(\.id) == [2, 4])
        #expect(out.selected == 1)
    }

    @Test func quitKeepsPlaceholders() {
        let items = [item(1, pid: 5), item(.max, pid: 5, placeholder: true)]
        #expect(WindowEdits.quit(items, pid: 5, selected: 0).items.map(\.id) == [.max])
    }

    @Test func quittingEverythingEmptiesTheList() {
        let out = WindowEdits.quit([item(1, pid: 5)], pid: 5, selected: 0)
        #expect(out.items.isEmpty && out.selected == 0)
    }

    @Test func selectionStartsPastTheFocusedWindow() {
        var s = Selection()
        s.start(count: 5, reverse: false, from: 3)
        #expect(s.index == 4)
        s.start(count: 5, reverse: false, from: 4)
        #expect(s.index == 0)
        s.start(count: 5, reverse: true, from: 0)
        #expect(s.index == 4)
        s.start(count: 5, reverse: true, from: 3)
        #expect(s.index == 2)
    }

    @Test func selectionResetClamps() {
        var s = Selection()
        s.reset(count: 3, index: 7)
        #expect(s.index == 2 && s.count == 3)
    }
}

@Suite struct MRUStoreTests {
    private func defaults() -> UserDefaults {
        let name = "CmdTabbyTests.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    @Test func roundTripsWithinABoot() {
        let d = defaults()
        MRUStore(defaults: d, bootTime: 100).save([5, 3, 9])
        #expect(MRUStore(defaults: d, bootTime: 100).load() == [5, 3, 9])
    }

    @Test func discardsAListFromAnEarlierBoot() {
        let d = defaults()
        MRUStore(defaults: d, bootTime: 100).save([5, 3])
        #expect(MRUStore(defaults: d, bootTime: 200).load().isEmpty)
    }

    @Test func startsEmpty() {
        #expect(MRUStore(defaults: defaults(), bootTime: 1).load().isEmpty)
    }
}
