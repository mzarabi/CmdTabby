import Testing
@testable import CmdTabby

private func w(_ id: UInt32) -> WindowItem {
    WindowItem(id: id, pid: 1, appName: "A", title: "t\(id)", isMinimized: false)
}

@Suite struct CoreTests {
    @Test func selectionStartsOnPrevious() {
        var s = Selection()
        s.start(count: 4, reverse: false)
        #expect(s.index == 1)
        s.start(count: 4, reverse: true)
        #expect(s.index == 3)
        s.start(count: 1, reverse: false)
        #expect(s.index == 0)
    }

    @Test func selectionWraps() {
        var s = Selection()
        s.start(count: 3, reverse: false)
        s.step(reverse: false); #expect(s.index == 2)
        s.step(reverse: false); #expect(s.index == 0)
        s.step(reverse: true); #expect(s.index == 2)
    }

    @Test func removeCurrentClamps() {
        var s = Selection()
        s.start(count: 3, reverse: true)
        s.removeCurrent()
        #expect(s.index == 1)
        #expect(s.count == 2)
    }

    @Test func orderingZOrderThenMRUThenUnknown() {
        let mru = MRUList(ids: [5, 4])
        let items = [w(1), w(2), w(4), w(5), w(9)]
        let out = mru.order(items: items, zOrder: [2, 1]).map(\.id)
        #expect(out == [2, 1, 5, 4, 9])
    }

    @Test func previousWindowOnAnotherSpaceComesSecond() {
        // Just jumped from 1 (Space A) to 3 (Space B): 4 shares the screen with 3 but is older than 1.
        let mru = MRUList(ids: [3, 1, 2, 4])
        let out = mru.order(items: [w(1), w(2), w(3), w(4)], zOrder: [3, 4]).map(\.id)
        #expect(out == [3, 1, 2, 4])
    }

    @Test func frontWindowLeadsEvenWhenNotRecordedFirst() {
        let mru = MRUList(ids: [3, 1, 2, 4])
        let out = mru.order(items: [w(1), w(2), w(3), w(4)], zOrder: [2, 1]).map(\.id)
        #expect(out == [2, 3, 1, 4])
    }

    @Test func onScreenWindowsKeepTheirZOrder() {
        let mru = MRUList(ids: [1, 2, 3])
        let out = mru.order(items: [w(1), w(2), w(3)], zOrder: [3, 2, 1]).map(\.id)
        #expect(out == [3, 2, 1])
    }

    @Test func orderingWithNoHistoryIsZOrder() {
        let out = MRUList().order(items: [w(1), w(2), w(3)], zOrder: [2, 3, 1]).map(\.id)
        #expect(out == [2, 3, 1])
    }

    @Test func selectionWithoutAFocusedWindowStartsAtTheEnds() {
        var s = Selection()
        s.start(count: 4, reverse: false, from: nil)
        #expect(s.index == 0)
        s.start(count: 4, reverse: true, from: nil)
        #expect(s.index == 3)
    }

    @Test func bumpMovesToFront() {
        var m = MRUList(ids: [1, 2, 3])
        m.bump(3)
        #expect(m.ids == [3, 1, 2])
    }
}
