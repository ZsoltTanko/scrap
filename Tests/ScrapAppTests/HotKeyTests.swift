import AppKit
import Carbon.HIToolbox
import XCTest
@testable import ScrapApp

@MainActor
final class HotKeyTests: XCTestCase {
    /// F18 and F19 with every modifier: combinations nothing else is likely to hold.
    private let allMods = 0x1000 | 0x0800 | 0x0200 | 0x0100

    override func setUp() {
        _ = NSApplication.shared
    }

    /// Every handler sees every hotkey press, so each must pass on the presses that belong to another hotkey.
    func testEachHotKeyRunsOnlyItsOwnAction() throws {
        var fired: [String] = []
        let first = try XCTUnwrap(HotKey(id: 901, keyCode: 79, modifiers: allMods) { fired.append("first") })
        let second = try XCTUnwrap(HotKey(id: 902, keyCode: 80, modifiers: allMods) { fired.append("second") })
        press(id: 901)
        XCTAssertEqual(fired, ["first"])
        press(id: 902)
        XCTAssertEqual(fired, ["first", "second"])
        withExtendedLifetime((first, second)) {}
    }

    func testTheOnTopHotkeyHasNoShortcutUntilOneIsRecorded() {
        let manager = HotKeyManager.onTop
        defer { manager.reset() }
        manager.reset()
        XCTAssertNil(manager.label)
        XCTAssertTrue(manager.isDefault, "having none is its default, so Settings offers no Clear button")
        XCTAssertTrue(manager.set(code: 80, mods: allMods, label: "⌃⌥⇧⌘F19"))
        XCTAssertEqual(manager.label, "⌃⌥⇧⌘F19")
        XCTAssertFalse(manager.isDefault)
        XCTAssertEqual(UserDefaults.standard.object(forKey: "onTopHotkeyCode") as? Int, 80)
        var ran = false
        manager.action = { ran = true }
        defer { manager.action = nil }
        press(id: 2)
        XCTAssertTrue(ran, "its press runs its action")
        manager.reset()
        XCTAssertNil(manager.label, "Clear goes back to no shortcut")
        XCTAssertNil(UserDefaults.standard.object(forKey: "onTopHotkeyCode"))
        XCTAssertEqual(HotKeyManager.showHide.defaultShortcut?.label, "⌃⌥Space", "the show/hide hotkey keeps its default")
    }

    /// Sends the application the event the system sends when the hotkey with this id is pressed.
    private func press(id: UInt32) {
        var event: EventRef?
        XCTAssertEqual(CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, EventAttributes(kEventAttributeNone), &event), noErr)
        var hotKeyID = EventHotKeyID(signature: HotKey.signature, id: id)
        SetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), MemoryLayout<EventHotKeyID>.size, &hotKeyID)
        SendEventToEventTarget(event, GetApplicationEventTarget())
        ReleaseEvent(event)
    }
}
