import AVFoundation
import XCTest
@testable import CleanStatus

final class VideoConverterTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testMaxKeeps1080p() async throws {
        let source = try TestVideoFactory.make(.init(), in: directory)
        let outputs = try await VideoConverter.convert(source, preset: .max, to: directory, progress: { _ in })
        XCTAssertEqual(outputs.count, 1)
        let info = try await videoInfo(outputs[0])
        XCTAssertEqual(info.size, CGSize(width: 1920, height: 1080))
        XCTAssertEqual(info.duration, 3, accuracy: 0.1)
        XCTAssertEqual(info.audioTracks, 1)
    }

    func test4KScalesDownTo1080p() async throws {
        let source = try TestVideoFactory.make(.init(width: 3840, height: 2160, duration: 1), in: directory)
        let outputs = try await VideoConverter.convert(source, preset: .max, to: directory, progress: { _ in })
        let info = try await videoInfo(outputs[0])
        XCTAssertEqual(info.size, CGSize(width: 1920, height: 1080))
        XCTAssertTrue(info.transform.isIdentity)
    }

    func testRotatedPortraitComesOutUpright() async throws {
        let source = try TestVideoFactory.make(.init(rotatedToPortrait: true), in: directory)
        let outputs = try await VideoConverter.convert(source, preset: .max, to: directory, progress: { _ in })
        let info = try await videoInfo(outputs[0])
        XCTAssertEqual(info.size, CGSize(width: 1080, height: 1920))
        XCTAssertTrue(info.transform.isIdentity)
    }

    func testVideoWithoutAudioSucceeds() async throws {
        let source = try TestVideoFactory.make(.init(withAudio: false), in: directory)
        let outputs = try await VideoConverter.convert(source, preset: .max, to: directory, progress: { _ in })
        XCTAssertEqual(outputs.count, 1)
        let info = try await videoInfo(outputs[0])
        XCTAssertEqual(info.audioTracks, 0)
    }

    func testLongVideoIsSplitIntoParts() async throws {
        let source = try TestVideoFactory.make(.init(width: 160, height: 90, duration: 44), in: directory)
        let outputs = try await VideoConverter.convert(source, preset: .max, to: directory, progress: { _ in })
        XCTAssertEqual(outputs.count, 2)
        for output in outputs {
            let info = try await videoInfo(output)
            XCTAssertEqual(info.duration, 22, accuracy: 0.1)
        }
    }

    func testOutputUsesRec709() async throws {
        let source = try TestVideoFactory.make(.init(), in: directory)
        let outputs = try await VideoConverter.convert(source, preset: .max, to: directory, progress: { _ in })
        try await assertRec709(outputs[0])
    }

    func testHLGTaggedSourceComesOutRec709() async throws {
        let source = try TestVideoFactory.make(.init(hlgTagged: true), in: directory)
        let outputs = try await VideoConverter.convert(source, preset: .max, to: directory, progress: { _ in })
        try await assertRec709(outputs[0])
    }

    func testProgressReachesOne() async throws {
        let source = try TestVideoFactory.make(.init(), in: directory)
        let recorder = ProgressRecorder()
        _ = try await VideoConverter.convert(source, preset: .max, to: directory, progress: { recorder.record($0) })
        XCTAssertEqual(recorder.last, 1.0)
    }

    func testUnreadableFileThrows() async throws {
        let junk = directory.appendingPathComponent("junk.mp4")
        try Data("not a video".utf8).write(to: junk)
        do {
            _ = try await VideoConverter.convert(junk, preset: .max, to: directory, progress: { _ in })
            XCTFail("Expected an error")
        } catch {}
    }

    func testCancelledConversionStopsAndLeavesNoFiles() async throws {
        let source = try TestVideoFactory.make(.init(duration: 20), in: directory)
        let outputDirectory = directory.appendingPathComponent("out")
        try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        let task = Task {
            try await VideoConverter.convert(source, preset: .max, to: outputDirectory, progress: { _ in })
        }
        try await Task.sleep(for: .milliseconds(300))
        task.cancel()
        let started = Date()
        do {
            _ = try await task.value
            XCTFail("Expected the cancelled conversion to throw")
        } catch {}
        XCTAssertLessThan(Date().timeIntervalSince(started), 5)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: outputDirectory.path), [])
    }

    // MARK: - Helpers

    private func videoInfo(_ url: URL) async throws -> (size: CGSize, transform: CGAffineTransform, duration: Double, audioTracks: Int) {
        let asset = AVURLAsset(url: url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let (size, transform) = try await track.load(.naturalSize, .preferredTransform)
        let duration = try await asset.load(.duration).seconds
        let audio = try await asset.loadTracks(withMediaType: .audio).count
        return (size, transform, duration, audio)
    }

    private func assertRec709(_ url: URL, file: StaticString = #filePath, line: UInt = #line) async throws {
        let tracks = try await AVURLAsset(url: url).loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let formats = try await track.load(.formatDescriptions)
        let format = try XCTUnwrap(formats.first)
        func ext(_ key: CFString) -> String? { CMFormatDescriptionGetExtension(format, extensionKey: key) as? String }
        XCTAssertEqual(ext(kCMFormatDescriptionExtension_ColorPrimaries), kCMFormatDescriptionColorPrimaries_ITU_R_709_2 as String, file: file, line: line)
        XCTAssertEqual(ext(kCMFormatDescriptionExtension_TransferFunction), kCMFormatDescriptionTransferFunction_ITU_R_709_2 as String, file: file, line: line)
        XCTAssertEqual(ext(kCMFormatDescriptionExtension_YCbCrMatrix), kCMFormatDescriptionYCbCrMatrix_ITU_R_709_2 as String, file: file, line: line)
    }
}

private final class ProgressRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [Double] = []
    func record(_ value: Double) { lock.withLock { values.append(value) } }
    var last: Double? { lock.withLock { values.last } }
}
