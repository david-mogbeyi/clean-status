// Draws the Clean Status app icon. Run: swift tools/make-icon.swift <style> <output.png> [size]
// Styles: lens, ring, sparkle. Output is a full-bleed square; iOS rounds the corners itself.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
guard args.count >= 3 else {
    print("usage: make-icon.swift <lens|ring|sparkle> <output.png> [size]")
    exit(1)
}
let style = args[1]
let output = URL(fileURLWithPath: args[2])
let size = args.count > 3 ? Int(args[3]) ?? 1024 : 1024
let s = CGFloat(size) / 1024 // drawing is laid out on a 1024 grid

let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.scaleBy(x: s, y: s)

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

let white = color(0xFFFFFF)
let deep = color(0x0B6B45)

// Background: diagonal green gradient, light top-left to deep bottom-right.
let gradient = CGGradient(colorsSpace: space, colors: [color(0x3BE38B), color(0x12A35F), color(0x0B6B45)] as CFArray,
                          locations: [0, 0.55, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 1024), end: CGPoint(x: 1024, y: 0), options: [])

/// Play triangle with rounded corners, pointing right, centred on `center`.
func playTriangle(center: CGPoint, height h: CGFloat, radius r: CGFloat) -> CGPath {
    let w = h * 0.9
    // Shift right a little so it looks optically centred.
    let cx = center.x + w * 0.1
    let a = CGPoint(x: cx - w / 2, y: center.y + h / 2)
    let b = CGPoint(x: cx + w / 2, y: center.y)
    let c = CGPoint(x: cx - w / 2, y: center.y - h / 2)
    let path = CGMutablePath()
    path.move(to: CGPoint(x: (a.x + c.x) / 2, y: (a.y + c.y) / 2))
    path.addArc(tangent1End: a, tangent2End: b, radius: r)
    path.addArc(tangent1End: b, tangent2End: c, radius: r)
    path.addArc(tangent1End: c, tangent2End: a, radius: r)
    path.closeSubpath()
    return path
}

/// Four-point sparkle with curved, pinched sides.
func sparkle(center: CGPoint, radius r: CGFloat, pinch: CGFloat = 0.18) -> CGPath {
    let path = CGMutablePath()
    let points = [CGPoint(x: 0, y: r), CGPoint(x: r, y: 0), CGPoint(x: 0, y: -r), CGPoint(x: -r, y: 0)]
    path.move(to: CGPoint(x: center.x + points[0].x, y: center.y + points[0].y))
    for i in 0..<4 {
        let next = points[(i + 1) % 4]
        let control = CGPoint(x: center.x + (points[i].x + next.x) * pinch, y: center.y + (points[i].y + next.y) * pinch)
        path.addQuadCurve(to: CGPoint(x: center.x + next.x, y: center.y + next.y), control: control)
    }
    path.closeSubpath()
    return path
}

func fill(_ path: CGPath, _ c: CGColor) {
    ctx.addPath(path)
    ctx.setFillColor(c)
    ctx.fillPath()
}

func softShadow(_ draw: () -> Void) {
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: color(0x003820, 0.35))
    draw()
    ctx.restoreGState()
}

let center = CGPoint(x: 512, y: 512)

switch style {
case "lens":
    // A camera lens: white barrel, dark glass, play triangle inside, sparkle glint.
    softShadow { fill(CGPath(ellipseIn: CGRect(x: 172, y: 172, width: 680, height: 680), transform: nil), white) }
    fill(CGPath(ellipseIn: CGRect(x: 232, y: 232, width: 560, height: 560), transform: nil), deep)
    ctx.setStrokeColor(color(0x3BE38B, 0.55))
    ctx.setLineWidth(10)
    ctx.addEllipse(in: CGRect(x: 282, y: 282, width: 460, height: 460))
    ctx.strokePath()
    fill(playTriangle(center: center, height: 250, radius: 30), white)
    fill(sparkle(center: CGPoint(x: 660, y: 664), radius: 62), white)

case "ring":
    // A status-style ring split into arcs around a play triangle, with a sparkle.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: color(0x003820, 0.35))
    ctx.setStrokeColor(white)
    ctx.setLineWidth(58)
    ctx.setLineCap(.round)
    let gap = 0.22
    for i in 0..<3 {
        let start = Double.pi / 2 + Double(i) * 2 * Double.pi / 3 + gap / 2
        let end = start + 2 * Double.pi / 3 - gap
        ctx.addArc(center: center, radius: 330, startAngle: start, endAngle: end, clockwise: false)
        ctx.strokePath()
    }
    fill(playTriangle(center: center, height: 300, radius: 36), white)
    ctx.restoreGState()
    fill(sparkle(center: CGPoint(x: 780, y: 790), radius: 96), white)
    fill(sparkle(center: CGPoint(x: 862, y: 660), radius: 40), white)

case "sparkle":
    // A big play button with sparkles bursting off its corner: "crisp".
    softShadow { fill(playTriangle(center: CGPoint(x: 470, y: 470), height: 470, radius: 60), white) }
    fill(sparkle(center: CGPoint(x: 742, y: 760), radius: 150), white)
    fill(sparkle(center: CGPoint(x: 862, y: 560), radius: 58), white)
    fill(sparkle(center: CGPoint(x: 560, y: 880), radius: 42), white)

default:
    print("unknown style \(style)")
    exit(1)
}

let image = ctx.makeImage()!
let destination = CGImageDestinationCreateWithURL(output as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else {
    print("could not write \(output.path)")
    exit(1)
}
print("wrote \(output.path)")
