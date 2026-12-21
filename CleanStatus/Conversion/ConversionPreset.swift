import Foundation

/// Quality settings for converted media.
/// - Max (default): 1080p at 10 Mbps. Won the side-by-side test on the friend's iPhone 16,
///   so WhatsApp Status keeps more than 720p there.
/// - HD: 720p at a high bit rate, matching WhatsApp's documented HD ceiling.
/// - Standard: 720p, small enough (about 15 MB a minute) to stay under WhatsApp's
///   long-standing 16 MB media size.
/// Which looks best after upload is settled by a side-by-side test on the phone.
enum ConversionPreset: String, CaseIterable, Sendable {
    case standard, hd, max

    static let `default`: ConversionPreset = .max
    static let frameRate = 30
    static let audioBitRate = 128_000
    static let maxSegmentSeconds: Double = 60

    /// Longest side of the output video, in pixels.
    var videoLongEdge: Int {
        switch self {
        case .standard, .hd: 1280
        case .max: 1920
        }
    }

    /// Average H.264 bit rate, in bits per second.
    var videoBitRate: Int {
        switch self {
        case .standard: 2_000_000
        case .hd: 4_000_000
        case .max: 10_000_000
        }
    }

    /// Shortest side of the output photo, in pixels.
    var photoShortEdge: Int {
        switch self {
        case .standard: 1080
        case .hd: 1440
        case .max: 2160
        }
    }

    var jpegQuality: Double {
        switch self {
        case .standard: 0.9
        case .hd: 0.92
        case .max: 0.95
        }
    }

    var displayName: String {
        switch self {
        case .standard: "Standard"
        case .hd: "HD"
        case .max: "Max"
        }
    }
}
