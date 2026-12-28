import ApplicationServices
import AppKit
import SwiftUI

struct WindowsSettingsView: View {
    @Bindable var preferences: Preferences
    @State private var hasAccess = AXIsProcessTrusted()

    private static let accessibilityURL =
        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Snapping") {
                SettingsRow(.windowsEnabled) {
                    SettingsSwitch(isOn: $preferences.windowsEnabled)
                }
                SettingsRow(.windowsRepeatAction) {
                    Picker("", selection: $preferences.windowsRepeatAction) {
                        ForEach(RepeatAction.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                .settingsEnabled(preferences.windowsEnabled)
                if preferences.windowsEnabled && !hasAccess { accessRow }
            }

            SettingsSection(title: "Drag to snap") {
                SettingsRow(.dragSnap) {
                    SettingsSwitch(isOn: $preferences.dragSnapEnabled)
                }
                if preferences.dragSnapEnabled && !hasAccess { accessRow }
            }

            SettingsSection(title: "Move and resize") {
                SettingsRow(.pointerDrag) {
                    SettingsSwitch(isOn: $preferences.pointerDragEnabled)
                }
                SettingsRow(.pointerMove) { modifiers(for: .move) }
                    .settingsEnabled(preferences.pointerDragEnabled)
                SettingsRow(.pointerResize) { modifiers(for: .resize) }
                    .settingsEnabled(preferences.pointerDragEnabled)
                SettingsRow(.pointerResizeMode) {
                    Picker("", selection: $preferences.pointerResizeMode) {
                        ForEach(ResizeMode.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                .settingsEnabled(preferences.pointerDragEnabled)
                if preferences.pointerDragEnabled && !hasAccess { accessRow }
            }

            SettingsSection(title: "Shortcuts") {
                ForEach(WindowAction.allCases) { action in
                    SettingsRow(.windowShortcut(action)) {
                        HotkeyRecorder(
                            preferences: preferences,
                            shortcut: $preferences[windowShortcut: action],
                            defaultValue: action.defaultShortcut)
                    }
                    .settingsEnabled(preferences.windowsEnabled)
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

    private var accessRow: some View {
        SettingsRow(.accessibility, subtitle: "Needed to move and resize other apps' windows.") {
            Button("Open Settings") { NSWorkspace.shared.open(Self.accessibilityURL) }
        }
    }

    private func modifiers(for mode: DragMode) -> some View {
        let selected = mode == .move ? preferences.pointerMoveModifiers : preferences.pointerResizeModifiers
        return HStack(spacing: 6) {
            ForEach(DragModifier.allCases) { modifier in
                Toggle(modifier.symbol, isOn: Binding {
                    selected.contains(modifier)
                } set: { _ in
                    preferences.toggle(modifier, for: mode)
                })
                .toggleStyle(.button)
                .help(modifier == .function ? "fn" : modifier.rawValue.capitalized)
            }
        }
    }
}
