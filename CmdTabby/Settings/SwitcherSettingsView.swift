import SwiftUI

struct SwitcherSettingsView: View {
    @Bindable var preferences: Preferences
    @Environment(\.settingsQuery) private var query

    private var showsShortcutsNote: Bool {
        SettingsSearch.matches(query, in: ["shortcuts"]) || SettingsItem.switchWindows.matches(query)
    }

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Shortcuts") {
                SettingsRow(.switchWindows) {
                    ShortcutRecorder(preferences: preferences, shortcut: $preferences.switchShortcut,
                                     defaultValue: .defaultSwitch, other: preferences.appWindowsShortcut)
                }
                SettingsRow(.frontAppWindows) {
                    ShortcutRecorder(preferences: preferences, shortcut: $preferences.appWindowsShortcut,
                                     defaultValue: .defaultAppWindows, other: preferences.switchShortcut)
                }
            }
            if showsShortcutsNote {
                Text("""
                    Shortcuts must include ⌘, ⌥ or ⌃. Changing away from ⌘⇥ brings back the system app switcher on ⌘⇥.
                    While open: W close · M minimize · H hide · Q quit · arrows move · Esc cancel
                    """)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                    .padding(.top, -14)
            }

            SettingsSection(title: "Opening") {
                SettingsRow(.showDelay) {
                    SettingsSlider(value: $preferences.showDelay, range: Preferences.showDelayRange, step: 0.01) {
                        Text("\(Int((preferences.showDelay * 1000).rounded())) ms")
                    }
                }
            }

            SettingsSection(title: "Mouse") {
                SettingsRow(.selectOnHover) {
                    SettingsSwitch(isOn: $preferences.selectOnHover)
                }
            }

            SettingsSection(title: "Windows") {
                SettingsRow(.sortOrder) {
                    Picker("", selection: $preferences.sortOrder) {
                        ForEach(SortOrder.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                }
                SettingsRow(.includeMinimized) {
                    SettingsSwitch(isOn: $preferences.includeMinimized)
                }
                SettingsRow(.includeHiddenApps) {
                    SettingsSwitch(isOn: $preferences.includeHiddenApps)
                }
                SettingsRow(.includeWindowless) {
                    SettingsSwitch(isOn: $preferences.includeWindowless)
                }
            }

            SettingsSection(title: "Spaces") {
                SettingsRow(.spaceScope, subtitle: preferences.spaceScope.explanation) {
                    Picker("", selection: $preferences.spaceScope) {
                        ForEach(SpaceScope.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                SettingsRow(.instantSpaceSwitch) {
                    SettingsSwitch(isOn: $preferences.instantSpaceSwitch)
                }
                .settingsEnabled(preferences.spaceScope == .all)
            }
        }
    }
}
