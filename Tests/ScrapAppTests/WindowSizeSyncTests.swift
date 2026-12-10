import XCTest
@testable import ScrapApp
import ScrapCore

@MainActor
final class WindowSizeSyncTests: XCTestCase {
    private var home: URL!
    private var oldHome: String?
    private let keys = ["windowCols", "windowRows", "fontSize", "sayHiDone"]

    override func setUpWithError() throws {
        home = FileManager.default.temporaryDirectory.appendingPathComponent("scrap-size-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home.appendingPathComponent("pads"), withIntermediateDirectories: true)
        oldHome = getenv("HOME").map { String(cString: $0) }
        setenv("HOME", home.path, 1)
        try Config.save(Config.File(folder: home.appendingPathComponent("pads").path, pads: 7), home: home)
        for key in keys { UserDefaults.standard.removeObject(forKey: key) }
        UserDefaults.standard.set(true, forKey: "sayHiDone")
    }

    override func tearDownWithError() throws {
        if let oldHome { setenv("HOME", oldHome, 1) }
        for key in keys { UserDefaults.standard.removeObject(forKey: key) }
        try? FileManager.default.removeItem(at: home)
    }

    private func contentSize(_ window: NSWindow) -> CGSize { window.contentRect(forFrameRect: window.frame).size }

    private func shownController() -> (EditorWindowController, NSWindow) {
        let controller = EditorWindowController(model: EditorModel())
        controller.show()
        return (controller, controller.window!)
    }

    // MARK: Hiding and showing

    func testClosingAndReopeningKeepsTheSizeAndPlace() {
        let (controller, window) = shownController()
        defer { window.close() }
        // Moved and resized by hand (to whole cells, as dragging an edge does).
        var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: WindowSize.contentSize(cols: 40, rows: 20)))
        frame.origin = NSPoint(x: 150, y: 120)
        window.setFrame(frame, display: false)
        controller.windowDidEndLiveResize(Notification(name: NSWindow.didEndLiveResizeNotification, object: window))
        XCTAssertFalse(controller.windowShouldClose(window), "the close button and ⌘W only hide it")
        XCTAssertFalse(controller.isVisible)
        controller.show()
        XCTAssertTrue(controller.isVisible)
        XCTAssertEqual(window.frame, frame, "it comes back where it was, at the same size")
    }

    // MARK: The arithmetic

    func testColumnsAndRowsRoundTripThroughASize() {
        // (A size cut down to fit a small screen isn't a whole number of cells, so only sizes that fit are checked.)
        let screen = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1440, height: 900)
        for (cols, rows) in [(64, 16), (30, 8), (100, 40), (120, 25)] {
            let size = WindowSize.contentSize(cols: cols, rows: rows)
            if size.width >= screen.width * 0.9 || size.height >= screen.height * 0.85 { continue }
            let back = WindowSize.cells(forContentSize: size)
            let again = WindowSize.contentSize(cols: back.cols, rows: back.rows)
            XCTAssertEqual(again.width, size.width, accuracy: 0.5, "\(cols)x\(rows)")
            XCTAssertEqual(again.height, size.height, accuracy: 0.5, "\(cols)x\(rows)")
        }
    }

    func testSnappingGoesToTheNearestWholeCellAndStaysInRange() {
        let exact = WindowSize.contentSize(cols: 80, rows: 20)
        let snapped = WindowSize.snapped(CGSize(width: exact.width + 3, height: exact.height - 4))
        XCTAssertEqual(snapped.width, exact.width, accuracy: 0.5)
        XCTAssertEqual(snapped.height, exact.height, accuracy: 0.5)
        let tiny = WindowSize.cells(forContentSize: CGSize(width: 10, height: 10))
        XCTAssertEqual(tiny.cols, WindowSize.colsRange.lowerBound)
        XCTAssertEqual(tiny.rows, WindowSize.rowsRange.lowerBound)
    }

    // MARK: Settings drive the window

    func testChangingColumnsAndRowsResizesTheDetachedWindow() {
        let (controller, window) = shownController()
        defer { window.close() }
        XCTAssertEqual(contentSize(window).width, WindowSize.current().width, accuracy: 1, "starts at the Settings size")
        let topLeft = NSPoint(x: window.frame.minX, y: window.frame.maxY)

        UserDefaults.standard.set(90, forKey: "windowCols")
        UserDefaults.standard.set(24, forKey: "windowRows")
        controller.applySettings()
        XCTAssertEqual(contentSize(window).width, WindowSize.current().width, accuracy: 1)
        XCTAssertEqual(contentSize(window).height, WindowSize.current().height, accuracy: 1)
        XCTAssertEqual(window.frame.minX, topLeft.x, accuracy: 0.5, "the top-left corner stays put")
        XCTAssertEqual(window.frame.maxY, topLeft.y, accuracy: 0.5)
    }

    func testChangingTheFontSizeAlsoMovesTheWindowToTheNewSize() {
        let (controller, window) = shownController()
        defer { window.close() }
        let before = contentSize(window)
        UserDefaults.standard.set(20.0, forKey: "fontSize")
        controller.applySettings()
        XCTAssertGreaterThan(contentSize(window).width, before.width + 20, "the same columns are wider in a bigger font")
        XCTAssertEqual(contentSize(window).width, WindowSize.current().width, accuracy: 1)
    }

    // MARK: Resizing the window drives Settings

    func testResizingTheWindowSnapsAndWritesTheColumnsAndRowsBack() {
        let (controller, window) = shownController()
        defer { window.close() }
        let wanted = WindowSize.contentSize(cols: 100, rows: 30)
        // What the user drags to: close to 100 x 30, but not exactly on a cell boundary.
        let dragged = window.frameRect(forContentRect: NSRect(origin: .zero, size: CGSize(width: wanted.width + 4, height: wanted.height - 5))).size
        let snappedFrame = controller.snapped(window, frameSize: dragged)
        window.setFrame(NSRect(origin: window.frame.origin, size: snappedFrame), display: false)
        XCTAssertEqual(contentSize(window).width, wanted.width, accuracy: 0.5, "snapped to the cell grid")

        controller.windowDidEndLiveResize(Notification(name: NSWindow.didEndLiveResizeNotification, object: window))
        XCTAssertEqual(UserDefaults.standard.integer(forKey: "windowCols"), 100)
        XCTAssertEqual(UserDefaults.standard.integer(forKey: "windowRows"), 30)
        // The popover reads the same numbers, so both are the same size.
        XCTAssertEqual(WindowSize.current().width, contentSize(window).width, accuracy: 0.5)
        XCTAssertEqual(WindowSize.current().height, contentSize(window).height, accuracy: 0.5)
    }

    func testTheWindowCanBeMadeBiggerThanTheScreen() {
        let (controller, window) = shownController()
        defer { window.close() }
        let screen = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1440, height: 900)
        let huge = CGSize(width: screen.width * 1.5, height: screen.height * 1.5)
        let proposed = window.frameRect(forContentRect: NSRect(origin: .zero, size: huge)).size
        let allowed = window.contentRect(forFrameRect: NSRect(origin: .zero, size: controller.snapped(window, frameSize: proposed))).size
        XCTAssertGreaterThan(allowed.width, screen.width, "dragging an edge isn't held to a share of the screen")
        XCTAssertGreaterThan(allowed.height, screen.height)
        XCTAssertGreaterThan(WindowSize.cells(forContentSize: huge).cols, 200, "nor to a number of columns")
    }

    func testTheSizeMacOSGivesTheWindowStaysWhenAnotherSettingChanges() {
        let (controller, window) = shownController()
        defer { window.close() }
        // Filling the screen or tiling sets the frame directly, at a size that isn't a whole number of cells.
        let filled = CGSize(width: WindowSize.current().width + 333, height: WindowSize.current().height + 111)
        window.setFrame(NSRect(origin: window.frame.origin, size: window.frameRect(forContentRect: NSRect(origin: .zero, size: filled)).size), display: false)
        UserDefaults.standard.set(true, forKey: "narrowColumn")
        controller.applySettings()
        UserDefaults.standard.removeObject(forKey: "narrowColumn")
        XCTAssertEqual(contentSize(window).width, filled.width, accuracy: 0.5, "not snapped back to the Settings size")
        XCTAssertEqual(contentSize(window).height, filled.height, accuracy: 0.5)

        UserDefaults.standard.set(90, forKey: "windowCols")
        controller.applySettings()
        XCTAssertEqual(contentSize(window).width, WindowSize.current().width, accuracy: 1, "changing the size in Settings still moves it")
    }

    // MARK: Filling the screen

    private func doubleClickTopBar(of window: NSWindow) throws {
        func find(_ v: NSView) -> WindowDragHandle.DragView? { (v as? WindowDragHandle.DragView) ?? v.subviews.lazy.compactMap(find).first }
        let handle = try XCTUnwrap(find(try XCTUnwrap(window.contentView)), "the top bar's drag area")
        let event = try XCTUnwrap(NSEvent.mouseEvent(with: .leftMouseDown, location: handle.convert(NSPoint(x: 2, y: 2), to: nil), modifierFlags: [],
                                                     timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 2, pressure: 1))
        handle.mouseDown(with: event)
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
    }

    func testDoubleClickingTheTopBarFillsTheScreenAndAgainRestoresIt() throws {
        let (controller, window) = shownController()
        defer { window.close() }
        let before = window.frame
        let available = try XCTUnwrap(window.screen?.visibleFrame)
        try doubleClickTopBar(of: window)
        XCTAssertEqual(window.frame, available, "all of the screen apart from the menu bar and Dock, not cut down to whole columns")
        controller.applySettings()
        XCTAssertEqual(window.frame, available, "and it stays that way when settings are applied")
        try doubleClickTopBar(of: window)
        XCTAssertEqual(window.frame, before, "a second double-click puts it back")
    }

    func testTheTopBarIsDraggedOnlyByItsOwnHandler() {
        // If macOS also dragged it, the second click of a double-click would move the window once it had shrunk back.
        XCTAssertFalse(WindowDragHandle.DragView().mouseDownCanMoveWindow)
    }

    func testOnlyDraggingAnEdgeSnapsToWholeColumnsAndRows() {
        let (controller, window) = shownController()
        defer { window.close() }
        let odd = NSSize(width: 803, height: 517)
        XCTAssertEqual(controller.windowWillResize(window, to: odd), odd, "zooming, tiling and full screen get the size they ask for")
        XCTAssertNotEqual(controller.snapped(window, frameSize: odd), odd)
    }

    func testThePopoverIsCutDownToFitTheScreen() {
        UserDefaults.standard.set(900, forKey: "windowCols")
        UserDefaults.standard.set(400, forKey: "windowRows")
        let screen = NSRect(x: 0, y: 0, width: 1440, height: 900)
        let size = WindowSize.popover(screen: screen)
        XCTAssertLessThanOrEqual(size.width, screen.width)
        XCTAssertLessThanOrEqual(size.height, screen.height)
        XCTAssertGreaterThan(WindowSize.current().width, screen.width, "the window's own size is not cut down")
    }

    func testApplyingSettingsAfterAManualResizeLeavesTheWindowAlone() {
        let (controller, window) = shownController()
        defer { window.close() }
        let wanted = WindowSize.contentSize(cols: 80, rows: 20)
        window.setFrame(NSRect(origin: window.frame.origin, size: window.frameRect(forContentRect: NSRect(origin: .zero, size: wanted)).size), display: false)
        controller.windowDidEndLiveResize(Notification(name: NSWindow.didEndLiveResizeNotification, object: window))
        let frame = window.frame
        controller.applySettings()
        XCTAssertEqual(window.frame, frame, "already in step, so nothing moves")
    }
}
