import AppKit

/// Popover size measured in editor character cells, like a terminal's columns and rows.
enum WindowSize {
    static let defaultCols = 64
    static let defaultRows = 16
    /// The smallest size, and a top for the Settings steppers only: the window itself can be made as big as you like.
    static let colsRange = 30...999
    static let rowsRange = 8...999

    // Chrome around the text view: top bar, status line, two dividers and the text view's insets.
    private static let topBar: CGFloat = 34
    private static let statusLine: CGFloat = 24
    private static let dividers: CGFloat = 2
    private static let textInset: CGFloat = 12 // each side
    private static let linePadding: CGFloat = 5 // NSTextContainer lineFragmentPadding, each side

    static func contentSize(cols: Int, rows: Int) -> CGSize {
        let font = EditorFont.current
        let cell = EditorFont.cellWidth(font)
        let line = NSLayoutManager().defaultLineHeight(for: font)
        return CGSize(
            width: ceil(CGFloat(cols) * cell + 2 * (textInset + linePadding)),
            height: ceil(CGFloat(rows) * line + 2 * textInset + topBar + statusLine + dividers)
        )
    }

    /// The columns and rows whose window is closest to `size` (the inverse of `contentSize`), no smaller than the minimum.
    static func cells(forContentSize size: CGSize) -> (cols: Int, rows: Int) {
        let font = EditorFont.current
        let cell = EditorFont.cellWidth(font)
        let line = NSLayoutManager().defaultLineHeight(for: font)
        let cols = Int(((size.width - 2 * (textInset + linePadding)) / cell).rounded())
        let rows = Int(((size.height - 2 * textInset - topBar - statusLine - dividers) / line).rounded())
        return (max(cols, colsRange.lowerBound), max(rows, rowsRange.lowerBound))
    }

    /// `size` rounded to a whole number of columns and rows, as a terminal's window is.
    static func snapped(_ size: CGSize) -> CGSize {
        let cells = cells(forContentSize: size)
        return contentSize(cols: cells.cols, rows: cells.rows)
    }

    /// Remembers a size chosen by resizing the window, so the popover and the Settings steppers follow it.
    static func store(cols: Int, rows: Int, defaults: UserDefaults = .standard) {
        if defaults.object(forKey: "windowCols") as? Int != cols { defaults.set(cols, forKey: "windowCols") }
        if defaults.object(forKey: "windowRows") as? Int != rows { defaults.set(rows, forKey: "windowRows") }
    }

    static func current(_ defaults: UserDefaults = .standard) -> CGSize {
        let cols = defaults.object(forKey: "windowCols") as? Int ?? defaultCols
        let rows = defaults.object(forKey: "windowRows") as? Int ?? defaultRows
        return contentSize(cols: max(cols, colsRange.lowerBound), rows: max(rows, rowsRange.lowerBound))
    }

    /// The popover's size: the Settings size, cut down to fit the screen (macOS keeps a window on screen, but a popover
    /// bigger than the screen runs off it).
    static func popover(_ defaults: UserDefaults = .standard, screen: NSRect? = NSScreen.main?.visibleFrame) -> CGSize {
        var size = current(defaults)
        if let screen {
            size.width = min(size.width, screen.width * 0.95)
            size.height = min(size.height, screen.height * 0.9)
        }
        return size
    }
}
