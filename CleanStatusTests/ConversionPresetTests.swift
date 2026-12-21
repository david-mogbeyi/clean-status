import XCTest
@testable import CleanStatus

final class ConversionPresetTests: XCTestCase {
    func testMaxPreset() {
        let p = ConversionPreset.max
        XCTAssertEqual(p.videoLongEdge, 1920)
        XCTAssertEqual(p.videoBitRate, 10_000_000)
        XCTAssertEqual(p.photoShortEdge, 2160)
        XCTAssertEqual(p.jpegQuality, 0.95)
    }

    func testUltraPreset() {
        let p = ConversionPreset.ultra
        XCTAssertEqual(p.videoLongEdge, 1920)
        XCTAssertEqual(p.videoBitRate, 20_000_000)
        XCTAssertEqual(p.photoShortEdge, 3024)
        XCTAssertEqual(p.jpegQuality, 0.98)
    }

    func testUltraUsesFullBitRateOnShortClips() {
        XCTAssertEqual(ConversionPreset.ultra.videoBitRate(forPartDuration: 10), 20_000_000)
    }

    func testUltraKeepsLongPartsUnder60MB() {
        // 60 MB over 60 s is 8 Mbps in total, minus 128 kbps of audio.
        XCTAssertEqual(ConversionPreset.ultra.videoBitRate(forPartDuration: 60), 7_872_000)
    }

    func testMaxIsNotCapped() {
        XCTAssertEqual(ConversionPreset.max.videoBitRate(forPartDuration: 60), 10_000_000)
    }

    // Ultra beat Max and PureStatus on the friend's iPhone 16 (2026-12-21).
    func testDefaultIsUltra() {
        XCTAssertEqual(ConversionPreset.default, .ultra)
    }

    func testDisplayNames() {
        XCTAssertEqual(ConversionPreset.allCases.map(\.displayName), ["Max", "Ultra"])
    }

    func testSharedVideoSettings() {
        XCTAssertEqual(ConversionPreset.frameRate, 30)
        XCTAssertEqual(ConversionPreset.audioBitRate, 128_000)
        XCTAssertEqual(ConversionPreset.maxSegmentSeconds, 30)
    }
}
