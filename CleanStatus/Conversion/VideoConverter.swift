import AVFoundation

enum VideoConverter {
    /// Re-encodes a video as WhatsApp-friendly H.264 + AAC MP4s, one per part of at most 60 seconds.
    /// Rotation is baked in so portrait videos play upright, and HDR is converted to SDR Rec.709
    /// so iPhone HDR footage doesn't come out washed out.
    /// - Parameter progress: called from 0 to 1 across all parts, on a background queue.
    static func convert(
        _ source: URL,
        preset: ConversionPreset,
        to directory: URL,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> [URL] {
        let asset = AVURLAsset(url: source)
        let videoTrack: AVAssetTrack
        let audioTrack: AVAssetTrack?
        let assetDuration: CMTime
        let naturalSize: CGSize
        let preferredTransform: CGAffineTransform
        do {
            guard let track = try await asset.loadTracks(withMediaType: .video).first else {
                throw ConversionError.unreadableVideo
            }
            videoTrack = track
            audioTrack = try await asset.loadTracks(withMediaType: .audio).first
            assetDuration = try await asset.load(.duration)
            (naturalSize, preferredTransform) = try await track.load(.naturalSize, .preferredTransform)
        } catch let error as ConversionError {
            throw error
        } catch {
            throw ConversionError.unreadableVideo
        }
        let duration = assetDuration.seconds
        guard duration.isFinite, duration > 0 else { throw ConversionError.unreadableVideo }

        let composition = makeComposition(
            track: videoTrack,
            naturalSize: naturalSize,
            preferredTransform: preferredTransform,
            maxLongEdge: preset.videoLongEdge,
            duration: assetDuration
        )

        var outputs: [URL] = []
        do {
            for segment in videoSegments(duration: duration) {
                let url = directory.appendingPathComponent(UUID().uuidString).appendingPathExtension("mp4")
                outputs.append(url)
                try await encode(
                    asset: asset, videoTrack: videoTrack, audioTrack: audioTrack,
                    segment: segment, composition: composition, preset: preset, to: url
                ) { segmentFraction in
                    progress((segment.lowerBound + segmentFraction * (segment.upperBound - segment.lowerBound)) / duration)
                }
            }
        } catch {
            for url in outputs { try? FileManager.default.removeItem(at: url) }
            throw error
        }
        progress(1)
        return outputs
    }

    // MARK: - Composition

    private static func makeComposition(
        track: AVAssetTrack,
        naturalSize: CGSize,
        preferredTransform: CGAffineTransform,
        maxLongEdge: Int,
        duration: CMTime
    ) -> AVMutableVideoComposition {
        let rotated = CGRect(origin: .zero, size: naturalSize).applying(preferredTransform)
        let displaySize = CGSize(width: abs(rotated.width), height: abs(rotated.height))
        let renderSize = outputVideoSize(displaySize: displaySize, maxLongEdge: maxLongEdge)

        let transform = preferredTransform
            .concatenating(CGAffineTransform(translationX: -rotated.minX, y: -rotated.minY))
            .concatenating(CGAffineTransform(scaleX: renderSize.width / displaySize.width,
                                             y: renderSize.height / displaySize.height))

        let composition = AVMutableVideoComposition()
        composition.renderSize = renderSize
        composition.frameDuration = CMTime(value: 1, timescale: CMTimeScale(ConversionPreset.frameRate))
        composition.colorPrimaries = AVVideoColorPrimaries_ITU_R_709_2
        composition.colorTransferFunction = AVVideoTransferFunction_ITU_R_709_2
        composition.colorYCbCrMatrix = AVVideoYCbCrMatrix_ITU_R_709_2
        return composition.withInstruction(track: track, transform: transform, duration: duration)
    }

    // MARK: - Encoding one part

    private static func encode(
        asset: AVAsset,
        videoTrack: AVAssetTrack,
        audioTrack: AVAssetTrack?,
        segment: ClosedRange<Double>,
        composition: AVVideoComposition,
        preset: ConversionPreset,
        to url: URL,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        let start = CMTime(seconds: segment.lowerBound, preferredTimescale: 600)
        let end = CMTime(seconds: segment.upperBound, preferredTimescale: 600)

        let reader = try AVAssetReader(asset: asset)
        reader.timeRange = CMTimeRange(start: start, end: end)

        let videoOutput = AVAssetReaderVideoCompositionOutput(videoTracks: [videoTrack], videoSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
        ])
        videoOutput.videoComposition = composition
        videoOutput.alwaysCopiesSampleData = false
        reader.add(videoOutput)

        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        writer.shouldOptimizeForNetworkUse = true

        let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: Int(composition.renderSize.width),
            AVVideoHeightKey: Int(composition.renderSize.height),
            AVVideoColorPropertiesKey: [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
            ],
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: preset.videoBitRate,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                AVVideoMaxKeyFrameIntervalKey: ConversionPreset.frameRate,
                AVVideoExpectedSourceFrameRateKey: ConversionPreset.frameRate,
            ],
        ])
        videoInput.expectsMediaDataInRealTime = false
        writer.add(videoInput)

        var pumps = [Pump(output: videoOutput, input: videoInput)]

        if let audioTrack {
            let audioOutput = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 2,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false,
            ])
            reader.add(audioOutput)
            let audioInput = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 2,
                AVEncoderBitRateKey: ConversionPreset.audioBitRate,
            ])
            audioInput.expectsMediaDataInRealTime = false
            writer.add(audioInput)
            pumps.append(Pump(output: audioOutput, input: audioInput))
        }

        guard reader.startReading() else {
            throw ConversionError.exportFailed(reader.error?.localizedDescription ?? "Could not read the video.")
        }
        guard writer.startWriting() else {
            throw ConversionError.exportFailed(writer.error?.localizedDescription ?? "Could not write the video.")
        }
        writer.startSession(atSourceTime: start)

        let length = (end - start).seconds
        await withTaskGroup(of: Void.self) { group in
            for (index, pump) in pumps.enumerated() {
                group.addTask {
                    await pump.run { time in
                        if index == 0 { progress(min(1, max(0, (time - start).seconds / length))) }
                    }
                }
            }
        }

        if reader.status == .failed {
            writer.cancelWriting()
            throw ConversionError.exportFailed(reader.error?.localizedDescription ?? "Could not read the video.")
        }
        writer.endSession(atSourceTime: end)
        await writer.finishWriting()
        guard writer.status == .completed else {
            throw ConversionError.exportFailed(writer.error?.localizedDescription ?? "Could not write the video.")
        }
    }
}

