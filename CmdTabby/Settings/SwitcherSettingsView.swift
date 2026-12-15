import SwiftUI

struct SwitcherSettingsView: View {
    @Bindable var preferences: Preferences

    private static let shortcuts: [(keys: String, action: String)] = [
        ("← → ↑ ↓", "Move the selection"),
        ("W", "Close the selected window"),
        ("M", "Minimize the selected window"),
        ("H", "Hide the selected window's app"),
        ("Q", "Quit the selected window's app"),
        ("Esc", "Cancel"),
    ]

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Shortcuts") {
                SettingsRow(
                    title: "Switch windows",
                    subtitle: "Hold the modifiers and press the key again to move on. Add ⇧ to go backwards."
                ) {
                    ShortcutRecorder(preferences: preferences, shortcut: $preferences.switchShortcut,
                                     defaultValue: .defaultSwitch, other: preferences.appWindowsShortcut)
                }
                SettingsRow(title: "Windows of the front app", subtitle: "Cycles only the windows of the app you're in.") {
                    ShortcutRecorder(preferences: preferences, shortcut: $preferences.appWindowsShortcut,
                                     defaultValue: .defaultAppWindows, other: preferences.switchShortcut)
                }
            }
            Text("Shortcuts must include ⌘, ⌥ or ⌃. Changing away from ⌘⇥ brings back the system app switcher on ⌘⇥.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
                .padding(.top, -14)

            SettingsSection(title: "Opening") {
                SettingsRow(
                    title: "Show delay",
                    subtitle: "A quick tap switches straight away. Hold the modifiers longer than this to see the panel."
                ) {
                    SettingsSlider(value: $preferences.showDelay, range: Preferences.showDelayRange, step: 0.01) {
                        Text("\(Int((preferences.showDelay * 1000).rounded())) ms")
                    }
                }
            }

            SettingsSection(title: "Windows") {
                SettingsRow(
                    title: "Sort by",
                    subtitle: "Pinned apps always come first. Other orders start on the window after the one you're in."
                ) {
                    Picker("", selection: $preferences.sortOrder) {
                        ForEach(SortOrder.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                }
                SettingsRow(title: "Include minimized windows") {
                    SettingsSwitch(isOn: $preferences.includeMinimized)
                }
                SettingsRow(title: "Include windows of hidden apps") {
                    SettingsSwitch(isOn: $preferences.includeHiddenApps)
                }
            }

            SettingsSection(title: "While the switcher is open") {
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
