import AppKit

/// macOS reports Rex's default icon whichever one is chosen, so load the chosen art from its bundle.
@MainActor
enum RexIcon {
    static let bundleID = "com.superlogical.rex"
    private static var cache: [URL: (choice: String, image: NSImage)] = [:]

    static func image(bundleID: String?, appURL: URL?) -> NSImage? {
        guard bundleID == self.bundleID, let appURL else { return nil }
        CFPreferencesAppSynchronize(self.bundleID as CFString)
        let value = CFPreferencesCopyAppValue("Workspace.appIcon" as CFString, self.bundleID as CFString)
        guard let choice = value as? String, !choice.isEmpty else { return nil }
        if let cached = cache[appURL], cached.choice == choice { return cached.image }

        guard let art = Bundle(url: appURL)?.image(forResource: assetName(for: choice)) else { return nil }
        let image = inset(art)
        cache[appURL] = (choice, image)
        return image
    }

    static func assetName(for choice: String) -> String {
        choice.prefix(1).uppercased() + choice.dropFirst() + "AppIcon"
    }

    /// The art has no margin, unlike other app icons.
    static func inset(_ art: NSImage) -> NSImage {
        NSImage(size: NSSize(width: 1024, height: 1024), flipped: false) { rect in
            art.draw(in: rect.insetBy(dx: 100, dy: 100))
            return true
        }
    }
}
