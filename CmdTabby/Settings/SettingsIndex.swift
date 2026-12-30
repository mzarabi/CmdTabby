import SwiftUI

struct SettingsItem: Hashable {
    let tab: SettingsTab
    let section: String
    let title: String
    var subtitle: String?
    var keywords = ""

    func matches(_ query: String) -> Bool {
        SettingsSearch.matches(query, in: [section, title, subtitle ?? "", keywords])
    }
}

enum SettingsSearch {
    /// Every word you typed has to start a word in the text, so "space" finds "Spaces" but not "monospaced".
    static func matches(_ query: String, in fields: [String]) -> Bool {
        let wanted = words(query)
        guard !wanted.isEmpty else { return true }
        let available = fields.flatMap(words)
        return wanted.allSatisfy { word in available.contains { $0.hasPrefix(word) } }
    }

    private static func words(_ text: String) -> [String] {
        text.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
    }
}

extension ContainerValues {
    @Entry var settingsItem: SettingsItem?
}

extension EnvironmentValues {
    @Entry var settingsQuery = ""
}

extension SettingsTab {
    func matches(_ query: String) -> Bool {
        titleMatches(query)
            || SettingsSearch.matches(query, in: [keywords])
            || SettingsItem.all.contains { $0.tab == self && $0.matches(query) }
    }

    func titleMatches(_ query: String) -> Bool {
        SettingsSearch.matches(query, in: [title])
    }
}

extension SettingsItem {
    static let accessibility = SettingsItem(
        tab: .general, section: "Permission", title: "Accessibility",
        keywords: "permission granted access needed to read windows and replace ⌘Tab system switcher")
    static let launchAtLogin = SettingsItem(
        tab: .general, section: "Startup", title: "Launch at login", keywords: "startup")
    static let appVisibility = SettingsItem(
        tab: .general, section: "Startup", title: "Show CmdTabby in",
        keywords: "dock menu bar hidden open again from finder spotlight get back to settings")
    static let hideFromScreenSharing = SettingsItem(
        tab: .general, section: "Privacy", title: "Hide from screen sharing",
        subtitle: "Keeps the switcher out of screenshots, recordings and shared screens.")

    static let switchWindows = SettingsItem(
        tab: .switcher, section: "Shortcuts", title: "Switch windows",
        subtitle: "Hold the modifiers and press the key again to move on. Add ⇧ to go backwards.",
        keywords: "shortcut keybind keybinding hotkey rebind must include ⌘ ⌥ ⌃ system app switcher while open close minimize hide quit arrows move esc cancel")
    static let frontAppWindows = SettingsItem(
        tab: .switcher, section: "Shortcuts", title: "Windows of the front app",
        subtitle: "Cycles only the windows of the app you're in.", keywords: "shortcut keybind hotkey rebind")
    static let showDelay = SettingsItem(
        tab: .switcher, section: "Opening", title: "Show delay",
        subtitle: "A quick tap switches straight away. Hold the modifiers longer than this to see the panel.",
        keywords: "tap hold panel milliseconds")
    static let selectOnHover = SettingsItem(
        tab: .switcher, section: "Mouse", title: "Select on hover",
        subtitle: "Clicking a window always switches to it.", keywords: "pointer click")
    static let sortOrder = SettingsItem(
        tab: .switcher, section: "Windows", title: "Sort by",
        subtitle: "Pinned apps always come first. Other orders start on the window after the one you're in.",
        keywords: "order recent")
    static let includeMinimized = SettingsItem(
        tab: .switcher, section: "Windows", title: "Include minimized windows")
    static let includeHiddenApps = SettingsItem(
        tab: .switcher, section: "Windows", title: "Include windows of hidden apps")
    static let includeWindowless = SettingsItem(
        tab: .switcher, section: "Windows", title: "Include apps without windows",
        subtitle: "Keeps running apps listed after you close their last window.", keywords: "closed running")
    static let spaceScope = SettingsItem(
        tab: .switcher, section: "Spaces", title: "Show windows from",
        keywords: "all spaces visible spaces current space desktop fullscreen display")
    static let instantSpaceSwitch = SettingsItem(
        tab: .switcher, section: "Spaces", title: "Switch Spaces instantly",
        subtitle: "Skips the slide animation. Uses private macOS features, so an update can break it.",
        keywords: "animation slide fast desktop")

