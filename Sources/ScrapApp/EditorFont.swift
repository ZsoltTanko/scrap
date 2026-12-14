import AppKit

/// The fonts the editor uses. Prose can be the proportional system font (like Tot's rich text) or a monospaced one;
/// code and raw text are always monospaced.
enum EditorFont {
    static let defaultSize: Double = 14
    static let sizeRange: ClosedRange<Double> = 9...32
    /// The `fontFamily` setting that means the proportional system font. An empty value is the system monospaced font.
    static let systemFamily = "system"

    static func clamp(_ size: Double) -> CGFloat { CGFloat(min(max(size, sizeRange.lowerBound), sizeRange.upperBound)) }

    /// The font for prose: "system" is proportional, "" is monospaced, anything else is an installed family.
    static func font(size: Double, family: String) -> NSFont {
        let pt = clamp(size)
        if family == systemFamily { return .systemFont(ofSize: pt) }
        if !family.isEmpty, let font = NSFontManager.shared.font(withFamily: family, traits: [], weight: 5, size: pt) { return font }
        return .monospacedSystemFont(ofSize: pt, weight: .regular)
    }

    /// Always monospaced: the chosen family when it is a monospaced one, otherwise the system monospaced font.
    static func codeFont(size: Double, family: String) -> NSFont {
        let pt = clamp(size)
        if family != systemFamily, !family.isEmpty,
           let font = NSFontManager.shared.font(withFamily: family, traits: [], weight: 5, size: pt), font.isFixedPitch { return font }
        return .monospacedSystemFont(ofSize: pt, weight: .regular)
    }

    private static var savedSize: Double { UserDefaults.standard.object(forKey: "fontSize") as? Double ?? defaultSize }
    private static var savedFamily: String { UserDefaults.standard.string(forKey: "fontFamily") ?? systemFamily }

    /// The prose font from the saved settings (used to size the window in columns and rows).
    static var current: NSFont { font(size: savedSize, family: savedFamily) }

    /// The width of one character cell: exactly the advance for monospaced fonts, the width of a "0" otherwise.
    static func cellWidth(_ font: NSFont) -> CGFloat { advance(of: "0", in: font) }

    static func advance(of text: String, in font: NSFont) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width
    }

    /// The line height setting: each line's height as a multiple of its font size, as in CSS. A font's own line height
    /// is about 1.2 times its size, the smallest choice, which packs the lines of a paragraph tight; 1.5 is what Notion
    /// and most text meant for reading use.
    static let defaultLineHeight: Double = 1.5
    static let lineHeightRange: ClosedRange<Double> = 1.2...2.0

    static func clampLineHeight(_ value: Double) -> CGFloat {
        CGFloat(min(max(value, lineHeightRange.lowerBound), lineHeightRange.upperBound))
    }

    /// The saved line height setting.
    static var currentLineHeight: CGFloat {
        clampLineHeight(UserDefaults.standard.object(forKey: "lineHeight") as? Double ?? defaultLineHeight)
    }

    /// The height of a line whose largest font is `size` points: `size` times `lineHeight`, rounded to a whole point, or
    /// `natural` (the height its fonts need) if that is more.
    static func lineHeight(forSize size: CGFloat, times lineHeight: CGFloat, natural: CGFloat) -> CGFloat {
        max((size * lineHeight).rounded(), natural)
    }

    /// The height of a line of `font`, at the saved line height unless another is given.
    static func lineHeight(for font: NSFont, times lineHeight: CGFloat = currentLineHeight, layoutManager: NSLayoutManager = NSLayoutManager()) -> CGFloat {
        self.lineHeight(forSize: font.pointSize, times: lineHeight, natural: layoutManager.defaultLineHeight(for: font))
    }

    /// How heavy bold text is. In a proportional font, Semibold: it reads clearly as bold next to regular text without
    /// darkening the page, as in Notion and Claude. In a monospaced font, one step above the system "Bold": there the
    /// bold trait gives only Semibold, which is barely heavier than regular.
    static func boldWeight(monospaced: Bool) -> NSFont.Weight { monospaced ? .heavy : .semibold }

    /// `font` made bold (at `boldWeight(monospaced:)`) and/or italic, optionally at another size. Keeps the family, and
    /// anything already applied (a bold font stays bold when italic is added).
    ///
    /// Three kinds of font need three approaches: the system monospaced font ignores a weight set on its descriptor, so
    /// it is rebuilt at the weight; the proportional system font takes the weight on its descriptor; an installed family
    /// (Menlo, ...) only has its regular and bold cuts, so it falls back to the ordinary bold trait.
    static func styled(_ font: NSFont, bold: Bool, italic: Bool, size: CGFloat? = nil) -> NSFont {
        let pt = size ?? font.pointSize
        let wantsItalic = italic || isItalic(font)
        func withItalic(_ f: NSFont) -> NSFont {
            guard wantsItalic, !isItalic(f) else { return f }
            return NSFont(descriptor: f.fontDescriptor.withSymbolicTraits(f.fontDescriptor.symbolicTraits.union(.italic)), size: pt) ?? f
        }

        if font.fontName.hasPrefix(".AppleSystemUIFontMonospaced") {
            let weight = bold ? boldWeight(monospaced: true) : NSFont.Weight(rawValue: self.weight(of: font))
            return withItalic(.monospacedSystemFont(ofSize: pt, weight: weight))
        }

        var descriptor = font.fontDescriptor
        if wantsItalic { descriptor = descriptor.withSymbolicTraits(descriptor.symbolicTraits.union(.italic)) }
        if bold {
            // Replace only the weight inside the traits dictionary, so the italic flag set above survives.
            var traits = descriptor.object(forKey: .traits) as? [NSFontDescriptor.TraitKey: Any] ?? [:]
            traits[.weight] = boldWeight(monospaced: font.isFixedPitch).rawValue
            descriptor = descriptor.addingAttributes([.traits: traits])
        }
        var result = NSFont(descriptor: descriptor, size: pt) ?? font
        if bold, !isBold(result) {
            result = NSFont(descriptor: result.fontDescriptor.withSymbolicTraits(result.fontDescriptor.symbolicTraits.union(.bold)), size: pt) ?? result
        }
        return result
    }

    /// The font's weight on the -1...1 scale NSFont uses (0 regular, about 0.4 bold, about 0.56 heavy).
    static func weight(of font: NSFont) -> CGFloat {
        let traits = font.fontDescriptor.object(forKey: .traits) as? [NSFontDescriptor.TraitKey: Any]
        return traits?[.weight] as? CGFloat ?? 0
    }

    /// Semibold or heavier counts as bold: it is the lightest weight bold text is given.
    static func isBold(_ font: NSFont) -> Bool {
        weight(of: font) >= NSFont.Weight.semibold.rawValue - 0.01 || font.fontDescriptor.symbolicTraits.contains(.bold)
    }
    static func isItalic(_ font: NSFont) -> Bool { font.fontDescriptor.symbolicTraits.contains(.italic) }

    /// Installed monospaced font families.
    static let families: [String] = NSFontManager.shared.availableFontFamilies.filter {
        NSFontManager.shared.font(withFamily: $0, traits: [], weight: 5, size: 12)?.isFixedPitch == true
    }
}
