import Foundation

/// A fixed set of numbered pads (1...count) backed by `<n>.md` files. Files are created on first write.
public final class PadStore {
    public let folder: URL
    public let count: Int
    private let fm = FileManager.default

    public init(folder: URL, count: Int = Config.defaultPadCount) throws {
        self.folder = folder
        self.count = min(max(count, 1), Config.maxPads)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    public func pad(_ number: Int) -> Pad? {
        guard (1...count).contains(number) else { return nil }
        return Pad(number: number, url: folder.appendingPathComponent("\(number).md"))
    }

    /// All pads in order, with modification date, preview and title filled in.
    public func list() -> [Pad] {
        (1...count).map { n in
            var pad = pad(n)!
            if let text = try? read(pad) {
                pad.preview = Pad.preview(of: text)
                pad.title = PadTitle.title(of: text)
            }
            pad.modified = (try? pad.url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return pad
        }
    }

    /// Content of the pad; empty if the file doesn't exist yet.
    public func read(_ pad: Pad) throws -> String {
        guard fm.fileExists(atPath: pad.url.path) else { return "" }
        return try String(contentsOf: pad.url, encoding: .utf8)
    }

    public func write(_ text: String, to pad: Pad) throws {
        try text.write(to: pad.url, atomically: true, encoding: .utf8)
    }

    public func clear(_ pad: Pad) throws {
        try write("", to: pad)
    }
}