    static let windowsEnabled = SettingsItem(
        tab: .windows, section: "Snapping", title: "Move windows with shortcuts",
        subtitle: "Halves, quarters and more for the window you're using.", keywords: "snap tile resize arrange")
    static let windowsRepeatAction = SettingsItem(
        tab: .windows, section: "Snapping", title: "Press again to",
        subtitle: "What pressing a half or quarter a second time does.",
        keywords: "repeat cycle sizes thirds quarters width display")
    static let dragSnap = SettingsItem(
        tab: .windows, section: "Drag to snap", title: "Snap windows by dragging",
        subtitle: "Drag a window by its title bar to an edge or corner (the top edge maximizes). Turn off macOS's own tiling in Desktop & Dock.",
        keywords: "drag edge corner tile half quarter maximize preview")
    static let pointerDrag = SettingsItem(
        tab: .windows, section: "Move and resize", title: "Move and resize with modifiers",
        subtitle: "Hold the keys and move the pointer over a window.", keywords: "drag mouse trackpad")
    static let pointerMove = SettingsItem(
        tab: .windows, section: "Move and resize", title: "Move", keywords: "drag modifiers keys")
    static let pointerResize = SettingsItem(
        tab: .windows, section: "Move and resize", title: "Resize", keywords: "drag modifiers keys size")
    static let pointerResizeMode = SettingsItem(
        tab: .windows, section: "Move and resize", title: "Resize from", keywords: "corner classic closest mode")
    static func windowShortcut(_ action: WindowAction) -> SettingsItem {
        SettingsItem(
            tab: .windows, section: "Shortcuts", title: action.title,
            keywords: "window hotkey keyboard snap tile")
    }

    static let theme = SettingsItem(
        tab: .appearance, section: "Look", title: "Theme",
        subtitle: "What the panel is made of.", keywords: "glass frosted solid")
    static let colorScheme = SettingsItem(
        tab: .appearance, section: "Look", title: "Appearance",
        subtitle: "Light or dark, regardless of macOS.", keywords: "dark light system")
    static let liquidSelection = SettingsItem(
        tab: .appearance, section: "Look", title: "Liquid animation",
        subtitle: "The glass flows to the next app like water. Off, it slides.", keywords: "selection")
    static let liquidSpeed = SettingsItem(
        tab: .appearance, section: "Look", title: "Liquid speed", subtitle: "How fast the water pours.")
    static let cornerRadius = SettingsItem(
        tab: .appearance, section: "Look", title: "Corner radius", keywords: "rounded")
    static let opacity = SettingsItem(
        tab: .appearance, section: "Look", title: "Opacity",
        subtitle: "Make the panel more see-through.", keywords: "transparent transparency")
    static let layout = SettingsItem(
        tab: .appearance, section: "Layout", title: "Layout",
        subtitle: "A strip of big icons, or one window per row.", keywords: "list strip grid")
    static let iconSize = SettingsItem(tab: .appearance, section: "Layout", title: "Icon size")
    static let itemSpacing = SettingsItem(tab: .appearance, section: "Layout", title: "Item spacing", keywords: "gap")
    static let position = SettingsItem(
        tab: .appearance, section: "Layout", title: "Position", keywords: "top bottom center")
    static let screen = SettingsItem(
        tab: .appearance, section: "Layout", title: "Screen", keywords: "display monitor pointer primary")
    static let textSize = SettingsItem(tab: .appearance, section: "Labels", title: "Text size")
    static let font = SettingsItem(tab: .appearance, section: "Labels", title: "Font", keywords: "typeface rounded monospaced")
    static let titleAlignment = SettingsItem(
        tab: .appearance, section: "Labels", title: "Title alignment",
        subtitle: "Where names and titles sit under each icon in the strip.")
    static let labelPosition = SettingsItem(
        tab: .appearance, section: "Labels", title: "Label position",
        subtitle: "Show names and titles above or below each icon in the strip.")
    static let ellipsisPosition = SettingsItem(
        tab: .appearance, section: "Labels", title: "Ellipsis position",
        subtitle: "Which part of a long title is shortened with an ellipsis.", keywords: "truncate")
    static let boldSelectedTitle = SettingsItem(
        tab: .appearance, section: "Labels", title: "Bold selected title",
        subtitle: "Make the highlighted item's title bold.")
    static let showStatusIcons = SettingsItem(
        tab: .appearance, section: "Labels", title: "Show status icons",
        subtitle: "Mark hidden and minimized windows with a small glyph before the title.")
    static let showAppNames = SettingsItem(tab: .appearance, section: "Labels", title: "Show app names")
    static let showWindowTitles = SettingsItem(
        tab: .appearance, section: "Labels", title: "Show window titles",
        subtitle: "Tells apart several windows of the same app.")
    static let resetAppearance = SettingsItem(
        tab: .appearance, section: "", title: "Reset appearance",
        subtitle: "Puts look, layout and text back to the defaults.", keywords: "defaults")

    static let all: [SettingsItem] = [
        accessibility, launchAtLogin, appVisibility, hideFromScreenSharing,
        switchWindows, frontAppWindows, showDelay, selectOnHover, sortOrder, includeMinimized, includeHiddenApps,
        includeWindowless, spaceScope, instantSpaceSwitch,
        windowsEnabled, windowsRepeatAction, dragSnap, pointerDrag, pointerMove, pointerResize, pointerResizeMode,
        theme, colorScheme, liquidSelection, liquidSpeed, cornerRadius, opacity,
        layout, iconSize, itemSpacing, position, screen,
        textSize, font, titleAlignment, labelPosition, ellipsisPosition, boldSelectedTitle, showStatusIcons,
        showAppNames, showWindowTitles, resetAppearance,
    ] + WindowAction.allCases.map { windowShortcut($0) }
}
