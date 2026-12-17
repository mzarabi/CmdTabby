import AppKit
import SwiftUI

struct AboutSettingsView: View {
    private static let repositoryURL = URL(string: "https://github.com/mzarabi/CmdTabby")!
    private static let licenseURL = URL(string: "https://github.com/mzarabi/CmdTabby/blob/main/LICENSE")!

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "Version \(short) (\(build))"
    }

    private static var issueURL: URL {
        var components = URLComponents(string: "https://github.com/mzarabi/CmdTabby/issues/new")!
        let body = """


        ---
        CmdTabby \(version)
        macOS \(ProcessInfo.processInfo.operatingSystemVersionString)
        """
        components.queryItems = [URLQueryItem(name: "body", value: body)]
        return components.url!
    }

    var body: some View {
        VStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
            Text("CmdTabby")
                .font(.title.weight(.semibold))
            Text(Self.version)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            Text("⌘Tab for windows, not just apps.")
                .foregroundStyle(.secondary)
                .padding(.top, 4)
            HStack(spacing: 18) {
                Link("GitHub", destination: Self.repositoryURL)
                Link("Report an Issue", destination: Self.issueURL)
                Link("MIT License", destination: Self.licenseURL)
            }
            .padding(.top, 8)
            Text("© 2026 Marcus Zarabi")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .padding(.top, 4)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
