import Foundation

/// A pad's title is a `# Title` heading on its first non-empty line. Tabs show it, and renaming a tab rewrites that line,
/// so the title lives in the Markdown file itself.
public enum PadTitle {
    /// The title, when the first non-empty line is a level-1 heading with some text.
    public static func title(of text: String) -> String? {
        guard let range = headingRange(in: text) else { return nil }
        let title = text[range].dropFirst(2).trimmingCharacters(in: .whitespaces)
        return title.isEmpty ? nil : title
    }

    /// `text` with its title set to `title`: the heading line is replaced, or added at the top when there is none.
    /// An empty title removes the heading line (and the blank line after it).
    public static func retitled(_ text: String, to title: String) -> String {
        let clean = title.split(whereSeparator: \.isNewline).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        if let range = headingRange(in: text) {
            guard clean.isEmpty else { return text.replacingCharacters(in: range, with: "# " + clean) }
            var end = range.upperBound
            for _ in 0..<2 {
                guard end < text.endIndex, text[end].isNewline else { break }
                end = text.index(after: end)
            }
            return String(text[..<range.lowerBound] + text[end...])
        }
        guard !clean.isEmpty else { return text }
        let isBlank = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return isBlank ? "# \(clean)\n" : "# \(clean)\n\n" + text
    }

    /// The first non-empty line, without its line break, when it is a `# ` heading.
    static func headingRange(in text: String) -> Range<String.Index>? {
        var start = text.startIndex
        while start < text.endIndex {
            let end = text[start...].firstIndex(where: \.isNewline) ?? text.endIndex
            let line = text[start..<end]
            if !line.trimmingCharacters(in: .whitespaces).isEmpty {
                return line.hasPrefix("# ") || line == "#" ? start..<end : nil
            }
            start = end < text.endIndex ? text.index(after: end) : end
        }
        return nil
    }
}
