import AppKit
import Testing
@testable import CmdTabby

@MainActor
struct RexIconTests {
    @Test func namesTheAssetAfterTheChoice() {
        #expect(RexIcon.assetName(for: "spook") == "SpookAppIcon")
    }

    @Test func leavesOtherAppsAlone() {
        let url = URL(fileURLWithPath: "/System/Applications/Calculator.app")
        #expect(RexIcon.image(bundleID: "com.apple.calculator", appURL: url) == nil)
    }
}
