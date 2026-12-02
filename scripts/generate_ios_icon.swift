import AppKit
import CoreGraphics
import Foundation

let args = CommandLine.arguments
let outputPath = args.count > 1
    ? args[1]
    : "App/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"

func drawPrecisionVoltDial(pixelSize: Int) -> Data? {
    let s = CGFloat(pixelSize)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // Full-bleed #0F1729 -> #090E1A background for iOS AppIcon
    let bgColors = [
        CGColor(red: 0.059, green: 0.090, blue: 0.161, alpha: 1.0), // #0F1729
        CGColor(red: 0.035, green: 0.055, blue: 0.106, alpha: 1.0)
    ] as CFArray
    if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            bgGrad,
            start: CGPoint(x: 0, y: s),
            end: CGPoint(x: s, y: 0),
            options: []
        )
    }

    // Subtle radial ambient glow behind dial
    let glowColors = [
        CGColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 0.22),
        CGColor(red: 0.059, green: 0.090, blue: 0.161, alpha: 0.0)
    ] as CFArray
    if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: s * 0.5, y: s * 0.5),
            startRadius: 0,
            endCenter: CGPoint(x: s * 0.5, y: s * 0.5),
            endRadius: s * 0.48,
            options: []
        )
    }

    let center = CGPoint(x: s * 0.5, y: s * 0.5)
    let radius = s * 0.32
    let lineWidth = s * 0.088

    // 270-deg track: 225 deg (7:30) clockwise to -45 deg (4:30) in CG y-up coordinates
    let startAngle = 225.0 * CGFloat.pi / 180.0
    let trackEndAngle = -45.0 * CGFloat.pi / 180.0
    let activeEndAngle = 9.0 * CGFloat.pi / 180.0 // 80% of 270 deg = 216 deg -> 225 - 216 = 9 deg

    let trackPath = CGMutablePath()
    trackPath.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: trackEndAngle, clockwise: true)
    ctx.setLineCap(.round)
    ctx.setLineWidth(lineWidth)
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.14))
    ctx.addPath(trackPath)
    ctx.strokePath()

    // Active 80% arc clipped and filled with #1D4ED8 -> #60A5FA gradient
    let activePath = CGMutablePath()
    activePath.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: activeEndAngle, clockwise: true)
    let strokedArc = activePath.copy(strokingWithWidth: lineWidth, lineCap: .round, lineJoin: .round, miterLimit: 10)

    ctx.saveGState()
    ctx.addPath(strokedArc)
    ctx.clip()
    let arcColors = [
        CGColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 1.0), // #1D4ED8
        CGColor(red: 0.376, green: 0.647, blue: 0.980, alpha: 1.0)  // #60A5FA
    ] as CFArray
    if let arcGrad = CGGradient(colorsSpace: colorSpace, colors: arcColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            arcGrad,
            start: CGPoint(x: center.x - radius, y: center.y - radius),
            end: CGPoint(x: center.x + radius, y: center.y + radius),
            options: []
        )
    }
    ctx.restoreGState()

    // White stop dot at 80%
    let dotCenter = CGPoint(
        x: center.x + cos(activeEndAngle) * radius,
        y: center.y + sin(activeEndAngle) * radius
    )
    let dotRadius = lineWidth * 0.56
    ctx.saveGState()
    ctx.setShadow(
        offset: .zero,
        blur: s * 0.025,
        color: CGColor(red: 0.376, green: 0.647, blue: 0.980, alpha: 0.85)
    )
    ctx.setFillColor(CGColor(red: 0.973, green: 0.980, blue: 0.988, alpha: 1.0)) // #F8FAFC
    ctx.fillEllipse(in: CGRect(
        x: dotCenter.x - dotRadius,
        y: dotCenter.y - dotRadius,
        width: dotRadius * 2,
        height: dotRadius * 2
    ))
    ctx.restoreGState()

    // Crisp geometric V monogram core (y-up coordinates)
    let vw = s * 0.31
    let vh = s * 0.27
    let vx = (s - vw) * 0.5
    let vy = (s - vh) * 0.5 - s * 0.015
    let vPath = CGMutablePath()
    vPath.move(to: CGPoint(x: vx, y: vy + vh))
    vPath.addLine(to: CGPoint(x: vx + vw * 0.24, y: vy + vh))
    vPath.addLine(to: CGPoint(x: vx + vw * 0.50, y: vy + vh * 0.32))
    vPath.addLine(to: CGPoint(x: vx + vw * 0.76, y: vy + vh))
    vPath.addLine(to: CGPoint(x: vx + vw, y: vy + vh))
    vPath.addLine(to: CGPoint(x: vx + vw * 0.59, y: vy))
    vPath.addLine(to: CGPoint(x: vx + vw * 0.41, y: vy))
    vPath.closeSubpath()

    ctx.setFillColor(CGColor(red: 0.973, green: 0.980, blue: 0.988, alpha: 1.0))
    ctx.addPath(vPath)
    ctx.fillPath()

    guard let cgImage = ctx.makeImage() else { return nil }
    let rep = NSBitmapImageRep(cgImage: cgImage)
    return rep.representation(using: .png, properties: [:])
}

if let data = drawPrecisionVoltDial(pixelSize: 1024) {
    let url = URL(fileURLWithPath: outputPath)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: url)
    print("Generated iOS AppIcon (1024x1024) at \(outputPath)")
} else {
    fputs("Failed to generate iOS AppIcon\n", stderr)
    exit(1)
}
