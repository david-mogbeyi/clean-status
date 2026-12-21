import XCTest
@testable import CleanStatus

/// Status parts are at most 30 seconds: WhatsApp gives each Status a similar amount of data,
/// so shorter parts keep more detail per second (the PureStatus approach).
final class VideoSegmentsTests: XCTestCase {
    func testShortVideoIsOnePart() {
        XCTAssertEqual(videoSegments(duration: 20), [0...20])
    }

    func testExactlyThirtySecondsIsOnePart() {
        XCTAssertEqual(videoSegments(duration: 30), [0...30])
    }

    func testFortyFourSecondsSplitsIntoTwoEqualParts() {
        XCTAssertEqual(videoSegments(duration: 44), [0...22, 22...44])
    }

    func testJustOverThirtySplitsEvenlyNotIntoAStub() {
        XCTAssertEqual(videoSegments(duration: 31), [0...15.5, 15.5...31])
    }

    func testLongVideoSplitsIntoEqualParts() {
        XCTAssertEqual(videoSegments(duration: 150), [0...30, 30...60, 60...90, 90...120, 120...150])
    }

    func testZeroDurationHasNoParts() {
        XCTAssertEqual(videoSegments(duration: 0), [])
    }
}
