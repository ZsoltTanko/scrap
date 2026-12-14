import XCTest
@testable import ScrapCore

final class PadStoreTests: XCTestCase {
    var dir: URL!
    var store: PadStore!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        store = try PadStore(folder: dir)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    func testFixedSlots() {
        XCTAssertEqual(store.list().map(\.number), Array(1...7))
        XCTAssertTrue(store.list().allSatisfy(\.isEmpty))
        XCTAssertNil(store.pad(0))
        XCTAssertNil(store.pad(8))
        XCTAssertEqual(store.pad(3)?.url.lastPathComponent, "3.md")
    }

    func testWriteReadClear() throws {
        let pad = store.pad(2)!
        XCTAssertEqual(try store.read(pad), "", "missing file reads as empty")
        try store.write("# Héllo\nbody", to: pad)
        XCTAssertEqual(try store.read(pad), "# Héllo\nbody")
        XCTAssertEqual(store.list()[1].preview, "Héllo")
        try store.clear(pad)
        XCTAssertTrue(store.list()[1].isEmpty)
    }

    func testCountIsClamped() throws {
        XCTAssertEqual(try PadStore(folder: dir, count: 0).count, 1)
        XCTAssertEqual(try PadStore(folder: dir, count: 500).count, Config.maxPads)
    }

    func testLoweringCountKeepsFiles() throws {
        try store.write("keep", to: store.pad(7)!)
        let small = try PadStore(folder: dir, count: 3)
        XCTAssertEqual(small.list().count, 3)
        XCTAssertEqual(try store.read(store.pad(7)!), "keep")
        XCTAssertEqual(try PadStore(folder: dir, count: 7).list()[6].preview, "keep")
    }

    func testDefaultFolderUsesICloudWhenPresent() throws {
        let home = dir.appendingPathComponent("home")
        XCTAssertEqual(Config.defaultFolder(home: home).path, home.appendingPathComponent("Documents/scrap").path)
        try FileManager.default.createDirectory(at: home.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs"), withIntermediateDirectories: true)
        XCTAssertTrue(Config.defaultFolder(home: home).path.hasSuffix("CloudDocs/scrap"))
    }

    func testSettings() throws {
        let suite = "scrap-tests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let home = dir.appendingPathComponent("home")
        XCTAssertEqual(Config.padCount(defaults: defaults), 7)
        XCTAssertEqual(Config.folder(defaults: defaults, home: home), Config.defaultFolder(home: home))
        Config.setPadCount(12, defaults: defaults)
        XCTAssertEqual(Config.padCount(defaults: defaults), 12)
        Config.setPadCount(1000, defaults: defaults)
        XCTAssertEqual(Config.padCount(defaults: defaults), Config.maxPads)
        Config.setPadCount(0, defaults: defaults)
        XCTAssertEqual(Config.padCount(defaults: defaults), 1)
        Config.setFolder(home.appendingPathComponent("elsewhere"), defaults: defaults)
        XCTAssertEqual(Config.folder(defaults: defaults, home: home).lastPathComponent, "elsewhere")
        XCTAssertEqual(Config.padCount(defaults: defaults), 1, "saving the folder keeps the pad count")
        Config.setFolder(nil, defaults: defaults)
        XCTAssertEqual(Config.folder(defaults: defaults, home: home), Config.defaultFolder(home: home))
    }
}
