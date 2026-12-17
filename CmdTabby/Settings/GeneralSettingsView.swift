import ApplicationServices
import AppKit
import ServiceManagement
import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var preferences: Preferences
    @State private var hasAccess = AXIsProcessTrusted()
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginItemError: String?

    private static let accessibilityURL =
        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Permission") {
                SettingsRow(
                    title: "Accessibility",
                    subtitle: hasAccess
                        ? "Granted. CmdTabby is replacing ⌘Tab."
                        : "Needed to read windows and replace ⌘Tab. Until it's granted, the system switcher stays."
                ) {
                    if hasAccess {
                        Label("Granted", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Open Settings") { NSWorkspace.shared.open(Self.accessibilityURL) }
                    }
                }
            }

            SettingsSection(title: "Startup") {
                SettingsRow(title: "Launch at login", subtitle: loginItemError) {
                    SettingsSwitch(isOn: $launchAtLogin)
                        .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
                }
                SettingsRow(
                    title: "Show CmdTabby in",
                    subtitle: preferences.appVisibility == .hidden
                        ? "To get back to Settings, open CmdTabby again from Finder or Spotlight."
                        : nil
                ) {
                    Picker("", selection: $preferences.appVisibility) {
                        ForEach(AppVisibility.allCases) { Text($0.title).tag($0) }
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
        .task {
            while !Task.isCancelled {
                hasAccess = AXIsProcessTrusted()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginItemError = nil
        } catch {
            loginItemError = error.localizedDescription
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}
