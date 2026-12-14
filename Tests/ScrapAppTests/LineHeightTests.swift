import XCTest
import SwiftUI
@testable import ScrapApp
import ScrapCore

/// Every line is the line height setting (1.5 unless changed) times its font size, with the text centred in it.
@MainActor
final class LineHeightTests: XCTestCase {
    private func find(_ v: NSView) -> ScrapTextView? { (v as? ScrapTextView) ?? v.subviews.lazy.compactMap(find).first }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: "lineHeight")
    }

    private func view(_ text: String, family: String, rendered: Bool, lineHeight: Double) -> AnyView {
        AnyView(EditorView(text: .constant(text), theme: Themes.all[0], fontSize: 14, fontFamily: family, wrap: true, rendered: rendered, lineHeight: lineHeight)
            .frame(width: 520, height: 300))
    }

    private func editor(_ text: String, family: String = "system", rendered: Bool = true, lineHeight: Double = EditorFont.defaultLineHeight) throws -> (NSWindow, ScrapTextView) {
        let host = NSHostingView(rootView: view(text, family: family, rendered: rendered, lineHeight: lineHeight))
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

    func testAWindowRowIsOneLineAtTheSavedLineHeight() {
        func row() -> CGFloat { WindowSize.contentSize(cols: 40, rows: 11).height - WindowSize.contentSize(cols: 40, rows: 10).height }
        let size = EditorFont.current.pointSize
        XCTAssertEqual(row(), (size * 1.5).rounded(), accuracy: 1, "1.5 unless changed")
        UserDefaults.standard.set(2.0, forKey: "lineHeight")
        XCTAssertEqual(row(), (size * 2).rounded(), accuracy: 1)
    }

    // MARK: The setting

    func testTheSettingSetsEveryLinesHeight() throws {
        for (setting, expected) in [(2.0, 28.0), (1.8, 25), (1.2, 17)] {
            let (window, tv) = try editor("first line\nsecond\n", lineHeight: setting)
            defer { window.close() }
            XCTAssertEqual(heights(tv, ["first", "second"]), [expected, expected], "\(setting)")
            XCTAssertEqual(tv.layoutManager!.extraLineFragmentRect.height, expected, "the empty last line too, at \(setting)")
        }
    }

    func testTheSmallestIsTheFontsOwnHeight() throws {
        let (window, tv) = try editor("plain", lineHeight: EditorFont.lineHeightRange.lowerBound)
        defer { window.close() }
        XCTAssertEqual(heights(tv, ["plain"]), [tv.layoutManager!.defaultLineHeight(for: EditorFont.font(size: 14, family: "system"))])
    }

    func testChangingTheSettingLaysAnOpenPadOutAgain() throws {
        let text = "first line\nsecond\nthird"
        let (window, tv) = try editor(text)
        defer { window.close() }
        let before = tv.frame.height
        let host = try XCTUnwrap(window.contentView as? NSHostingView<AnyView>)
        host.rootView = view(text, family: "system", rendered: true, lineHeight: 2.0)
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        tv.layoutManager!.ensureLayout(for: tv.textContainer!)
        XCTAssertEqual(heights(tv, ["first", "second", "third"]), [28, 28, 28])
        XCTAssertGreaterThan(tv.frame.height, before, "the text view grows with its lines")
    }

    func testASavedValueOutsideTheRangeIsKeptInsideIt() {
        UserDefaults.standard.set(5.0, forKey: "lineHeight")
        XCTAssertEqual(EditorFont.currentLineHeight, 2.0)
        UserDefaults.standard.set(0.5, forKey: "lineHeight")
        XCTAssertEqual(EditorFont.currentLineHeight, 1.2, accuracy: 0.001)
        UserDefaults.standard.removeObject(forKey: "lineHeight")
        XCTAssertEqual(EditorFont.currentLineHeight, 1.5)
    }
}
