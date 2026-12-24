import SwiftUI

enum SettingsTab: Int, CaseIterable, Identifiable {
    case general, switcher, windows, appearance, apps, about

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .switcher: "Switcher"
        case .windows: "Windows"
        case .appearance: "Appearance"
        case .apps: "Apps"
        case .about: "About"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape.fill"
        case .switcher: "command"
        case .windows: "rectangle.split.2x1.fill"
        case .appearance: "paintbrush.fill"
        case .apps: "square.grid.2x2.fill"
        case .about: "info"
        }
    }

    var tint: Color {
        switch self {
        case .general: .gray
        case .switcher: .blue
        case .windows: .green
        case .appearance: .pink
        case .apps: .orange
        case .about: .teal
        }
    }

    var keywords: String {
        switch self {
        case .general, .switcher, .windows, .appearance: ""
        case .apps: "apps rules pinned pin always never show hide exclude ignore skip add app order"
        case .about: "version github source code license mit issue bug report feedback"
        }
    }

    var filtersRows: Bool {
        switch self {
        case .general, .switcher, .windows, .appearance: true
        case .apps, .about: false
        }
    }

    var sectionTitle: String {
        switch self {
        case .general, .switcher, .windows, .appearance, .apps: "Settings"
        case .about: "CmdTabby"
        }
    }

    static let groups: [[SettingsTab]] = [[.general, .switcher, .windows, .appearance, .apps], [.about]]
}

@Observable
final class SettingsNavigation {
    var selection: SettingsTab = .general
}

struct SettingsRootView: View {
    let preferences: Preferences
    let navigation: SettingsNavigation
    @State private var query = ""

    private var matches: [[SettingsTab]] {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return SettingsTab.groups }
        return SettingsTab.groups
            .map { $0.filter { $0.matches(text) } }
            .filter { !$0.isEmpty }
    }

    private func pageQuery(for tab: SettingsTab) -> String {
        let text = query.trimmingCharacters(in: .whitespaces)
        return tab.filtersRows && !tab.titleMatches(text) ? text : ""
    }

    var body: some View {
        @Bindable var navigation = navigation
        NavigationSplitView {
            List(selection: $navigation.selection) {
                ForEach(matches, id: \.first) { group in
                    Section(group.first?.sectionTitle ?? "") {
                        ForEach(group) { SidebarRow(tab: $0).tag($0) }
                    }
                }
            }
            .listStyle(.sidebar)
            .labelStyle(.titleAndIcon)
            .searchable(text: $query, placement: .sidebar, prompt: "Search")
            .toolbar(removing: .sidebarToggle)
            .navigationSplitViewColumnWidth(min: 200, ideal: 200, max: 200)
        } detail: {
            detail
                .environment(\.settingsQuery, pageQuery(for: navigation.selection))
        }
        .navigationTitle(navigation.selection.title)
        .onChange(of: query) { _, _ in
            if let first = matches.first?.first, !matches.joined().contains(navigation.selection) {
                navigation.selection = first
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch navigation.selection {
        case .general: GeneralSettingsView(preferences: preferences)
        case .switcher: SwitcherSettingsView(preferences: preferences)
        case .windows: WindowsSettingsView(preferences: preferences)
        case .appearance: AppearanceSettingsView(preferences: preferences)
        case .apps: AppsSettingsView(preferences: preferences)
        case .about: AboutSettingsView()
        }
    }
}

private struct SidebarRow: View {
    let tab: SettingsTab

    var body: some View {
        Label {
            Text(tab.title)
        } icon: {
            Image(systemName: tab.symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(tab.tint.gradient, in: .rect(cornerRadius: 5.5))
        }
    }
}
