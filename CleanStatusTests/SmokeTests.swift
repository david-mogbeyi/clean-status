import XCTest

final class SmokeTests: XCTestCase {
    func testAppTargetLoads() {
        XCTAssertEqual(Bundle.main.bundleIdentifier, "com.ingena.cleanstatus")
    }
}
