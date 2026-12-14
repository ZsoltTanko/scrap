import Foundation

/// Where the pads live and how many there are, kept in the app's settings (changed in Settings > General).
public enum Config {
    public static let defaultPadCount = 7
    public static let maxPads = 99
    /// The settings keys: the pad folder's path (absent for the default folder) and the number of pads.
    public static let folderKey = "padFolder"
    public static let padCountKey = "padCount"

    /// $HOME when set (so tests can be pointed elsewhere), else the user's home directory.
    public static var home: URL {
        ProcessInfo.processInfo.environment["HOME"].map { URL(fileURLWithPath: $0) } ?? FileManager.default.homeDirectoryForCurrentUser
    }

    /// iCloud Drive/scrap when iCloud Drive is available, else ~/Documents/scrap.
    public static func defaultFolder(home: URL = Config.home) -> URL {
        let icloud = home.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs")
        if FileManager.default.fileExists(atPath: icloud.path) {
            return icloud.appendingPathComponent("scrap")
        }
        return home.appendingPathComponent("Documents/scrap")
    }

    /// The chosen pad folder, or the default one.
    public static func folder(defaults: UserDefaults = .standard, home: URL = Config.home) -> URL {
        if let path = defaults.string(forKey: folderKey), !path.isEmpty { return URL(fileURLWithPath: path).standardizedFileURL }
        return defaultFolder(home: home)
    }

    /// The number of pads (1...maxPads), 7 unless changed.
    public static func padCount(defaults: UserDefaults = .standard) -> Int {
        min(max(defaults.object(forKey: padCountKey) as? Int ?? defaultPadCount, 1), maxPads)
    }

    public static func setPadCount(_ count: Int, defaults: UserDefaults = .standard) {
        defaults.set(min(max(count, 1), maxPads), forKey: padCountKey)
    }

    /// Saves the pad folder, or forgets it (nil) to use the default.
    public static func setFolder(_ url: URL?, defaults: UserDefaults = .standard) {
        if let url {
            defaults.set(url.standardizedFileURL.path, forKey: folderKey)
        } else {
            defaults.removeObject(forKey: folderKey)
        }
    }
}
