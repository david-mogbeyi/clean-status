import XCTest
@testable import CleanStatus

@MainActor
final class ConvertModelTests: XCTestCase {
    /// Ultra is a hard default: the app starts on Ultra even if Max was picked last time.
    func testAlwaysStartsOnUltraEvenIfMaxWasPickedBefore() {
        UserDefaults.standard.set("max", forKey: "preset")
        defer { UserDefaults.standard.removeObject(forKey: "preset") }
        XCTAssertEqual(ConvertModel().preset, .ultra)
    }

    func testPickingMaxDoesNotCarryOverToNextLaunch() {
        let model = ConvertModel()
        model.preset = .max
        XCTAssertEqual(ConvertModel().preset, .ultra)
    }
}
