import XCTest
@testable import CleanStatus

final class OutputGeometryTests: XCTestCase {
    func testLandscapeScalesDown() {
        XCTAssertEqual(outputVideoSize(displaySize: CGSize(width: 1920, height: 1080), maxLongEdge: 1280), CGSize(width: 1280, height: 720))
    }

    func testPortraitScalesDown() {
        XCTAssertEqual(outputVideoSize(displaySize: CGSize(width: 1080, height: 1920), maxLongEdge: 1280), CGSize(width: 720, height: 1280))
    }

    func testSmallSourceIsNotUpscaled() {
        XCTAssertEqual(outputVideoSize(displaySize: CGSize(width: 640, height: 360), maxLongEdge: 1280), CGSize(width: 640, height: 360))
    }

    func testOddDimensionsRoundDownToEven() {
        XCTAssertEqual(outputVideoSize(displaySize: CGSize(width: 1001, height: 563), maxLongEdge: 1280), CGSize(width: 1000, height: 562))
    }

    func test4KScalesToHD() {
        XCTAssertEqual(outputVideoSize(displaySize: CGSize(width: 3840, height: 2160), maxLongEdge: 1920), CGSize(width: 1920, height: 1080))
    }
}
