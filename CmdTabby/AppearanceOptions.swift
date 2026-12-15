import AppKit

enum PanelTheme: String, PreferenceOption {
    case glass, frosted, solid

    var title: String { rawValue.capitalized }
}

enum ColorSchemeOverride: String, PreferenceOption {
    case system, light, dark

    var title: String { rawValue.capitalized }

    /// `nil` follows macOS.
    var appearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

enum SelectionColor: String, PreferenceOption {
    case glass, system, white, blue, purple, pink, red, orange, green, graphite

    var title: String { self == .system ? "System accent" : rawValue.capitalized }

    /// A translucent, softly glowing ring instead of a solid colored one.
    var isGlass: Bool { self == .glass }

    var color: NSColor {
        switch self {
        case .glass: .white
        case .system: .controlAccentColor
        case .white: .white
        case .blue: .systemBlue
        case .purple: .systemPurple
        case .pink: .systemPink
        case .red: .systemRed
        case .orange: .systemOrange
        case .green: .systemGreen
        case .graphite: .systemGray
        }
    }
}

enum LayoutStyle: String, PreferenceOption {
    case strip, list

    var title: String { self == .strip ? "Strip of icons" : "List" }
}

enum PanelPosition: String, PreferenceOption {
    case top, center, bottom

    var title: String { rawValue.capitalized }
}

enum TextSize: String, PreferenceOption {
    case small, medium, large

    var title: String { rawValue.capitalized }

    var scale: CGFloat {
        switch self {
        case .small: 0.85
        case .medium: 1
        case .large: 1.2
        }
    }
}

enum TitleAlignment: String, PreferenceOption {
    case left, center, right

    var title: String { rawValue.capitalized }

    var textAlignment: NSTextAlignment {
        switch self {
        case .left: .left
        case .center: .center
        case .right: .right
        }
    }
}

enum LabelPosition: String, PreferenceOption {
    case bottom, top

    var title: String { rawValue.capitalized }
}

enum EllipsisPosition: String, PreferenceOption {
    case beginning, middle, end

    var title: String { rawValue.capitalized }

    var lineBreakMode: NSLineBreakMode {
        switch self {
        case .beginning: .byTruncatingHead
        case .middle: .byTruncatingMiddle
        case .end: .byTruncatingTail
        }
    }
}

enum FontDesign: String, PreferenceOption {
    case system, rounded, serif, monospaced

    var title: String { rawValue.capitalized }

    var design: NSFontDescriptor.SystemDesign {
        switch self {
        case .system: .default
        case .rounded: .rounded
        case .serif: .serif
        case .monospaced: .monospaced
        }
    }

    func font(size: CGFloat, weight: NSFont.Weight) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(design) else { return base }
        return NSFont(descriptor: descriptor, size: size) ?? base
    }
}
