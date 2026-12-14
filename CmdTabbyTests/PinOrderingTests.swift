import Testing
@testable import CmdTabby

private func win(_ id: UInt32, _ bundle: String?) -> WindowItem {
    WindowItem(id: id, pid: 1, appName: "A", title: "t\(id)", isMinimized: false, bundleID: bundle)
}

struct PinOrderingTests {
    @Test func noPinsLeavesOrderAlone() {
        let items = [win(1, "a"), win(2, "b")]
        #expect(PinOrdering.apply(items, pinned: []) == items)
    }

    @Test func pinnedAppsComeFirstInPinnedOrder() {
        let items = [win(1, "a"), win(2, "b"), win(3, "c"), win(4, "d")]
        let out = PinOrdering.apply(items, pinned: ["c", "a"]).map(\.id)
        #expect(out == [3, 1, 2, 4])
    }

    @Test func windowsOfOnePinnedAppKeepTheirOrder() {
        let items = [win(1, "x"), win(2, "p"), win(3, "x"), win(4, "p")]
        let out = PinOrdering.apply(items, pinned: ["p"]).map(\.id)
        #expect(out == [2, 4, 1, 3])
    }

    @Test func unknownPinsAndMissingBundleIDsAreIgnored() {
        let items = [win(1, nil), win(2, "a")]
        let out = PinOrdering.apply(items, pinned: ["gone", "a"]).map(\.id)
        #expect(out == [2, 1])
    }
}
