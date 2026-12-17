import Testing
@testable import CmdTabby

@Suite struct SpaceStepsTests {
    private let displays = [
        DisplaySpaces(identifier: "a", spaces: [1, 19, 23]),
        DisplaySpaces(identifier: "b", spaces: [7, 8]),
    ]

    private static let cases: [(UInt64, Set<UInt64>, Int?)] = [
        (1, [19], 1),
        (1, [23], 2),
        (23, [1], -2),
        (19, [1], -1),
        (19, [19], nil),     // already there
        (1, [8], nil),       // on another display
        (1, [99], nil),      // unknown Space
        (99, [1], nil),      // unknown active Space
        (1, [], nil),        // window has no Space
        (1, [19, 23], nil),  // window is on several Spaces
    ]

    @Test(arguments: cases)
    func steps(active: UInt64, target: Set<UInt64>, expected: Int?) {
        #expect(SpaceSteps.between(active: active, target: target, displays: displays) == expected)
    }
}
