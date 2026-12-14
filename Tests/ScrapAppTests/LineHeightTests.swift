import XCTest
import SwiftUI
@testable import ScrapApp
import ScrapCore

/// Every line is 1.5 times its font size, with the text centred in it.
@MainActor
final class LineHeightTests: XCTestCase {
    private func find(_ v: NSView) -> ScrapTextView? { (v as? ScrapTextView) ?? v.subviews.lazy.compactMap(find).first }

    private func editor(_ text: String, family: String = "system", rendered: Bool = true) throws -> (NSWindow, ScrapTextView) {
        let host = NSHostingView(rootView: EditorView(text: .constant(text), theme: Themes.all[0], fontSize: 14, fontFamily: family, wrap: true, rendered: rendered)
            .frame(width: 520, height: 300))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 300), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let tv = try XCTUnwrap(find(host))
        tv.setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
        tv.layoutManager!.ensureLayout(for: tv.textContainer!)
        return (window, tv)
    }

    /// The heights of the lines holding each of `lines`, in order.
    private func heights(_ tv: NSTextView, _ lines: [String]) -> [CGFloat] {
        let layout = tv.layoutManager!, ns = tv.string as NSString
        return lines.map { needle in
            let glyph = layout.glyphIndexForCharacter(at: ns.range(of: needle).location)
            return layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil).height
        }
    }

    func testLinesAreOneAndAHalfTimesTheFontSizeInEveryMode() throws {
        for (family, rendered) in [("system", true), ("", true), ("system", false)] {
            let (window, tv) = try editor("first line\nsecond line\n\nfourth", family: family, rendered: rendered)
            defer { window.close() }
            XCTAssertEqual(heights(tv, ["first", "second", "fourth"]), [21, 21, 21], "\(family), rendered: \(rendered)")
            let blank = tv.layoutManager!.glyphIndexForCharacter(at: ("first line\nsecond line\n" as NSString).length)
            XCTAssertEqual(tv.layoutManager!.lineFragmentRect(forGlyphAt: blank, effectiveRange: nil).height, 21, "a blank line too")
        }
    }

    func testAHeadingLineIsOneAndAHalfTimesItsOwnSize() throws {
        let (window, tv) = try editor("# Head\nbody")
        defer { window.close() }
        XCTAssertEqual(heights(tv, ["Head", "body"]), [(14 * MarkdownStyle.headingScale[0] * 1.5).rounded(), 21])
    }

    func testTheEmptyLastLineIsAsTallAsTheOthers() throws {
        let (window, tv) = try editor("one\n")
        defer { window.close() }
        XCTAssertEqual(tv.layoutManager!.extraLineFragmentRect.height, 21)
    }

    func testTheTextIsCentredInTheAddedRoom() throws {
        let (window, tv) = try editor("plain words")
        defer { window.close() }
        // The same text laid out at the font's own line height.
        let storage = NSTextStorage(attributedString: tv.textStorage!)
        let plain = NSLayoutManager()
        storage.addLayoutManager(plain)
        let container = NSTextContainer(size: NSSize(width: 500, height: CGFloat.greatestFiniteMagnitude))
        plain.addTextContainer(container)
        plain.ensureLayout(for: container)
        let natural = plain.lineFragmentRect(forGlyphAt: 0, effectiveRange: nil).height
        let added = 21 - natural
        XCTAssertGreaterThan(added, 0, "the font's own line height is less than 1.5 times its size")
        XCTAssertEqual(tv.layoutManager!.location(forGlyphAt: 0).y, plain.location(forGlyphAt: 0).y + (added / 2).rounded(.down),
                       "the baseline moves down by half the added room")
    }

    func testAWindowRowIsOneLine() {
        let line = EditorFont.lineHeight(for: EditorFont.current)
        XCTAssertEqual(line, (EditorFont.current.pointSize * 1.5).rounded())
        XCTAssertEqual(WindowSize.contentSize(cols: 40, rows: 11).height - WindowSize.contentSize(cols: 40, rows: 10).height, line, accuracy: 1)
    }
}
