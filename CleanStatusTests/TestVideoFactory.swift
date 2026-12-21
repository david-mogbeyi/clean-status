import AVFoundation
import XCTest

/// Writes small synthetic MP4s for the video converter tests.
enum TestVideoFactory {
    struct Options {
        var width = 1920
        var height = 1080
        var duration: Double = 3
        var frameRate: Int32 = 10
        var rotatedToPortrait = false
        var withAudio = true
        var hlgTagged = false
    }

    static func make(_ options: Options, in directory: URL) throws -> URL {
        let url = directory.appendingPathComponent("source-\(UUID().uuidString).mp4")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)

        var videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: options.width,
            AVVideoHeightKey: options.height,
        ]
        if options.hlgTagged {
            videoSettings[AVVideoColorPropertiesKey] = [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_2020,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_2100_HLG,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_2020,
            ]
        }
        let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        videoInput.expectsMediaDataInRealTime = false
        if options.rotatedToPortrait {
            videoInput.transform = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: CGFloat(options.height), ty: 0)
        }
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: videoInput, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: options.width,
            kCVPixelBufferHeightKey as String: options.height,
        ])
        writer.add(videoInput)

        var audioInput: AVAssetWriterInput?
        if options.withAudio {
            let input = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: 64_000,
            ])
            input.expectsMediaDataInRealTime = false
            writer.add(input)
            audioInput = input
        }

        XCTAssertTrue(writer.startWriting(), "\(String(describing: writer.error))")
        writer.startSession(atSourceTime: .zero)

        let frameCount = Int(options.duration * Double(options.frameRate))
        let audioFormat = try silentAudioFormat()
        var audioSeconds = 0
        for frame in 0..<frameCount {
            let time = CMTime(value: CMTimeValue(frame), timescale: options.frameRate)
            // Keep audio about one second ahead of video so the writer can interleave.
            while let audioInput, Double(audioSeconds) <= time.seconds + 1, Double(audioSeconds) < options.duration {
                try waitUntilReady(audioInput)
                let samples = Int(min(1, options.duration - Double(audioSeconds)) * 44_100)
                audioInput.append(try silentAudio(format: audioFormat, start: audioSeconds, sampleCount: samples))
                audioSeconds += 1
            }
            try waitUntilReady(videoInput)
            adaptor.append(try frameBuffer(adaptor: adaptor, shade: UInt8(frame % 255)), withPresentationTime: time)
        }
        while let audioInput, Double(audioSeconds) < options.duration {
            try waitUntilReady(audioInput)
            let samples = Int(min(1, options.duration - Double(audioSeconds)) * 44_100)
            audioInput.append(try silentAudio(format: audioFormat, start: audioSeconds, sampleCount: samples))
            audioSeconds += 1
        }
        videoInput.markAsFinished()
        audioInput?.markAsFinished()
        writer.endSession(atSourceTime: CMTime(seconds: options.duration, preferredTimescale: 600))

        let done = DispatchSemaphore(value: 0)
        writer.finishWriting { done.signal() }
        done.wait()
        if writer.status != .completed { throw writer.error ?? ConversionTestError.writeFailed }
        return url
    }

    enum ConversionTestError: Error { case writeFailed, notReady }

    private static func waitUntilReady(_ input: AVAssetWriterInput) throws {
        for _ in 0..<5_000 where !input.isReadyForMoreMediaData { usleep(1_000) }
        if !input.isReadyForMoreMediaData { throw ConversionTestError.notReady }
    }

    private static func frameBuffer(adaptor: AVAssetWriterInputPixelBufferAdaptor, shade: UInt8) throws -> CVPixelBuffer {
        var buffer: CVPixelBuffer?
        guard let pool = adaptor.pixelBufferPool,
              CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == kCVReturnSuccess,
              let buffer else { throw ConversionTestError.writeFailed }
        CVPixelBufferLockBaseAddress(buffer, [])
        memset(CVPixelBufferGetBaseAddress(buffer), Int32(shade), CVPixelBufferGetDataSize(buffer))
        CVPixelBufferUnlockBaseAddress(buffer, [])
        return buffer
    }

    private static func silentAudioFormat() throws -> CMAudioFormatDescription {
        var asbd = AudioStreamBasicDescription(mSampleRate: 44_100, mFormatID: kAudioFormatLinearPCM,
                                               mFormatFlags: kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked,
                                               mBytesPerPacket: 2, mFramesPerPacket: 1, mBytesPerFrame: 2,
                                               mChannelsPerFrame: 1, mBitsPerChannel: 16, mReserved: 0)
        var format: CMAudioFormatDescription?
        CMAudioFormatDescriptionCreate(allocator: nil, asbd: &asbd, layoutSize: 0, layout: nil, magicCookieSize: 0,
                                       magicCookie: nil, extensions: nil, formatDescriptionOut: &format)
        guard let format else { throw ConversionTestError.writeFailed }
        return format
    }

    private static func silentAudio(format: CMAudioFormatDescription, start: Int, sampleCount: Int) throws -> CMSampleBuffer {
        let byteCount = sampleCount * 2
        var block: CMBlockBuffer?
        CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: byteCount, blockAllocator: nil,
                                           customBlockSource: nil, offsetToData: 0, dataLength: byteCount,
                                           flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &block)
        guard let block else { throw ConversionTestError.writeFailed }
        CMBlockBufferFillDataBytes(with: 0, blockBuffer: block, offsetIntoDestination: 0, dataLength: byteCount)
        var sample: CMSampleBuffer?
        CMAudioSampleBufferCreateReadyWithPacketDescriptions(allocator: nil, dataBuffer: block, formatDescription: format,
                                                             sampleCount: sampleCount,
                                                             presentationTimeStamp: CMTime(value: CMTimeValue(start * 44_100), timescale: 44_100),
                                                             packetDescriptions: nil, sampleBufferOut: &sample)
        guard let sample else { throw ConversionTestError.writeFailed }
        return sample
    }
}
