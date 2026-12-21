import Foundation

/// Quality settings for converted media.
/// - Max (default): 1080p at 10 Mbps. Won the side-by-side test on the friend's iPhone 16,
///   so WhatsApp Status keeps more than 720p there.
/// - HD: 720p at a high bit rate, matching WhatsApp's documented HD ceiling.
/// - Ultra: 1080p at 20 Mbps, on trial against Max. Long parts are capped at 60 MB so
///   WhatsApp doesn't refuse them.
/// Which looks best after upload is settled by a side-by-side test on the phone.
enum ConversionPreset: String, CaseIterable, Sendable {
    case hd, max, ultra

    static let `default`: ConversionPreset = .max
    static let frameRate = 30
    static let audioBitRate = 128_000
    static let maxSegmentSeconds: Double = 60

    /// Longest side of the output video, in pixels.
    var videoLongEdge: Int {
        switch self {
        case .hd: 1280
        case .max, .ultra: 1920
        }
    }

    /// Average H.264 bit rate, in bits per second.
    var videoBitRate: Int {
        switch self {
        case .hd: 4_000_000
        case .max: 10_000_000
        case .ultra: 20_000_000
        }
    }

    /// Shortest side of the output photo, in pixels.
    var photoShortEdge: Int {
        switch self {
        case .hd: 1440
        case .max: 2160
        case .ultra: 3024
        }
    }

    var jpegQuality: Double {
        switch self {
        case .hd: 0.92
        case .max: 0.95
        case .ultra: 0.98
        }
    }

    var displayName: String {
        switch self {
        case .hd: "HD"
        case .max: "Max"
        case .ultra: "Ultra"
        }
    }

    /// Largest size for one video part, or nil for no cap.
    var maxPartBytes: Int? {
        switch self {
        case .hd, .max: nil
        case .ultra: 60_000_000
        }
    }

    /// Video bit rate for a part of this length: `videoBitRate`, lowered if needed so the
    /// part (video plus audio) stays under `maxPartBytes`.
    func videoBitRate(forPartDuration seconds: Double) -> Int {
        guard let maxPartBytes, seconds > 0 else { return videoBitRate }
        let budget = Int(Double(maxPartBytes * 8) / seconds) - Self.audioBitRate
        return min(videoBitRate, budget)
    }
}
