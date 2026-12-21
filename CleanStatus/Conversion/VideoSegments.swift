import Foundation

/// Splits a video's duration into equal parts no longer than `maxLength`,
/// so a 61-second video becomes two 30.5-second parts rather than 60 + 1.
func videoSegments(duration: Double, maxLength: Double = ConversionPreset.maxSegmentSeconds) -> [ClosedRange<Double>] {
    guard duration > 0 else { return [] }
    let count = Int((duration / maxLength).rounded(.up))
    let length = duration / Double(count)
    return (0..<count).map { index in
        let start = Double(index) * length
        let end = index == count - 1 ? duration : Double(index + 1) * length
        return start...end
    }
}
