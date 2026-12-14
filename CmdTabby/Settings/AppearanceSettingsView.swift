import SwiftUI

struct AppearanceSettingsView: View {
    @Bindable var preferences: Preferences

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Look") {
                SettingsRow(title: "Icon size", subtitle: "How big each window's icon is in the switcher.") {
                    Picker("", selection: $preferences.iconSize) {
                        ForEach(IconSize.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 200)
                }
                SettingsRow(title: "Show window titles", subtitle: "Under each app name. Turn off for a more compact strip.") {
                    SettingsSwitch(isOn: $preferences.showWindowTitles)
                }
                SettingsRow(title: "Opacity", subtitle: "Make the panel more see-through.") {
                    SettingsSlider(value: $preferences.panelOpacity, range: Preferences.opacityRange, step: 0.05) {
                        Text(preferences.panelOpacity, format: .percent.precision(.fractionLength(0)))
                    }
                }
            }

            SettingsSection(title: "Where") {
                SettingsRow(title: "Screen") {
                    Picker("", selection: $preferences.panelScreen) {
                        ForEach(PanelScreen.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }

            SettingsSection(title: "Privacy") {
                SettingsRow(
                    title: "Hide from screen sharing",
                    subtitle: "Keeps the switcher out of screenshots, recordings and shared screens."
                ) {
                    SettingsSwitch(isOn: $preferences.hideFromScreenSharing)
                }
            }
        }
    }
}
