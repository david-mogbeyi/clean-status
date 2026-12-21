import XCTest

final class SmokeTests: XCTestCase {
    func testAppTargetLoads() {
        XCTAssertEqual(Bundle.main.bundleIdentifier, "com.ingena.cleanstatus")
    }
}

final class InfoPlistTests: XCTestCase {
    /// The Share menu's "Save Video" / "Save Image" crash the app without this key.
    func testCanAskToSaveToPhotos() {
        let message = Bundle.main.object(forInfoDictionaryKey: "NSPhotoLibraryAddUsageDescription") as? String
        XCTAssertFalse(message?.isEmpty ?? true)
    }
}
