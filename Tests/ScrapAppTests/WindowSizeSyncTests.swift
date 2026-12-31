import XCTest
@testable import ScrapApp
import ScrapCore

@MainActor
final class WindowSizeSyncTests: XCTestCase {
    private var home: URL!
    private var oldHome: String?
    private let keys = ["windowCols", "windowRows", "fontSize", "NSWindow Frame ScrapEditorWindow"]

    override func setUpWithError() throws {
        home = FileManager.default.temporaryDirectory.appendingPathComponent("scrap-size-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home.appendingPathComponent("pads"), withIntermediateDirectories: true)
        oldHome = getenv("HOME").map { String(cString: $0) }
        setenv("HOME", home.path, 1)
        usePads(in: home.appendingPathComponent("pads"))
        // Only one window at a time can save its frame under a name, and closed windows from other tests may still hold it.
        for window in NSApplication.shared.windows where window.frameAutosaveName == "ScrapEditorWindow" { window.setFrameAutosaveName("") }
        for key in keys { UserDefaults.standard.removeObject(forKey: key) }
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
        // Moved and resized by hand, to a size that isn't a whole number of cells.
        let cells = WindowSize.contentSize(cols: 40, rows: 20)
        var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: CGSize(width: cells.width + 3, height: cells.height - 4)))
        frame.origin = NSPoint(x: 150, y: 120)
        window.setFrame(frame, display: false)
        controller.windowDidEndLiveResize(Notification(name: NSWindow.didEndLiveResizeNotification, object: window))
        XCTAssertFalse(controller.windowShouldClose(window), "the close button and ⌘W only hide it")
        XCTAssertFalse(controller.isVisible)
        controller.show()
        XCTAssertTrue(controller.isVisible)
        XCTAssertEqual(window.frame, frame, "it comes back where it was, at the same size")
    }

    func testRelaunchingKeepsTheExactSizeTheWindowWasDraggedTo() {
        let (controller, window) = shownController()
        let cells = WindowSize.contentSize(cols: 40, rows: 20)
        let dragged = CGSize(width: cells.width + 3, height: cells.height - 4)
        resize(window, to: dragged)
        controller.windowDidEndLiveResize(Notification(name: NSWindow.didEndLiveResizeNotification, object: window))
        relinquishFrameName(of: window)

        let (_, relaunched) = shownController()
        defer { relaunched.close() }
        XCTAssertEqual(contentSize(relaunched), dragged, "not rounded to whole columns and rows")
    }

    func testRelaunchingAfterFillingTheScreenGoesBackToTheSettingsSize() {
        let (_, window) = shownController()
        let settings = WindowSize.current()
        resize(window, to: CGSize(width: settings.width + 333, height: settings.height + 111))
        relinquishFrameName(of: window)

        let (_, relaunched) = shownController()
        defer { relaunched.close() }
        XCTAssertEqual(contentSize(relaunched), settings)
    }

    private func resize(_ window: NSWindow, to size: CGSize) {
        window.setFrame(NSRect(origin: window.frame.origin, size: window.frameRect(forContentRect: NSRect(origin: .zero, size: size)).size), display: false)
    }

    /// Saves the window's frame and frees the name it is saved under, which only one window at a time can use, so that
    /// the next window built picks the frame up as it does after a relaunch.
    private func relinquishFrameName(of window: NSWindow) {
        window.saveFrame(usingName: window.frameAutosaveName)
        window.setFrameAutosaveName("")
        window.close()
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

    func testTheSmallestSizeFollowsTheFont() {
        let (controller, window) = shownController()
        defer { window.close() }
        UserDefaults.standard.set(20.0, forKey: "fontSize")
        controller.applySettings()
        XCTAssertEqual(window.contentMinSize, WindowSize.contentSize(cols: WindowSize.colsRange.lowerBound, rows: WindowSize.rowsRange.lowerBound))
    }

    // MARK: Resizing the window drives Settings

    func testResizingTheWindowKeepsItsExactSizeAndWritesTheNearestColumnsAndRowsBack() {
        let (controller, window) = shownController()
        defer { window.close() }
        let wanted = WindowSize.contentSize(cols: 100, rows: 30)
        // What the user drags to: close to 100 x 30, but not exactly on a cell boundary.
        let dragged = CGSize(width: wanted.width + 3, height: wanted.height - 5)
        resize(window, to: dragged)
        controller.windowDidEndLiveResize(Notification(name: NSWindow.didEndLiveResizeNotification, object: window))
        XCTAssertEqual(UserDefaults.standard.integer(forKey: "windowCols"), 100)
        XCTAssertEqual(UserDefaults.standard.integer(forKey: "windowRows"), 30)
        controller.applySettings()
        XCTAssertEqual(contentSize(window), dragged, "writing them back doesn't move the window")
    }

    func testLettingGoOfAnEdgeDoesNotMoveTheWindowWhenSavingTheSizeAppliesSettings() {
        let (controller, window) = shownController()
        defer { window.close() }
        // The app applies its settings on every change to them, so also between saving the columns and the rows.
        let observer = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { controller.applySettings() }
        }
        defer { NotificationCenter.default.removeObserver(observer) }
        let cells = WindowSize.contentSize(cols: 60, rows: 15)
        let dragged = CGSize(width: cells.width - 3, height: cells.height + 2)
        resize(window, to: dragged)
        controller.windowDidEndLiveResize(Notification(name: NSWindow.didEndLiveResizeNotification, object: window))
        XCTAssertEqual(contentSize(window), dragged)
        XCTAssertEqual(UserDefaults.standard.integer(forKey: "windowCols"), 60)
        XCTAssertEqual(UserDefaults.standard.integer(forKey: "windowRows"), 15)
    }

    func testTheWindowCanBeMadeBiggerThanTheScreen() {
        let (_, window) = shownController()
        defer { window.close() }
        let screen = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1440, height: 900)
        let huge = CGSize(width: screen.width * 1.5, height: screen.height * 1.5)
        XCTAssertGreaterThan(window.contentMaxSize.width, huge.width, "dragging an edge isn't held to a share of the screen")
        XCTAssertGreaterThan(window.contentMaxSize.height, huge.height)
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
