import CoreGraphics

/// Size of the encoded video: fits `maxLongEdge`, never upscales,
/// and keeps both sides even as H.264 requires.
func outputVideoSize(displaySize: CGSize, maxLongEdge: Int) -> CGSize {
    let longEdge = max(displaySize.width, displaySize.height)
    guard longEdge > 0 else { return .zero }
    let scale = min(1, CGFloat(maxLongEdge) / longEdge)
    func even(_ value: CGFloat) -> CGFloat {
        let whole = Int((value * scale).rounded(.down))
        return CGFloat(whole - whole % 2)
    }
    return CGSize(width: even(displaySize.width), height: even(displaySize.height))
}
