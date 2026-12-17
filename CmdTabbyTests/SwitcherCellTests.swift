import AppKit
import Testing
@testable import CmdTabby

@MainActor
struct MemoryTests {
    @Test func dismissedPanelLetsGoOfItsViews() throws {
        let name = "CmdTabbyTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let panel = SwitcherPanel(preferences: Preferences(defaults: defaults))

        autoreleasepool {
            let item = WindowItem(id: 1, pid: 1, appName: "A", title: "t", isMinimized: false)
            panel.show(windows: [item], icons: [:], selected: 0)
            #expect(panel.contentView?.subviews.isEmpty == false)
            panel.dismiss()
        }
        #expect(!panel.isVisible)
        #expect(panel.contentView?.subviews.isEmpty ?? true)
    }

    @Test func wallpaperIsDecodedSmall() throws {
        let context = try #require(CGContext(data: nil, width: 4000, height: 2000, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let blank = try #require(context.makeImage())
        let png = try #require(NSBitmapImageRep(cgImage: blank).representation(using: .png, properties: [:]))
        let url = FileManager.default.temporaryDirectory.appending(path: "CmdTabbyTests-\(UUID().uuidString).png")
        try png.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let image = try #require(AppearancePreviewStage.thumbnail(of: url, maxPixels: 1400))
        #expect(image.width == 1400 && image.height == 700)
    }
}

@MainActor
struct SwitcherPanelTests {
    @Test(arguments: [ColorSchemeOverride.light, .dark])
    func solidBackgroundFollowsTheAppearanceOverride(scheme: ColorSchemeOverride) throws {
        let name = "CmdTabbyTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let preferences = Preferences(defaults: defaults)
        preferences.panelTheme = .solid
        preferences.colorScheme = scheme

        // Build the panel while the opposite appearance is current, so the result can't depend on the Mac's setting.
        let opposite = try #require(NSAppearance(named: scheme == .light ? .darkAqua : .aqua))
        let panel = SwitcherPanel(preferences: preferences)
        opposite.performAsCurrentDrawingAppearance {
            MainActor.assumeIsolated { panel.show(windows: [], icons: [:], selected: 0) }
        }
        defer { panel.orderOut(nil) }
        let view = try #require(panel.contentView)
        view.displayIfNeeded()

        let background = try #require(view.layer?.backgroundColor.flatMap(NSColor.init(cgColor:))?.usingColorSpace(.sRGB))
        #expect((background.brightnessComponent > 0.5) == (scheme == .light))
    }
}

@MainActor
struct SwitcherHitTestingTests {
    @Test func selectionIgnoresOutOfRangeIndexes() {
        var selection = Selection()
        selection.start(count: 3, reverse: false)
        selection.select(2)
        #expect(selection.index == 2)
        selection.select(3)
        selection.select(-1)
        #expect(selection.index == 2)
    }

    @Test(arguments: [LayoutStyle.strip, .list])
    func findsTheCellUnderAPoint(layout: LayoutStyle) throws {
        let name = "CmdTabbyTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let preferences = Preferences(defaults: defaults)
        preferences.panelTheme = .solid
        preferences.layoutStyle = layout
        let items = (1...3).map { WindowItem(id: UInt32($0), pid: 1, appName: "A", title: "t", isMinimized: false) }
        let content = SwitcherContent(preferences: preferences, windows: items, icons: [:],
                                      availableWidth: 2000, blending: .withinWindow)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: content.size),
                              styleMask: [.borderless], backing: .buffered, defer: true)
        window.contentView = content.view
        content.view.layoutSubtreeIfNeeded()

        func cells(in view: NSView) -> [SwitcherCell] {
            view.subviews.flatMap { sub in (sub as? SwitcherCell).map { [$0] } ?? cells(in: sub) }
        }
        let found = cells(in: content.view)
        #expect(found.count == 3)
        for (index, cell) in found.enumerated() {
            let frame = cell.convert(cell.bounds, to: content.view)
            #expect(content.index(at: NSPoint(x: frame.midX, y: frame.midY)) == index)
        }
        #expect(content.index(at: NSPoint(x: 1, y: 1)) == nil)
    }
}

