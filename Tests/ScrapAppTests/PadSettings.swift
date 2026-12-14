import XCTest
import ScrapCore

extension XCTestCase {
    /// Points the app at `folder` with `count` pads, as Settings would, and forgets both when the test ends.
    func usePads(in folder: URL, count: Int = Config.defaultPadCount) {
        Config.setFolder(folder)
        Config.setPadCount(count)
        addTeardownBlock {
            UserDefaults.standard.removeObject(forKey: Config.folderKey)
            UserDefaults.standard.removeObject(forKey: Config.padCountKey)
        }
    }
}
