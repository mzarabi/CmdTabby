import AppKit
import ImageIO
import SwiftUI

/// The switcher with a few sample apps on top of the desktop wallpaper, updated as the settings change.
struct AppearancePreview: View {
    let preferences: Preferences

    var body: some View {
        // Read here, so Observation re-renders the preview when any of them changes.
        let settings = Settings(
            theme: preferences.panelTheme, colorScheme: preferences.colorScheme,
            liquid: preferences.liquidSelection, speed: preferences.liquidSpeed,
            cornerRadius: preferences.cornerRadius, opacity: preferences.panelOpacity,
            layout: preferences.layoutStyle, iconSize: preferences.iconSize, spacing: preferences.itemSpacing,
            maxPerRow: preferences.maxPerRow, textSize: preferences.textSize, font: preferences.fontDesign,
            alignment: preferences.titleAlignment, labelPosition: preferences.labelPosition,
            ellipsis: preferences.ellipsisPosition, boldTitle: preferences.boldSelectedTitle,
            statusIcons: preferences.showStatusIcons, names: preferences.showAppNames, titles: preferences.showWindowTitles
        )
        Stage(preferences: preferences, settings: settings)
            .frame(maxWidth: .infinity)
            .frame(height: 220)
            .clipShape(.rect(cornerRadius: 12))
            .accessibilityElement()
            .accessibilityLabel("Preview of the switcher")
    }

    struct Settings: Equatable {
        let theme: PanelTheme
        let colorScheme: ColorSchemeOverride
        let liquid: Bool
        let speed: LiquidSpeed
        let cornerRadius, opacity: Double
        let layout: LayoutStyle
        let iconSize: IconSize
        let spacing: Double
        let maxPerRow: Int
        let textSize: TextSize
        let font: FontDesign
        let alignment: TitleAlignment
        let labelPosition: LabelPosition
        let ellipsis: EllipsisPosition
        let boldTitle, statusIcons, names, titles: Bool
    }

    private struct Stage: NSViewRepresentable {
        let preferences: Preferences
        let settings: Settings

        func makeNSView(context: Context) -> AppearancePreviewStage {
            AppearancePreviewStage(preferences: preferences)
        }

        func updateNSView(_ view: AppearancePreviewStage, context: Context) {
            view.show(settings)
        }

        static func dismantleNSView(_ view: AppearancePreviewStage, coordinator: ()) {
            view.stop()
        }
    }
}

/// Wallpaper, the switcher scaled to fit on top of it, and the timer that moves the selection along.
final class AppearancePreviewStage: NSView {
    private struct Sample {
        let path, name, title: String
        var minimized = false
        var hidden = false
    }

    /// One minimized and one hidden, so the preview shows what the status icons are.
    private static let samples = [
        Sample(path: "/Applications/Safari.app", name: "Safari", title: "Start Page"),
        Sample(path: "/System/Applications/Messages.app", name: "Messages", title: "Messages"),
        Sample(path: "/System/Applications/Music.app", name: "Music", title: "Library", minimized: true),
        Sample(path: "/System/Applications/Notes.app", name: "Notes", title: "Shopping list", hidden: true),
    ]

    private let preferences: Preferences
    private let windows: [WindowItem]
    private let icons: [UInt32: NSImage]
    private let wallpaper = CALayer()
    /// Its bounds are the switcher's natural size and its frame the scaled size, which is what scales the content.
    private let scaler = NSView()
    private var content: SwitcherContent?
    private var settings: AppearancePreview.Settings?
    private var timer: Timer?
    /// The size the selection was last placed for. The glass plate needs laid-out icons to know where to go.
    private var placedFor: CGSize?

    init(preferences: Preferences) {
        self.preferences = preferences
        windows = Self.samples.enumerated().map { index, app in
            WindowItem(id: UInt32(index + 1), pid: 0, appName: app.name, title: app.title,
                       isMinimized: app.minimized, isAppHidden: app.hidden, bundleID: app.path)
        }
        icons = Dictionary(uniqueKeysWithValues: Self.samples.enumerated().map {
            (UInt32($0.offset + 1), NSWorkspace.shared.icon(forFile: $0.element.path))
        })
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
        wallpaper.contentsGravity = .resizeAspectFill
        wallpaper.contents = Self.wallpaperImage()
        layer?.addSublayer(wallpaper)
        scaler.wantsLayer = true
        addSubview(scaler)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// It's a picture: clicks go nowhere.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(_ settings: AppearancePreview.Settings) {
        guard settings != self.settings else { return }
        self.settings = settings
        let selected = content?.selectedIndex ?? 0
        content?.view.removeFromSuperview()
        let content = SwitcherContent(preferences: preferences, windows: windows, icons: icons,
                                      availableWidth: 1600, blending: .withinWindow)
        self.content = content
        placedFor = nil
        scaler.appearance = settings.colorScheme.appearance
        scaler.alphaValue = settings.opacity
        scaler.addSubview(content.view)
        needsLayout = true
        content.select(selected, animated: false)
        layoutSubtreeIfNeeded()
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        wallpaper.frame = bounds
        CATransaction.commit()
        guard let content, content.size.width > 0, content.size.height > 0, bounds.width > 0 else { return }
        let margin: CGFloat = 16
        let size = content.size
        let scale = min(0.75, (bounds.width - 2 * margin) / size.width, (bounds.height - 2 * margin) / size.height)
        let scaled = CGSize(width: size.width * scale, height: size.height * scale)
        scaler.frame = NSRect(x: (bounds.width - scaled.width) / 2, y: (bounds.height - scaled.height) / 2,
                              width: scaled.width, height: scaled.height)
        scaler.bounds = NSRect(origin: .zero, size: size)
        content.view.frame = scaler.bounds
        content.view.layoutSubtreeIfNeeded()
        if placedFor != bounds.size {
            placedFor = bounds.size
            content.select(content.selectedIndex, animated: false)
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        stop()
        guard window != nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.step() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func step() {
        // The Settings window is kept around after it's closed; don't animate a hidden one.
        guard let content, window?.isVisible == true,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        content.select((content.selectedIndex + 1) % windows.count)
    }

    /// Decodes the image at no more than `maxPixels` on its long side. Wallpapers are often 5K or more,
    /// which would be tens of megabytes decoded in full.
    static func thumbnail(of url: URL, maxPixels: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private static func wallpaperImage() -> CGImage? {
        if let screen = NSScreen.main, let url = NSWorkspace.shared.desktopImageURL(for: screen),
           let image = thumbnail(of: url, maxPixels: 1400) {
            return image
        }
        let size = 256
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let gradient = CGGradient(colorsSpace: space,
                                        colors: [NSColor.systemIndigo.cgColor, NSColor.systemTeal.cgColor] as CFArray,
                                        locations: nil)
        else { return nil }
        context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size, y: size), options: [])
        return context.makeImage()
    }
}
