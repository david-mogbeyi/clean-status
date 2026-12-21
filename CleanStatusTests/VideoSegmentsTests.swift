import XCTest
@testable import CleanStatus

final class VideoSegmentsTests: XCTestCase {
    func testShortVideoIsOnePart() {
        XCTAssertEqual(videoSegments(duration: 45), [0...45])
    }

    func testExactlySixtySecondsIsOnePart() {
        XCTAssertEqual(videoSegments(duration: 60), [0...60])
    }

    func testJustOverSixtySplitsEvenlyNotIntoAStub() {
        XCTAssertEqual(videoSegments(duration: 61), [0...30.5, 30.5...61])
    }

    func testLongVideoSplitsIntoEqualParts() {
        XCTAssertEqual(videoSegments(duration: 150), [0...50, 50...100, 100...150])
    }

    func testZeroDurationHasNoParts() {
        XCTAssertEqual(videoSegments(duration: 0), [])
    }
}
