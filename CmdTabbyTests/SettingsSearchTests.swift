import SwiftUI
import Testing
@testable import CmdTabby

@MainActor
struct SettingsSearchTests {
    private func height(query: String) -> CGFloat {
        let view = SettingsSection(title: "Look") {
            SettingsRow(.theme) { Text("a") }
            SettingsRow(.opacity) { Text("b") }.settingsEnabled(false)
        }
        .environment(\.settingsQuery, query)
        .frame(width: 400)
        return ImageRenderer(content: view).nsImage?.size.height ?? 0
    }

    @Test func noQueryShowsEveryRow() {
        #expect(height(query: "") > height(query: "theme"))
    }

    @Test func rowsThatDontMatchAreHidden() {
        #expect(height(query: "theme") > 0)
        #expect(height(query: "theme") < height(query: ""))
    }

    @Test func rowsWrappedInModifiersStillMatch() {
        #expect(height(query: "see-through") == height(query: "theme"))
        #expect(height(query: "see-through") > 0)
    }

    @Test func aSectionWithNoMatchDisappears() {
        #expect(height(query: "zzzz") == 0)
    }

    @Test func aMatchingSectionTitleShowsAllRows() {
        #expect(height(query: "look") == height(query: ""))
    }

    @Test func pagesMatchRowWords() {
        #expect(SettingsTab.appearance.matches("see-through"))
        #expect(SettingsTab.switcher.matches("minimized"))
        #expect(!SettingsTab.general.matches("see-through"))
        #expect(SettingsTab.apps.matches("pinned"))
    }

    @Test func wordsMatchFromTheirStart() {
        #expect(SettingsItem.font.matches("font"))
        #expect(!SettingsItem.font.matches("space"))
        #expect(SettingsItem.spaceScope.matches("space"))
        #expect(!SettingsTab.appearance.matches("space"))
        #expect(SettingsTab.switcher.matches("space"))
    }

    @Test func everyListedItemIsListedOnce() {
        #expect(Set(SettingsItem.all).count == SettingsItem.all.count)
    }
}
