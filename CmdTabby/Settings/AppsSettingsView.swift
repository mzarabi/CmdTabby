import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Per-app rules ("show in switcher") and the pinned list.
struct AppsSettingsView: View {
    @Bindable var preferences: Preferences

    private static let rowHeight: CGFloat = 48

    var body: some View {
        SettingsPage {
            rulesSection
            pinnedSection
        }
    }

    // MARK: Rules

    private var ruleIDs: [String] {
        preferences.appRules.keys.sorted {
            AppInfo(bundleID: $0).name.localizedCaseInsensitiveCompare(AppInfo(bundleID: $1).name) == .orderedAscending
        }
    }

    private var rulesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SettingsSection(title: "Show in switcher") {
                ForEach(ruleIDs, id: \.self) { id in
                    let info = AppInfo(bundleID: id)
                    HStack(spacing: 12) {
                        AppIcon(info: info)
                        Text(info.name).lineLimit(1)
                        Spacer(minLength: 12)
                        Picker("", selection: ruleBinding(for: id)) {
                            ForEach(AppSwitchRule.allCases) { Text($0.title).tag($0) }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .fixedSize()
                        RemoveButton { preferences.appRules[id] = nil }
                    }
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity, minHeight: Self.rowHeight, alignment: .leading)
                }
                AddAppRow(title: "Add app with a rule…") { ids in
                    for id in ids where preferences.appRules[id] == nil { preferences.appRules[id] = .never }
                }
            }
            Text("Always lists the app even with no windows, and opens it when chosen. With windows needs an open window. Never hides it.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    private func ruleBinding(for id: String) -> Binding<AppSwitchRule> {
        Binding(
            get: { preferences.appRules[id] ?? .withWindows },
            set: { preferences.appRules[id] = $0 }
        )
    }

    // MARK: Pinned

    private var pinnedSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SettingsSection(title: "Pinned") {
                if preferences.pinnedApps.isEmpty {
                    SettingsRow(title: "No pinned apps yet") { EmptyView() }
                        .foregroundStyle(.secondary)
                } else {
                    List {
                        ForEach(preferences.pinnedApps, id: \.self) { id in
                            PinnedRow(info: AppInfo(bundleID: id)) {
                                preferences.pinnedApps.removeAll { $0 == id }
                            }
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                        }
                        .onMove { preferences.pinnedApps.move(fromOffsets: $0, toOffset: $1) }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .scrollDisabled(true)
                    .frame(height: CGFloat(preferences.pinnedApps.count) * Self.rowHeight + 8)
                }
                AddAppRow(title: "Pin an app…") { ids in
                    for id in ids where !preferences.pinnedApps.contains(id) { preferences.pinnedApps.append(id) }
                }
            }
            Text("Pinned apps' windows come first, in this order. Drag to reorder.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }
}

// MARK: - Pieces

/// Name and icon of an app, looked up from its bundle ID. Falls back to the ID for uninstalled apps.
private struct AppInfo {
    let bundleID: String
    let name: String
    let icon: NSImage?

    init(bundleID: String) {
        self.bundleID = bundleID
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
            icon = NSWorkspace.shared.icon(forFile: url.path)
        } else {
            name = bundleID
            icon = nil
        }
    }
}

private struct AppIcon: View {
    let info: AppInfo

    var body: some View {
        Group {
            if let icon = info.icon {
                Image(nsImage: icon).resizable()
            } else {
                Image(systemName: "questionmark.app.dashed").resizable().foregroundStyle(.secondary)
            }
        }
        .scaledToFit()
        .frame(width: 28, height: 28)
    }
}

private struct PinnedRow: View {
    let info: AppInfo
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary)
            AppIcon(info: info)
            Text(info.name)
            Spacer()
            RemoveButton(action: onRemove)
        }
        .frame(height: 40)
        .padding(.horizontal, 6)
    }
}

private struct RemoveButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "minus.circle.fill")
                .foregroundStyle(.secondary)
                .frame(width: 32, height: 32)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .help("Remove")
    }
}

/// A button row that opens a chooser for installed apps and reports their bundle IDs.
private struct AddAppRow: View {
    let title: String
    let onPick: ([String]) -> Void

    var body: some View {
        Button(action: choose) {
            Label(title, systemImage: "plus.circle.fill")
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .padding(.horizontal, 14)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.title = "Choose apps"
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.directoryURL = URL(filePath: "/Applications")
        guard panel.runModal() == .OK else { return }
        let ids = panel.urls.compactMap { Bundle(url: $0)?.bundleIdentifier }
        if !ids.isEmpty { onPick(ids) }
    }
}
