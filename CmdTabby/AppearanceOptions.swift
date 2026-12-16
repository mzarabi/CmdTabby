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

enum SelectionStyle: String, PreferenceOption {
    /// A frosted plate that flows or slides from one icon to the next.
    case glass
    /// A soft halo in the app icon's own color.
    case glow
    /// The icon grows a little and casts a shadow.
    case lift

    var title: String { rawValue.capitalized }
}

/// How fast the glass selection pours from one icon to the next.
enum LiquidSpeed: String, PreferenceOption {
    case slow, normal, fast

    var title: String { rawValue.capitalized }

    /// Seconds from leaving the old icon until the water has settled around the new one.
    var duration: Double {
        switch self {
        case .slow: 1.2
        case .normal: 0.8
        case .fast: 0.55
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
