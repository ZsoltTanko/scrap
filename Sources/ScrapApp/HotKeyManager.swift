import AppKit
import Foundation

/// Owns one global hotkey and its saved setting.
@MainActor
final class HotKeyManager: ObservableObject {
    struct Shortcut: Equatable {
        let code: Int
        let mods: Int
        let label: String
    }

    /// Shows or hides the editor.
    static let showHide = HotKeyManager(id: 1, key: "hotkey", defaultShortcut: Shortcut(code: 49, mods: 0x1000 | 0x0800, label: "⌃⌥Space")) // Space, Control + Option (Carbon masks)
    /// Opens the editor window kept above other windows until it is next hidden. Has no shortcut until one is recorded.
    static let onTop = HotKeyManager(id: 2, key: "onTopHotkey", defaultShortcut: nil)

    /// True while either recorder is capturing keys, so Esc cancels recording instead of closing the popover.
    static var anyRecording: Bool { showHide.isRecording || onTop.isRecording }

    /// The shortcut as shown in Settings; nil when there is none.
    @Published private(set) var label: String?
    @Published private(set) var error: String?
    /// True while the recorder is capturing keys.
    @Published var isRecording = false

    var action: (() -> Void)?
    /// What Reset goes back to; nil for a hotkey that is off until one is recorded.
    let defaultShortcut: Shortcut?
    private let id: UInt32
    private let codeKey: String, modsKey: String, labelKey: String
    private var hotKey: HotKey?
    private let defaults = UserDefaults.standard

    private var code: Int? { defaults.object(forKey: codeKey) as? Int ?? defaultShortcut?.code }
    private var mods: Int? { defaults.object(forKey: modsKey) as? Int ?? defaultShortcut?.mods }

    /// `key` prefixes the saved settings: `<key>Code`, `<key>Mods` and `<key>Label`.
    private init(id: UInt32, key: String, defaultShortcut: Shortcut?) {
        self.id = id
        self.defaultShortcut = defaultShortcut
        (codeKey, modsKey, labelKey) = (key + "Code", key + "Mods", key + "Label")
        label = UserDefaults.standard.string(forKey: labelKey) ?? defaultShortcut?.label
    }

    var isDefault: Bool { code == defaultShortcut?.code && mods == defaultShortcut?.mods }

    /// Registers the saved shortcut, if there is one (call once at launch).
    func start() {
        guard let code, let mods, let label else { return }
        if !register(code: code, mods: mods) {
            error = "\(label) is already used by another app. Pick a different shortcut."
        }
    }

    /// Switches to a new shortcut. On failure the previous one stays active.
    @discardableResult
    func set(code newCode: Int, mods newMods: Int, label newLabel: String) -> Bool {
        let (oldCode, oldMods) = (code, mods)
        hotKey = nil // unregister first so the same combination can be re-registered
        if register(code: newCode, mods: newMods) {
            defaults.set(newCode, forKey: codeKey)
            defaults.set(newMods, forKey: modsKey)
            defaults.set(newLabel, forKey: labelKey)
            label = newLabel
            error = nil
            return true
        }
        if let oldCode, let oldMods, let label {
            _ = register(code: oldCode, mods: oldMods)
            error = "\(newLabel) is already used by another app. Kept \(label)."
        } else {
            error = "\(newLabel) is already used by another app. Pick a different shortcut."
        }
        return false
    }

    /// Goes back to the default shortcut, or to none for a hotkey without one.
    func reset() {
        if let defaultShortcut {
            set(code: defaultShortcut.code, mods: defaultShortcut.mods, label: defaultShortcut.label)
            return
        }
        hotKey = nil
        for key in [codeKey, modsKey, labelKey] { defaults.removeObject(forKey: key) }
        label = nil
        error = nil
    }

    private func register(code: Int, mods: Int) -> Bool {
        hotKey = HotKey(id: id, keyCode: code, modifiers: mods) { [weak self] in
            MainActor.assumeIsolated { self?.action?() }
        }
        return hotKey != nil
    }

    // MARK: Labels

    static func carbonMods(_ flags: NSEvent.ModifierFlags) -> Int {
        var m = 0
        if flags.contains(.control) { m |= 0x1000 }
        if flags.contains(.option) { m |= 0x0800 }
        if flags.contains(.shift) { m |= 0x0200 }
        if flags.contains(.command) { m |= 0x0100 }
        return m
    }

    static func label(for event: NSEvent) -> String {
        var s = ""
        let f = event.modifierFlags
        if f.contains(.control) { s += "⌃" }
        if f.contains(.option) { s += "⌥" }
        if f.contains(.shift) { s += "⇧" }
        if f.contains(.command) { s += "⌘" }
        let special: [UInt16: String] = [
            49: "Space", 36: "Return", 48: "Tab", 51: "⌫", 117: "⌦", 53: "Esc",
            123: "←", 124: "→", 125: "↓", 126: "↑", 115: "Home", 119: "End", 116: "PgUp", 121: "PgDn",
            122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8",
            101: "F9", 109: "F10", 103: "F11", 111: "F12",
        ]
        s += special[event.keyCode] ?? (event.charactersIgnoringModifiers?.uppercased() ?? "Key \(event.keyCode)")
        return s
    }
}
