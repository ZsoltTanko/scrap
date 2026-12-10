import XCTest
import SwiftUI
@testable import ScrapApp
import ScrapCore

/// The narrow text column, scrolling past the last line, and dividers drawn as lines.
@MainActor
final class TextColumnTests: XCTestCase {
    private final class Box { var text = "" }
    private func find(_ v: NSView) -> ScrapTextView? { (v as? ScrapTextView) ?? v.subviews.lazy.compactMap(find).first }
    private func spin(_ seconds: Double = 0.3) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }

    /// An editor in a window `width` by `height`.
    private func editor(_ text: String, width: CGFloat, height: CGFloat = 300, wrap: Bool = true, narrow: Bool) throws -> (NSWindow, NSHostingView<EditorView>, ScrapTextView) {
        let box = Box()
        box.text = text
        let binding = Binding(get: { box.text }, set: { box.text = $0 })
        let host = NSHostingView(rootView: EditorView(text: binding, theme: Themes.all[0], fontSize: 14, fontFamily: "", wrap: wrap, narrowColumn: narrow))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        spin()
        return (window, host, try XCTUnwrap(find(host)))
    }

    // MARK: Narrow column

    func testANarrowColumnIsCentredInAWideView() throws {
        let (window, _, tv) = try editor("Some text that is long enough to wrap", width: 1200, narrow: true)
        defer { window.close() }
        let column = 14 * EditorView.narrowColumnWidth
        XCTAssertEqual(tv.textContainer!.size.width, column, accuracy: 1, "the text is the column's width")
        XCTAssertEqual(tv.textContainerInset.width, (tv.bounds.width - column) / 2, accuracy: 1, "with equal margins either side")
    }

    func testANarrowColumnFillsAViewNarrowerThanIt() throws {
        let (window, _, tv) = try editor("text", width: 400, narrow: true)
        defer { window.close() }
        XCTAssertEqual(tv.textContainerInset.width, ScrapTextView.sideInset)
        XCTAssertEqual(tv.textContainer!.size.width, tv.bounds.width - 2 * ScrapTextView.sideInset, accuracy: 0.5)
    }

    func testTheColumnFollowsTheWindowAndTheButton() throws {
        let (window, host, tv) = try editor("text", width: 400, narrow: true)
        defer { window.close() }
        window.setContentSize(NSSize(width: 1400, height: 300))
        host.layoutSubtreeIfNeeded()
        spin()
        let column = 14 * EditorView.narrowColumnWidth
        XCTAssertEqual(tv.textContainer!.size.width, column, accuracy: 1, "widening the window keeps the column")

        let binding = host.rootView.$text
        host.rootView = EditorView(text: binding, theme: Themes.all[0], fontSize: 14, fontFamily: "", wrap: true, narrowColumn: false)
        host.layoutSubtreeIfNeeded()
        spin()
        XCTAssertEqual(tv.textContainerInset.width, ScrapTextView.sideInset, "switched off, the text fills the view again")
        XCTAssertEqual(tv.textContainer!.size.width, tv.bounds.width - 2 * ScrapTextView.sideInset, accuracy: 0.5)
    }

    func testUnwrappedLinesIgnoreTheColumn() throws {
        let (window, _, tv) = try editor("text", width: 1200, wrap: false, narrow: true)
        defer { window.close() }
        XCTAssertEqual(tv.textContainerInset.width, ScrapTextView.sideInset)
    }

    // MARK: Scrolling past the end

    func testTheLastLineCanBeScrolledToTheTopOfTheView() throws {
        let text = (1...60).map { "line \($0)" }.joined(separator: "\n")
        let (window, host, tv) = try editor(text, width: 400, height: 300, narrow: false)
        defer { window.close() }
        let scroll = try XCTUnwrap(tv.enclosingScrollView)
        let layout = try XCTUnwrap(tv.layoutManager), container = try XCTUnwrap(tv.textContainer)
        layout.ensureLayout(for: container)
        spin()
        let used = layout.usedRect(for: container).height
        let line = layout.defaultLineHeight(for: EditorFont.font(size: 14, family: ""))
        XCTAssertEqual(tv.overscroll, scroll.contentSize.height - line - 2 * tv.textContainerInset.height, accuracy: 1, "a screenful of room below the text, less a line")
        XCTAssertEqual(tv.frame.height, used + 2 * tv.textContainerInset.height + tv.overscroll, accuracy: 1)

        // Scrolled to the bottom, the last line is at the top of the view.
        tv.scroll(NSPoint(x: 0, y: tv.frame.height - scroll.contentSize.height))
        let lastLine = layout.lineFragmentRect(forGlyphAt: layout.numberOfGlyphs - 1, effectiveRange: nil)
        let top = lastLine.minY + tv.textContainerOrigin.y - scroll.contentView.bounds.minY
        XCTAssertEqual(top, tv.textContainerInset.height, accuracy: 1)

        // A taller window gives more room.
        let before = tv.frame.height
        window.setContentSize(NSSize(width: 400, height: 500))
        host.layoutSubtreeIfNeeded()
        spin()
        XCTAssertEqual(tv.frame.height - before, 200, accuracy: 2)
    }

    func testAShortPadCanAlsoScrollItsLastLineUp() throws {
        let (window, _, tv) = try editor("one\ntwo", width: 400, height: 300, narrow: false)
        defer { window.close() }
        let scroll = try XCTUnwrap(tv.enclosingScrollView)
        XCTAssertGreaterThan(tv.frame.height, scroll.contentSize.height, "as in VS Code, even a short file scrolls")
    }

    // MARK: Dividers

    private func styled(_ text: String, caretAt caret: Int, markers: MarkerMode = .hide, raw: Bool = false) -> NSTextStorage {
        let storage = NSTextStorage(string: text)
        let style = MarkdownStyle(theme: Themes.all[0], baseFont: EditorFont.font(size: 14, family: ""), codeFont: EditorFont.codeFont(size: 14, family: ""),
                                  colorHighlights: true, markers: markers, raw: raw)
        let reveal = (text as NSString).paragraphRange(for: NSRange(location: caret, length: 0))
        MarkdownStyler.apply(MarkdownHighlighter.spans(in: text), to: storage, range: NSRange(location: 0, length: storage.length), reveal: reveal, style: style)
        return storage
    }

    func testADividerIsDrawnAsALineAwayFromTheCaret() {
        let storage = styled("above\n\n---\nbelow", caretAt: 0)
        XCTAssertNotNil(storage.attribute(.scrapRule, at: 7, effectiveRange: nil), "a line is drawn")
        XCTAssertEqual(storage.attribute(.foregroundColor, at: 7, effectiveRange: nil) as? NSColor, .clear, "in place of the dashes")
    }

    func testTheDashesShowWhileTheCaretIsOnTheDivider() {
        let storage = styled("above\n\n---\nbelow", caretAt: 8)
        XCTAssertNil(storage.attribute(.scrapRule, at: 7, effectiveRange: nil))
        XCTAssertNotEqual(storage.attribute(.foregroundColor, at: 7, effectiveRange: nil) as? NSColor, .clear)
    }

    func testDividersStayAsDashesWhereMarksAlwaysShow() {
        for storage in [styled("x\n\n---\n", caretAt: 0, markers: .dim), styled("x\n\n---\n", caretAt: 0, raw: true)] {
            XCTAssertNil(storage.attribute(.scrapRule, at: 3, effectiveRange: nil))
            XCTAssertNotEqual(storage.attribute(.foregroundColor, at: 3, effectiveRange: nil) as? NSColor, .clear)
        }
    }
}
