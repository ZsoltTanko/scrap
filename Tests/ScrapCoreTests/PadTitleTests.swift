import XCTest
@testable import ScrapCore

final class PadTitleTests: XCTestCase {
    // MARK: Reading the title

    func testTheTitleIsALevelOneHeadingOnTheFirstLine() {
        XCTAssertEqual(PadTitle.title(of: "# Groceries\n- milk"), "Groceries")
        XCTAssertEqual(PadTitle.title(of: "\n\n#   Spaced out  \nmore"), "Spaced out", "blank lines before it are skipped")
        XCTAssertEqual(PadTitle.title(of: "# Windows\r\nline"), "Windows", "Windows line breaks")
    }

    func testOnlyTheFirstLineCounts() {
        XCTAssertNil(PadTitle.title(of: "intro\n# Later heading"), "a heading further down is not the title")
        XCTAssertNil(PadTitle.title(of: "## Subheading\ntext"), "a level-2 heading is not a title")
        XCTAssertNil(PadTitle.title(of: "#hashtag"), "no space, no heading")
        XCTAssertNil(PadTitle.title(of: "# \ntext"), "an empty heading is no title")
        XCTAssertNil(PadTitle.title(of: ""))
    }

    // MARK: Setting the title

    func testRetitlingReplacesTheHeadingAndKeepsTheRest() {
        XCTAssertEqual(PadTitle.retitled("# Old\n- milk\n", to: "New"), "# New\n- milk\n")
        XCTAssertEqual(PadTitle.retitled("\n# Old\nbody", to: "New"), "\n# New\nbody")
    }

    func testATitleIsAddedAboveTextThatHasNone() {
        XCTAssertEqual(PadTitle.retitled("- milk\n", to: "Groceries"), "# Groceries\n\n- milk\n")
        XCTAssertEqual(PadTitle.retitled("", to: "Ideas"), "# Ideas\n")
        XCTAssertEqual(PadTitle.retitled("  \n", to: "Ideas"), "# Ideas\n", "only whitespace counts as empty")
    }

    func testAnEmptyTitleRemovesTheHeadingAndTheBlankLineAfterIt() {
        XCTAssertEqual(PadTitle.retitled("# Groceries\n\n- milk\n", to: ""), "- milk\n")
        XCTAssertEqual(PadTitle.retitled("# Groceries\n- milk", to: "  "), "- milk")
        XCTAssertEqual(PadTitle.retitled("# Only", to: ""), "")
        XCTAssertEqual(PadTitle.retitled("no title", to: ""), "no title", "nothing to remove")
    }

    func testTitlesStayOnOneLine() {
        XCTAssertEqual(PadTitle.retitled("", to: "two\nlines"), "# two lines\n")
        XCTAssertEqual(PadTitle.title(of: PadTitle.retitled("body", to: "  Trimmed  ")), "Trimmed")
    }

    // MARK: Listing pads

    func testThePadListCarriesEachTitle() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = try PadStore(folder: dir)
        try store.write("# Groceries\n- milk", to: store.pad(2)!)
        try store.write("plain text", to: store.pad(3)!)
        let pads = store.list()
        XCTAssertEqual(pads[1].title, "Groceries")
        XCTAssertNil(pads[2].title)
        XCTAssertNil(pads[0].title, "an empty pad has none")
    }
}

final class SquintThemeTests: XCTestCase {
    func testSquintIsTheDefaultAndHasBothAppearances() {
        XCTAssertEqual(Themes.defaultFamily, "squint")
        XCTAssertEqual(Themes.theme(family: Themes.defaultFamily, dark: true).id, "squint-dark")
        XCTAssertEqual(Themes.theme(family: Themes.defaultFamily, dark: false).id, "squint-light")
        XCTAssertEqual(Themes.families.first?.name, "Squint", "listed first in Settings")
    }

    func testItMatchesSquintsDarkPanel() {
        let dark = Themes.theme(family: "squint", dark: true)
        XCTAssertEqual(dark.background, 0x1E1E1E, "the macOS dark window background")
        XCTAssertEqual(dark.color(.base), 0xDDDDDD, "the macOS label colour on it")
        for token in Token.allCases { XCTAssertNotNil(dark.colors[token], "\(token) has a colour") }
    }
}
