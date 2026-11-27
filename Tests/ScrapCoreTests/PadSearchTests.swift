import XCTest
@testable import ScrapCore

final class PadSearchTests: XCTestCase {
    private func search(_ q: String, _ pads: [String]) -> SearchResult {
        var list: [(number: Int, text: String)] = []
        for (i, t) in pads.enumerated() { list.append((i + 1, t)) }
        return PadSearch.search(q, in: list)
    }

    func testEmptyQueryFindsNothing() {
        XCTAssertEqual(search("  ", ["hello"]), .empty)
        XCTAssertEqual(search("x", []), .empty)
    }

    func testLineByLineListsEveryMatchInOrderEachOnItsOwnLine() {
        let pad = "# Groceries\n- oat milk\n- eggs\n- milk chocolate\n- almond milk\n- milk for the cat"
        let result = PadSearch.search("milk", in: [(1, pad)], lineByLine: true)
        XCTAssertEqual(result.hits.map(\.line), [2, 4, 5, 6], "in the order the lines come, not best first")
        XCTAssertEqual(result.hits.map(\.text), ["- oat milk", "- milk chocolate", "- almond milk", "- milk for the cat"],
                       "only the line itself, not its neighbours")
        XCTAssertEqual((result.hits[0].text as NSString).substring(with: result.hits[0].matches[0]), "milk")
        XCTAssertEqual((pad as NSString).substring(with: result.hits[3].target), "milk", "the target is still in the pad's own text")
        XCTAssertEqual(PadSearch.search("milk", in: [(1, pad)]).hits.count, PadSearch.hitsPerPad, "best first, a few per pad")
    }

    func testLineByLineCutsALongLineInsideTheLine() {
        let long = String(repeating: "word ", count: 30) + "needle" + String(repeating: " word", count: 30)
        let hit = PadSearch.search("needle", in: [(1, "before\n" + long + "\nafter")], lineByLine: true).hits[0]
        XCTAssertTrue(hit.text.hasPrefix("…") && hit.text.hasSuffix("…"))
        XCTAssertFalse(hit.text.contains("before") || hit.text.contains("after"), "nothing from the other lines")
    }

    func testFindsTextCaseAndAccentInsensitively() {
        let r = search("CAFE", ["Meet at the café\nnothing"])
        XCTAssertEqual(r.hits.count, 1)
        XCTAssertEqual(r.hits[0].line, 1)
        XCTAssertFalse(r.isClosest)
    }

    func testAllWordsMustBeOnTheLine() {
        let r = search("milk eggs", ["milk and eggs\nonly milk here"])
        XCTAssertEqual(r.hits.map(\.line), [1])
        XCTAssertFalse(r.isClosest)
    }

    func testWholeWordsRankAboveWordPartsAbovePartsInside() {
        let r = search("cat", ["concatenate\ncatalog\nthe cat sat"])
        XCTAssertEqual(r.hits.map(\.line), [3, 2, 1])
    }

    func testTypoStillFindsTheWordAndSaysClosest() {
        let r = search("recipie", ["a good recipe for soup"])
        XCTAssertEqual(r.hits.count, 1)
        XCTAssertTrue(r.isClosest)
        XCTAssertEqual(r.hits[0].matches.count, 1)
    }

    func testSwappedLettersCountAsOneTypo() {
        XCTAssertEqual(search("teh", ["teh"]).hits.count, 1)
        XCTAssertFalse(search("frist", ["the first one"]).hits.isEmpty)
    }

    func testShortWordsAreNotTypoMatched() {
        XCTAssertTrue(search("cot", ["cat"]).hits.isEmpty)
    }

    func testPartialLinesAreOfferedAsClosestWhenNothingHasEveryWord() {
        let r = search("milk bread", ["only milk here"])
        XCTAssertEqual(r.hits.count, 1)
        XCTAssertTrue(r.isClosest)
    }

    func testExactMatchesHideTypoOnes() {
        let r = search("recipe", ["recipe", "recipie"])
        XCTAssertEqual(r.hits.map(\.pad), [1])
        XCTAssertFalse(r.isClosest)
    }

    func testCapsHitsPerPad() {
        let r = search("x", [String(repeating: "x line\n", count: 10)])
        XCTAssertEqual(r.hits.count, 3)
    }

    func testTargetPointsAtTheMatchInThePad() {
        let text = "first\nsecond has needle in it"
        let r = search("needle", [text])
        let t = r.hits[0].target
        XCTAssertEqual((text as NSString).substring(with: t), "needle")
        XCTAssertEqual(r.hits[0].line, 2)
    }

    func testIndentationIsTrimmedAndMatchRangesFollow() {
        let hit = search("milk", ["    - buy milk"]).hits[0]
        XCTAssertEqual(hit.text, "- buy milk")
        XCTAssertEqual((hit.text as NSString).substring(with: hit.matches[0]), "milk")
    }

    func testSnippetRunsAcrossLineBreaksAndCollapsesWhitespace() {
        let hit = search("needle", ["before it\n\n   the needle here\nand after"]).hits[0]
        XCTAssertEqual(hit.text, "before it the needle here and after")
        XCTAssertEqual((hit.text as NSString).substring(with: hit.matches[0]), "needle")
        XCTAssertEqual(hit.line, 3)
    }

    func testSnippetIsCroppedWithEllipses() {
        let text = String(repeating: "lorem ipsum ", count: 20) + "needle" + String(repeating: " dolor", count: 30)
        let hit = search("needle", [text]).hits[0]
        XCTAssertTrue(hit.text.hasPrefix("…"))
        XCTAssertTrue(hit.text.hasSuffix("…"))
        XCTAssertLessThan(hit.text.count, 140)
        XCTAssertEqual((hit.text as NSString).substring(with: hit.matches[0]), "needle")
    }

    func testAllMatchesOnTheLineAreMarkedInTheSnippet() {
        let hit = search("milk eggs", ["buy milk and eggs\nmore"]).hits[0]
        XCTAssertEqual(hit.matches.map { (hit.text as NSString).substring(with: $0) }, ["milk", "eggs"])
    }

    func testEditDistance() {
        XCTAssertEqual(PadSearch.editDistance("kitten", "sitting"), 3)
        XCTAssertEqual(PadSearch.editDistance("ab", "ba"), 1)
        XCTAssertEqual(PadSearch.editDistance("", "abc"), 3)
    }

    func testSomeoneStillTypingFindsTheLongerWord() {
        XCTAssertFalse(search("grocer", ["grocery list"]).hits.isEmpty)
    }

    func testResultsAreRankedByRelevanceThenPad() {
        let r = search("tea", ["steam tea", "tea"])
        XCTAssertEqual(r.hits.first?.pad, 2)
    }
}
