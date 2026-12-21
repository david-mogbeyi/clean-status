import Foundation

/// Quality settings for converted media. HD is the default; Max and Standard are
/// there to compare against what WhatsApp leaves sharpest.
enum ConversionPreset: String, CaseIterable, Sendable {
    case standard, hd, max

    static let `default`: ConversionPreset = .hd
    static let frameRate = 30
    static let audioBitRate = 128_000
    static let maxSegmentSeconds: Double = 60

    /// Longest side of the output video, in pixels.
    var videoLongEdge: Int {
        switch self {
        case .standard: 1280
        case .hd, .max: 1920
        }
    }

    /// Average H.264 bit rate, in bits per second.
    var videoBitRate: Int {
        switch self {
        case .standard: 3_000_000
        case .hd: 6_000_000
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
