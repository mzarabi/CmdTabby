import SwiftUI

struct SwitcherSettingsView: View {
    @Bindable var preferences: Preferences

    private static let shortcuts: [(keys: String, action: String)] = [
        ("⌘ Tab", "Next window. Quick tap goes to the previous one."),
        ("⌘ ⇧ Tab", "Previous window"),
        ("⌘ `", "Cycle windows of the front app"),
        ("← → ↑ ↓", "Move the selection"),
        ("W", "Close the selected window"),
        ("M", "Minimize the selected window"),
        ("H", "Hide the selected window's app"),
        ("Q", "Quit the selected window's app"),
        ("Esc", "Cancel"),
    ]

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Opening") {
                SettingsRow(
                    title: "Show delay",
                    subtitle: "A quick ⌘Tab tap switches straight away. Hold ⌘ longer than this to see the panel."
                ) {
                    SettingsSlider(value: $preferences.showDelay, range: Preferences.showDelayRange, step: 0.01) {
                        Text("\(Int((preferences.showDelay * 1000).rounded())) ms")
                    }
                }
            }

            SettingsSection(title: "Windows") {
                SettingsRow(title: "Include minimized windows") {
                    SettingsSwitch(isOn: $preferences.includeMinimized)
                }
                SettingsRow(title: "Include windows of hidden apps") {
                    SettingsSwitch(isOn: $preferences.includeHiddenApps)
                }
            }

            SettingsSection(title: "Shortcuts") {
                ForEach(Self.shortcuts, id: \.keys) { shortcut in
                    SettingsRow(title: shortcut.action) {
                        Text(shortcut.keys)
                            .font(.system(.body, design: .rounded, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}
