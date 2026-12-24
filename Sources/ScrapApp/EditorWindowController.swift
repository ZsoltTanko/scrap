import AppKit
import Combine
import SwiftUI

private struct WindowedKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// True when the editor is shown in its own window rather than the popover.
    var scrapWindowed: Bool {
        get { self[WindowedKey.self] }
        set { self[WindowedKey.self] = newValue }
    }
}

/// The detached editor: a normal, resizable window. Closing only hides it, so the hotkey, the menu bar icon and the Dock
/// icon can always bring it back with the same size and position.
@MainActor
final class EditorWindowController: NSObject, NSWindowDelegate {
    private let model: EditorModel
    private(set) var window: NSWindow?
    private var titleObserver: AnyCancellable?

    init(model: EditorModel) {
        self.model = model
    }

    var isVisible: Bool { window?.isVisible == true }
    var isKey: Bool { window?.isKeyWindow == true }
    var isFullScreen: Bool { window?.styleMask.contains(.fullScreen) == true }

    /// Shows the window; with `pointer` (the global mouse location) it is moved so the pointer is in its top bar.
    func show(near pointer: NSPoint? = nil, screens: [PointerPlacement.Screen] = PointerPlacement.currentScreens) {
        let window = ensureWindow()
        hidesAfterFullScreen = false
        applySettings(to: window)
        if let pointer, !isFullScreen {
            window.setFrame(PointerPlacement.frame(size: window.frame.size, pointer: pointer, screens: screens), display: false)
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            NotificationCenter.default.post(name: .focusEditor, object: nil)
        }
    }

    /// Called when the window is hidden, so a settings window beside it goes too.
    var onHide: (() -> Void)?

    /// Set while the window leaves full screen on its way to being hidden.
    private var hidesAfterFullScreen = false

    func hide() {
        model.flush()
        model.onTopUntilHidden = false
        if isFullScreen {
            // Leave full screen first, then hide, so the full-screen Space goes with the window and it comes back as a normal one.
            if !hidesAfterFullScreen { window?.toggleFullScreen(nil) }
            hidesAfterFullScreen = true
        } else {
            window?.orderOut(nil)
        }
        onHide?()
    }

    /// Re-reads the always-on-top and light/dark settings.
    func applySettings() {
        if let window { applySettings(to: window) }
    }

    // MARK: Size

    /// The Settings size the window was last put at.
    private var settingsSize: CGSize?

    /// True while a dragged size is being saved. Each number saved makes the app apply its settings at once, which would
    /// move the window to the rounded size.
    private var savesDraggedSize = false

    /// The window is as big as Settings says (columns by rows), like the popover. Changing the steppers or the font moves
    /// it to the new size, with its top-left corner staying put. Only a change to that size moves it: a size macOS gave
    /// the window (filling the screen, tiling) stays when some other setting changes.
    func syncSize() {
        guard let window, !window.inLiveResize, !savesDraggedSize, !isFullScreen else { return }
        let wanted = WindowSize.current()
        guard wanted != settingsSize else { return }
        settingsSize = wanted
        let current = window.contentRect(forFrameRect: window.frame).size
        guard abs(current.width - wanted.width) > 0.5 || abs(current.height - wanted.height) > 0.5 else { return }
        resize(window, toContentSize: wanted)
    }

    private func resize(_ window: NSWindow, toContentSize size: CGSize) {
        let top = window.frame.maxY
        var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: size))
        frame.origin = NSPoint(x: window.frame.minX, y: top - frame.height)
        window.setFrame(frame, display: true)
    }

    // MARK: NSWindowDelegate

    func windowDidExitFullScreen(_ notification: Notification) {
        if hidesAfterFullScreen {
            hidesAfterFullScreen = false
            window?.orderOut(nil)
        }
        syncSize()   // a Settings size change made while in full screen
    }

    /// Letting go of an edge writes the nearest whole columns and rows to Settings, which the popover and the steppers
    /// read. The window itself stays exactly the size it was dragged to.
    func windowDidEndLiveResize(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        let cells = WindowSize.cells(forContentSize: window.contentRect(forFrameRect: window.frame).size)
        savesDraggedSize = true
        WindowSize.store(cols: cells.cols, rows: cells.rows)
        savesDraggedSize = false
        settingsSize = WindowSize.current()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        hide()
        return false
    }

    // MARK: Building

    private func ensureWindow() -> NSWindow {
        if let window { return window }
        let size = WindowSize.current()
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false
        )
        // A frameless look like Tot's: no title and no red/yellow/green buttons (the top bar has its own ×). It stays a
        // real titled window underneath, so it keeps the system shadow, rounded corners and edge resizing.
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(button)?.isHidden = true
        }
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.collectionBehavior.insert(.moveToActiveSpace)
        window.collectionBehavior.insert(.fullScreenPrimary)   // View > Enter Full Screen (⌃⌘F)
        let host = NSHostingController(rootView: ContentView(model: model).environment(\.scrapWindowed, true))
        host.sizingOptions = []
        window.contentViewController = host
        window.setContentSize(size)
        window.center()
        window.setFrameAutosaveName("ScrapEditorWindow") // restores the last place and size
        // The last size is kept if it is the Settings size to the nearest column and row, as after dragging an edge.
        // Any other (the window filled the screen, or Settings changed since) gives way to the Settings size.
        if WindowSize.snapped(window.contentRect(forFrameRect: window.frame).size) != size { resize(window, toContentSize: size) }
        settingsSize = size
        window.delegate = self
        window.title = model.pad.name
        titleObserver = model.$pad.sink { [weak window] pad in window?.title = pad.name }
        self.window = window
        return window
    }

    private func applySettings(to window: NSWindow) {
        // In points, so it changes with the font and line height.
        window.contentMinSize = WindowSize.contentSize(cols: WindowSize.colsRange.lowerBound, rows: WindowSize.rowsRange.lowerBound)
        syncSize()
        window.level = model.keepsOnTop ? .floating : .normal
        let vibrant = UserDefaults.standard.bool(forKey: "vibrant")
        window.isOpaque = !vibrant
        window.backgroundColor = vibrant ? .clear : .windowBackgroundColor
        window.invalidateShadow()
        window.appearance = switch UserDefaults.standard.string(forKey: "appearance") {
        case "dark": NSAppearance(named: .darkAqua)
        case "light": NSAppearance(named: .aqua)
        default: nil
        }
    }
}
