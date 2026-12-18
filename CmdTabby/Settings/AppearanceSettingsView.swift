import SwiftUI

struct AppearanceSettingsView: View {
    @Bindable var preferences: Preferences

    var body: some View {
        VStack(spacing: 0) {
            AppearancePreview(preferences: preferences)
                .padding(.horizontal, 24)
                .padding(.top, 20)
            SettingsPage {
                lookSection
                layoutSection
                textSection
                resetSection
            }
            // The fade is shorter than the page's top padding, so nothing is faded until you scroll.
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: 18)
                    Color.black
                }
            }
            .padding(.top, 8)
        }
    }

    private var resetSection: some View {
        SettingsSection {
            SettingsRow(.resetAppearance) {
                Button("Reset") { preferences.resetAppearance() }
            }
        }
    }

    private var lookSection: some View {
        SettingsSection(title: "Look") {
            SettingsRow(.theme) {
                segmented($preferences.panelTheme)
            }
            SettingsRow(.colorScheme) {
                segmented($preferences.colorScheme)
            }
            SettingsRow(.liquidSelection) {
                SettingsSwitch(isOn: $preferences.liquidSelection)
            }
            SettingsRow(.liquidSpeed) {
                segmented($preferences.liquidSpeed)
            }
            .settingsEnabled(preferences.liquidSelection)
            SettingsRow(.cornerRadius) {
                SettingsSlider(value: $preferences.cornerRadius, range: Preferences.cornerRadiusRange, step: 1) {
                    Text("\(Int(preferences.cornerRadius)) pt")
                }
            }
            SettingsRow(.opacity) {
                SettingsSlider(value: $preferences.panelOpacity, range: Preferences.opacityRange, step: 0.05) {
                    Text(preferences.panelOpacity, format: .percent.precision(.fractionLength(0)))
                }
            }
        }
    }

    private var layoutSection: some View {
        SettingsSection(title: "Layout") {
            SettingsRow(.layout) {
                segmented($preferences.layoutStyle)
            }
            SettingsRow(.iconSize) {
                segmented($preferences.iconSize)
            }
            SettingsRow(.itemSpacing) {
                SettingsSlider(value: $preferences.itemSpacing, range: Preferences.itemSpacingRange, step: 1) {
                    Text("\(Int(preferences.itemSpacing)) pt")
                }
            }
            SettingsRow(.position) {
                segmented($preferences.panelPosition)
            }
            SettingsRow(.screen) {
                menu($preferences.panelScreen)
            }
        }
    }

    private var textSection: some View {
        SettingsSection(title: "Labels") {
            SettingsRow(.textSize) {
                segmented($preferences.textSize)
            }
            SettingsRow(.font) {
                menu($preferences.fontDesign)
            }
            SettingsRow(.titleAlignment) {
                segmented($preferences.titleAlignment)
            }
            .settingsEnabled(preferences.layoutStyle == .strip)
            SettingsRow(.labelPosition) {
                segmented($preferences.labelPosition)
            }
            .settingsEnabled(preferences.layoutStyle == .strip)
            SettingsRow(.ellipsisPosition) {
                segmented($preferences.ellipsisPosition)
            }
            SettingsRow(.boldSelectedTitle) {
                SettingsSwitch(isOn: $preferences.boldSelectedTitle)
            }
            SettingsRow(.showStatusIcons) {
                SettingsSwitch(isOn: $preferences.showStatusIcons)
            }
            SettingsRow(.showAppNames) {
                SettingsSwitch(isOn: $preferences.showAppNames)
            }
            SettingsRow(.showWindowTitles) {
                SettingsSwitch(isOn: $preferences.showWindowTitles)
            }
        }
    }

    // MARK: Controls

    private func segmented<T: PreferenceOption & Hashable>(_ selection: Binding<T>) -> some View {
        Picker("", selection: selection) {
            ForEach(Array(T.allCases)) { Text($0.title).tag($0) }
        }
        .labelsHidden()
        .pickerStyle(.segmented)
        .buttonSizing(.flexible)
        .frame(width: 240)
    }

    private func menu<T: PreferenceOption & Hashable>(_ selection: Binding<T>) -> some View {
        Picker("", selection: selection) {
            ForEach(Array(T.allCases)) { Text($0.title).tag($0) }
        }
        .labelsHidden()
        .settingsMenu()
    }
}
