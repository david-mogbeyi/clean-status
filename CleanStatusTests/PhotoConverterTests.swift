import XCTest
import ImageIO
import UniformTypeIdentifiers
@testable import CleanStatus

final class PhotoConverterTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testLandscapeJPEGIsScaledToShortEdge1080() throws {
        let input = try makeImage(width: 4000, height: 3000, type: .jpeg)
        let output = try PhotoConverter.convert(input, preset: .standard, to: directory)
        let info = try imageInfo(output)
        XCTAssertEqual(info.width, 1440)
        XCTAssertEqual(info.height, 1080)
        XCTAssertEqual(info.type, UTType.jpeg.identifier)
        XCTAssertEqual(output.pathExtension, "jpg")
    }

    func testEXIFRotatedPhotoComesOutUpright() throws {
        let input = try makeImage(width: 4000, height: 3000, type: .jpeg, orientation: 6)
        let info = try imageInfo(PhotoConverter.convert(input, preset: .standard, to: directory))
        XCTAssertEqual(info.width, 1080)
        XCTAssertEqual(info.height, 1440)
        XCTAssertTrue(info.orientation == nil || info.orientation == 1)
    }

    func testHEICIsConvertedToJPEG() throws {
        let input = try makeImage(width: 3000, height: 4000, type: .heic)
        let info = try imageInfo(PhotoConverter.convert(input, preset: .standard, to: directory))
        XCTAssertEqual(info.type, UTType.jpeg.identifier)
        XCTAssertEqual(info.width, 1080)
        XCTAssertEqual(info.height, 1440)
    }

    func testSmallPhotoIsNotUpscaled() throws {
        let input = try makeImage(width: 800, height: 600, type: .jpeg)
        let info = try imageInfo(PhotoConverter.convert(input, preset: .standard, to: directory))
        XCTAssertEqual(info.width, 800)
        XCTAssertEqual(info.height, 600)
    }

    func testGarbageDataThrowsUnreadableImage() {
        XCTAssertThrowsError(try PhotoConverter.convert(Data("not an image".utf8), preset: .standard, to: directory)) { error in
            XCTAssertEqual(error as? ConversionError, .unreadableImage)
        }
    }

    func testDisplayP3PhotoIsConvertedToSRGB() throws {
        let input = try makeImage(width: 2000, height: 1500, type: .jpeg, colorSpace: CGColorSpace(name: CGColorSpace.displayP3))
        let output = try PhotoConverter.convert(input, preset: .standard, to: directory)
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(output as CFURL, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(image.colorSpace?.name, CGColorSpace.sRGB)
    }

    // MARK: - Helpers

    private func makeImage(width: Int, height: Int, type: UTType, orientation: Int? = nil, colorSpace: CGColorSpace? = nil) throws -> Data {
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: colorSpace ?? CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(red: 0.8, green: 0.4, blue: 0.1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try XCTUnwrap(context.makeImage())
        let data = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil))
        var properties: [CFString: Any] = [:]
        if let orientation { properties[kCGImagePropertyOrientation] = orientation }
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    private func imageInfo(_ url: URL) throws -> (width: Int, height: Int, type: String?, orientation: Int?) {
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        let props = try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        return (props[kCGImagePropertyPixelWidth] as? Int ?? 0,
                props[kCGImagePropertyPixelHeight] as? Int ?? 0,
                CGImageSourceGetType(source) as String?,
                props[kCGImagePropertyOrientation] as? Int)
    }
}