@MainActor
final class SwitcherCellTests {
    private var windows: [NSWindow] = []
    private let style = CellStyle(font: .system, textScale: 1, radius: 26, showNames: true, showTitles: true,
                              titleAlignment: .center, labelPosition: .bottom, ellipsis: .end,
                              boldSelectedTitle: true, showStatusIcons: true)

    private func labels(in view: NSView) -> [NSTextField] {
        view.subviews.flatMap { sub in (sub as? NSTextField).map { [$0] } ?? labels(in: sub) }
    }

    private func laidOutCell(title: String, metrics: PanelMetrics) -> SwitcherCell {
        let item = WindowItem(id: 1, pid: 1, appName: "Rex", title: title, isMinimized: false)
        let cell = SwitcherCell.make(item: item, icon: nil, metrics: metrics, style: style)
        // Lay out inside a real (offscreen) window, like the panel does.
        let host = NSView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
        host.addSubview(cell)
        NSLayoutConstraint.activate([
            cell.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            cell.topAnchor.constraint(equalTo: host.topAnchor),
        ])
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: true)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        windows.append(window)
        return cell
    }

    @Test func longTitleStaysOnOneLineInsideTheTile() throws {
        let metrics = PanelMetrics(isList: false, icon: 96)
        let long = "zsh ~/Repos/personal/CmdTabby - app-icon task with a very very long name indeed"
        let cell = laidOutCell(title: long, metrics: metrics)

        let title = try #require(labels(in: cell).first { $0.stringValue.contains("zsh") })
        // Auto Layout constrains the alignment rect, which can differ slightly from the frame.
        #expect(title.alignmentRect(forFrame: title.frame).width <= metrics.cellWidth - 2 * PanelMetrics.stripLabelInset + 0.5)
        #expect(title.frame.width <= metrics.cellWidth, "the title must stay inside its tile")
        #expect(title.frame.width < 200, "a long title must be cut off, not shown in full")
        #expect(title.frame.height < 20, "a wrapped title would be several lines tall")
        #expect(cell.frame.size == CGSize(width: metrics.cellWidth, height: metrics.cellHeight))
    }

    @Test(arguments: [ColorSchemeOverride.light, .dark])
    func titleColorFollowsTheAppearanceOverride(scheme: ColorSchemeOverride) throws {
        let cell = laidOutCell(title: "Home", metrics: PanelMetrics(isList: false, icon: 96))
        let opposite = try #require(NSAppearance(named: scheme == .light ? .darkAqua : .aqua))
        cell.window?.appearance = scheme.appearance
        // Restyle while the other appearance is current, as happens when the override differs from macOS.
        opposite.performAsCurrentDrawingAppearance {
            MainActor.assumeIsolated { cell.setSelected(true, animated: false) }
        }

        let title = try #require(labels(in: cell).first { $0.stringValue.contains("Home") })
        let color = try #require((title.attributedStringValue.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor)?
            .usingColorSpace(.sRGB))
        #expect((color.brightnessComponent < 0.5) == (scheme == .light))
    }

    @Test func shortTitleIsNotStretched() throws {
        let metrics = PanelMetrics(isList: false, icon: 96)
        let cell = laidOutCell(title: "Home", metrics: metrics)
        let title = try #require(labels(in: cell).first { $0.stringValue.contains("Home") })
        #expect(title.frame.width < 60)
    }

    @Test func longTitleStaysOnOneLineInTheList() throws {
        let metrics = PanelMetrics(isList: true, icon: 96)
        let cell = laidOutCell(title: String(repeating: "very long title ", count: 12), metrics: metrics)
        let title = try #require(labels(in: cell).first { $0.stringValue.contains("very long") })
        #expect(title.frame.height < 20)
        #expect(title.frame.maxX <= metrics.listRowWidth)
    }
}