/// Moves samples from one reader output to one writer input until the output runs dry.
private final class Pump: @unchecked Sendable {
    private let output: AVAssetReaderOutput
    private let input: AVAssetWriterInput
    private let queue = DispatchQueue(label: "com.ingena.cleanstatus.pump")

    init(output: AVAssetReaderOutput, input: AVAssetWriterInput) {
        self.output = output
        self.input = input
    }

    func run(onSample: @escaping @Sendable (CMTime) -> Void) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            var finished = false
            self.input.requestMediaDataWhenReady(on: queue) { [self] in
                guard !finished else { return }
                while self.input.isReadyForMoreMediaData {
                    guard let sample = self.output.copyNextSampleBuffer() else {
                        self.input.markAsFinished()
                        finished = true
                        continuation.resume()
                        return
                    }
                    onSample(CMSampleBufferGetPresentationTimeStamp(sample))
                    if !self.input.append(sample) {
                        finished = true
                        continuation.resume()
                        return
                    }
                }
            }
        }
    }
}

private extension AVMutableVideoComposition {
    func withInstruction(track: AVAssetTrack, transform: CGAffineTransform, duration: CMTime) -> AVMutableVideoComposition {
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = CMTimeRange(start: .zero, duration: duration)
        let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
        layer.setTransform(transform, at: .zero)
        instruction.layerInstructions = [layer]
        instructions = [instruction]
        return self
    }
}
