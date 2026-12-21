import XCTest
@testable import CleanStatus

final class ConversionPresetTests: XCTestCase {
    func testStandardPreset() {
        let p = ConversionPreset.standard
        XCTAssertEqual(p.videoLongEdge, 1280)
        XCTAssertEqual(p.videoBitRate, 2_000_000)
        XCTAssertEqual(p.photoShortEdge, 1080)
        XCTAssertEqual(p.jpegQuality, 0.9)
    }

    func testHDPreset() {
        // WhatsApp's HD mode tops out at 720p, so HD sends a clean 720p it has no reason to shrink.
        let p = ConversionPreset.hd
        XCTAssertEqual(p.videoLongEdge, 1280)
        XCTAssertEqual(p.videoBitRate, 4_000_000)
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

    // Max won the side-by-side test on the friend's iPhone 16 (2026-12-21).
    func testDefaultIsMax() {
        XCTAssertEqual(ConversionPreset.default, .max)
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
