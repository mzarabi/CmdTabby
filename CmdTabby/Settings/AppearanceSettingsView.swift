import SwiftUI

struct AppearanceSettingsView: View {
    @Bindable var preferences: Preferences

    var body: some View {
        SettingsPage {
            previewSection
            lookSection
            layoutSection
            textSection
            privacySection
        }
    }

    private var previewSection: some View {
        SettingsSection {
            SettingsRow(title: "Preview", subtitle: "Shows the switcher for a few seconds, using your open windows.") {
                Button("Show Preview") { preferences.onPreview() }
            }
            SettingsRow(title: "Reset appearance", subtitle: "Puts look, layout and text back to the defaults.") {
                Button("Reset") { preferences.resetAppearance() }
            }
        }
    }

    private var lookSection: some View {
        SettingsSection(title: "Look") {
            SettingsRow(title: "Theme", subtitle: "What the panel is made of.") {
                segmented($preferences.panelTheme)
            }
            SettingsRow(title: "Appearance", subtitle: "Light or dark, regardless of macOS.") {
                segmented($preferences.colorScheme)
            }
            SettingsRow(title: "Selection style", subtitle: "Highlights the window you're about to switch to.") {
                segmented($preferences.selectionStyle)
            }
            SettingsRow(title: "Corner radius") {
                SettingsSlider(value: $preferences.cornerRadius, range: Preferences.cornerRadiusRange, step: 1) {
                    Text("\(Int(preferences.cornerRadius)) pt")
                }
            }
            SettingsRow(title: "Opacity", subtitle: "Make the panel more see-through.") {
                SettingsSlider(value: $preferences.panelOpacity, range: Preferences.opacityRange, step: 0.05) {
                    Text(preferences.panelOpacity, format: .percent.precision(.fractionLength(0)))
                }
            }
        }
    }

    private var layoutSection: some View {
        SettingsSection(title: "Layout") {
            SettingsRow(title: "Layout", subtitle: "A strip of big icons, or one window per row.") {
                segmented($preferences.layoutStyle)
            }
            SettingsRow(title: "Icon size") {
                segmented($preferences.iconSize)
            }
            SettingsRow(title: "Item spacing") {
                SettingsSlider(value: $preferences.itemSpacing, range: Preferences.itemSpacingRange, step: 1) {
                    Text("\(Int(preferences.itemSpacing)) pt")
                }
            }
            SettingsRow(title: "Wrap after", subtitle: "How many windows fit on a row before a new one starts.") {
                Picker("", selection: $preferences.maxPerRow) {
                    ForEach(Preferences.maxPerRowChoices, id: \.self) { Text($0 == 0 ? "Auto" : "\($0)").tag($0) }
                }
                .labelsHidden()
                .settingsMenu()
            }
            .settingsEnabled(preferences.layoutStyle == .strip)
            SettingsRow(title: "Position") {
                segmented($preferences.panelPosition)
            }
            SettingsRow(title: "Screen") {
                menu($preferences.panelScreen)
            }
        }
    }

    private var textSection: some View {
        SettingsSection(title: "Labels") {
            SettingsRow(title: "Text size") {
                segmented($preferences.textSize)
            }
            SettingsRow(title: "Font") {
                menu($preferences.fontDesign)
            }
            SettingsRow(title: "Title alignment", subtitle: "Where names and titles sit under each icon in the strip.") {
                segmented($preferences.titleAlignment)
            }
            .settingsEnabled(preferences.layoutStyle == .strip)
            SettingsRow(title: "Label position", subtitle: "Show names and titles above or below each icon in the strip.") {
                segmented($preferences.labelPosition)
            }
            .settingsEnabled(preferences.layoutStyle == .strip)
            SettingsRow(title: "Ellipsis position", subtitle: "Which part of a long title is shortened with an ellipsis.") {
                segmented($preferences.ellipsisPosition)
            }
            SettingsRow(title: "Bold selected title", subtitle: "Make the highlighted item's title bold.") {
                SettingsSwitch(isOn: $preferences.boldSelectedTitle)
            }
            SettingsRow(title: "Show status icons", subtitle: "Mark hidden and minimized windows with a small glyph before the title.") {
                SettingsSwitch(isOn: $preferences.showStatusIcons)
            }
            SettingsRow(title: "Show app names") {
                SettingsSwitch(isOn: $preferences.showAppNames)
            }
            SettingsRow(title: "Show window titles", subtitle: "Tells apart several windows of the same app.") {
                SettingsSwitch(isOn: $preferences.showWindowTitles)
            }
        }
    }

    private var privacySection: some View {
        SettingsSection(title: "Privacy") {
            SettingsRow(
                title: "Hide from screen sharing",
                subtitle: "Keeps the switcher out of screenshots, recordings and shared screens."
            ) {
                SettingsSwitch(isOn: $preferences.hideFromScreenSharing)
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
