import XCTest
@testable import CleanStatus

final class ConversionPresetTests: XCTestCase {
    func testStandardPreset() {
        let p = ConversionPreset.standard
        XCTAssertEqual(p.videoLongEdge, 1280)
        XCTAssertEqual(p.videoBitRate, 3_000_000)
        XCTAssertEqual(p.photoShortEdge, 1080)
        XCTAssertEqual(p.jpegQuality, 0.9)
    }

    func testHDPreset() {
        let p = ConversionPreset.hd
        XCTAssertEqual(p.videoLongEdge, 1920)
        XCTAssertEqual(p.videoBitRate, 6_000_000)
        XCTAssertEqual(p.photoShortEdge, 1440)
        XCTAssertEqual(p.jpegQuality, 0.92)
    }

    func testMaxPreset() {
        let p = ConversionPreset.max
        XCTAssertEqual(p.videoLongEdge, 1920)
        XCTAssertEqual(p.videoBitRate, 10_000_000)
        XCTAssertEqual(p.photoShortEdge, 2160)
        XCTAssertEqual(p.jpegQuality, 0.95)
    }

    func testDefaultIsHD() {
        XCTAssertEqual(ConversionPreset.default, .hd)
    }

    func testDisplayNames() {
        XCTAssertEqual(ConversionPreset.allCases.map(\.displayName), ["Standard", "HD", "Max"])
    }

    func testSharedVideoSettings() {
        XCTAssertEqual(ConversionPreset.frameRate, 30)
        XCTAssertEqual(ConversionPreset.audioBitRate, 128_000)
        XCTAssertEqual(ConversionPreset.maxSegmentSeconds, 60)
    }
}
