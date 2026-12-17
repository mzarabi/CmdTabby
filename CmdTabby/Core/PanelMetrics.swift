import CoreGraphics

/// Sizes of the switcher panel's cells, derived from the appearance settings.
/// Pure geometry, so it can be unit tested without any UI.
public struct PanelMetrics: Equatable {
    public var isList: Bool
    /// The strip's icon size in points. The list uses half of it.
    public var icon: CGFloat
    public var textScale: CGFloat
    public var showNames: Bool
    public var showTitles: Bool
    public var spacing: CGFloat

    public let padding: CGFloat = 22
    public let screenMargin: CGFloat = 60

    public init(isList: Bool, icon: CGFloat, textScale: CGFloat = 1, showNames: Bool = true,
                showTitles: Bool = true, spacing: CGFloat = 0) {
        self.isList = isList
        self.icon = icon
        self.textScale = textScale
        self.showNames = showNames
        self.showTitles = showTitles
        self.spacing = spacing
    }

    // MARK: Strip

    /// Room between a tile's edge and its contents, so the selection highlight doesn't hug the text.
    public static let stripInset: CGFloat = 14
    /// Gap between the icon and the labels, wide enough that the selection ring doesn't touch the name.
    public static let iconToLabelGap: CGFloat = 14
    /// Labels may use the tile's width minus this on each side, then truncate with "…".
    public static let stripLabelInset: CGFloat = 6

    public var stripCellWidth: CGFloat { icon + 36 }

    public var stripCellHeight: CGFloat {
        let labels = [showNames ? 17 * textScale : nil, showTitles ? 15 * textScale : nil].compactMap { $0 }
        guard !labels.isEmpty else { return Self.stripInset + icon + Self.stripInset }
        let gaps = CGFloat(labels.count - 1) * 4
        return Self.stripInset + icon + Self.iconToLabelGap + labels.reduce(0, +) + gaps + Self.stripInset
    }

    // MARK: List

    public var listIcon: CGFloat { icon / 2 }
    public var listRowWidth: CGFloat { 400 * textScale }

    public var listRowHeight: CGFloat {
        let text: CGFloat = (showNames && showTitles) ? 36 * textScale : 22 * textScale
        return max(listIcon, text) + 20
    }

    // MARK: Both

    public var cellWidth: CGFloat { isList ? listRowWidth : stripCellWidth }
    public var cellHeight: CGFloat { isList ? listRowHeight : stripCellHeight }

    /// Whether a selection highlight should slide between two cells: only to a neighbor. Wrapping around
    /// or changing rows would drag it across the other icons.
    public func slides(from: Int, to: Int, rowSizes: [Int]) -> Bool {
        guard abs(to - from) == 1 else { return false }
        guard !isList else { return true }
        // The higher of the two indices is on a new row exactly when a row ends just before it.
        var end = 0
        return !rowSizes.contains { size in
            end += size
            return end == max(from, to)
        }
    }

    /// How many cells fit on one row. The list is always one per row.
    public func itemsPerRow(availableWidth: CGFloat) -> Int {
        guard !isList else { return 1 }
        let usable = availableWidth - 2 * screenMargin - 2 * padding
        return max(1, Int((usable + spacing) / (cellWidth + spacing)))
    }

    /// How many cells go on each row: the fewest rows that hold them all, split as evenly as possible.
    /// When it doesn't divide, the earlier rows get one more.
    public static func rowSizes(count: Int, perRow: Int) -> [Int] {
        guard count > 0 else { return [] }
        let rows = (count + perRow - 1) / perRow
        return (0..<rows).map { count / rows + ($0 < count % rows ? 1 : 0) }
    }
}
