import AppKit
import SwiftUI

/// Choose which apps' windows appear in the switcher.
struct AppsSettingsView: View {
    @Bindable var preferences: Preferences
    @State private var apps: [AppEntry] = []

    struct AppEntry: Identifiable {
        let bundleID: String
        let name: String
        let icon: NSImage?
        var id: String { bundleID }
    }

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Show in switcher") {
                if apps.isEmpty {
                    SettingsRow(title: "No apps found") { EmptyView() }
                }
                ForEach(apps) { app in
                    SettingsRow(title: app.name) {
                        HStack(spacing: 12) {
                            if let icon = app.icon {
                                Image(nsImage: icon).resizable().frame(width: 24, height: 24)
                            }
                            SettingsSwitch(isOn: binding(for: app))
                        }
                    }
                }
            }
            Text("Turned-off apps never show up in the switcher, even when they have windows open.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
        .onAppear(perform: reload)
    }

    private func binding(for app: AppEntry) -> Binding<Bool> {
        Binding(
            get: { !preferences.excludedApps.contains(app.bundleID) },
            set: { shown in
                if shown {
                    preferences.excludedApps.remove(app.bundleID)
                } else {
                    preferences.excludedApps.insert(app.bundleID)
                }
            }
        )
    }

    /// Running apps plus any excluded app that isn't running, so it can still be turned back on.
    private func reload() {
        let me = Bundle.main.bundleIdentifier
        var entries: [String: AppEntry] = [:]
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            guard let id = app.bundleIdentifier, id != me else { continue }
            entries[id] = AppEntry(bundleID: id, name: app.localizedName ?? id, icon: app.icon)
        }
        for id in preferences.excludedApps where entries[id] == nil {
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            let name = url.map { FileManager.default.displayName(atPath: $0.path) } ?? id
            entries[id] = AppEntry(bundleID: id, name: name, icon: url.map { NSWorkspace.shared.icon(forFile: $0.path) })
        }
        apps = entries.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
