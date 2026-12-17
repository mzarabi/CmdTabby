import SwiftUI

struct SwitcherSettingsView: View {
    @Bindable var preferences: Preferences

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
            Text("""
                Shortcuts must include ⌘, ⌥ or ⌃. Changing away from ⌘⇥ brings back the system app switcher on ⌘⇥.
                While open: W close · M minimize · H hide · Q quit · arrows move · Esc cancel
                """)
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

            SettingsSection(title: "Mouse") {
                SettingsRow(title: "Select on hover", subtitle: "Clicking a window always switches to it.") {
                    SettingsSwitch(isOn: $preferences.selectOnHover)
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

            SettingsSection(title: "Spaces") {
                SettingsRow(title: "Show windows from", subtitle: preferences.spaceScope.explanation) {
                    Picker("", selection: $preferences.spaceScope) {
                        ForEach(SpaceScope.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                SettingsRow(
                    title: "Switch Spaces instantly",
                    subtitle: "Skips the slide animation."
                ) {
                    SettingsSwitch(isOn: $preferences.instantSpaceSwitch)
                }
                .settingsEnabled(preferences.spaceScope == .all)
            }
        }
    }
}
