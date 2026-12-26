import AppKit
import CoreGraphics
import Foundation

struct RGB {
    let r: CGFloat
    let g: CGFloat
    let b: CGFloat
    func cg(_ alpha: CGFloat = 1.0) -> CGColor {
        CGColor(red: r, green: g, blue: b, alpha: alpha)
    }
}

func squirclePath(in rect: CGRect, n: CGFloat = 4.6, steps: Int = 360) -> CGPath {
    let path = CGMutablePath()
    let cx = rect.midX
    let cy = rect.midY
    let rx = rect.width / 2
    let ry = rect.height / 2

    for i in 0...steps {
        let theta = (CGFloat(i) / CGFloat(steps)) * 2 * .pi
        let cosT = cos(theta)
        let sinT = sin(theta)
        let x = cx + rx * (cosT >= 0 ? 1 : -1) * pow(abs(cosT), 2 / n)
        let y = cy + ry * (sinT >= 0 ? 1 : -1) * pow(abs(sinT), 2 / n)
        if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
        else { path.addLine(to: CGPoint(x: x, y: y)) }
    }
    path.closeSubpath()
    return path
}

func p(_ r: CGRect, _ x: CGFloat, _ y: CGFloat) -> CGPoint {
    CGPoint(x: r.minX + r.width * x, y: r.minY + r.height * y)
}

func fillWithMuseGradient(ctx: CGContext, rect: CGRect) {
    let cs = CGColorSpaceCreateDeviceRGB()

    let baseColors = [
        RGB(r: 0.05, g: 0.85, b: 0.76).cg(),
        RGB(r: 0.11, g: 0.56, b: 1.00).cg(),
        RGB(r: 0.45, g: 0.27, b: 0.96).cg(),
        RGB(r: 0.87, g: 0.16, b: 0.65).cg(),
        RGB(r: 1.00, g: 0.44, b: 0.51).cg(),
    ] as CFArray
    let grad = CGGradient(colorsSpace: cs, colors: baseColors, locations: [0.0, 0.30, 0.58, 0.82, 1.0])!
    ctx.drawLinearGradient(
        grad,
        start: p(rect, 0.18, 0.82),
        end: p(rect, 0.84, 0.20),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )

    let tealGlow = [
        RGB(r: 0.08, g: 0.92, b: 0.82).cg(0.38),
        RGB(r: 0.08, g: 0.92, b: 0.82).cg(0.0),
    ] as CFArray
    let g1 = CGGradient(colorsSpace: cs, colors: tealGlow, locations: [0.0, 1.0])!
    ctx.drawRadialGradient(
        g1,
        startCenter: p(rect, 0.32, 0.78),
        startRadius: 0,
        endCenter: p(rect, 0.32, 0.78),
        endRadius: rect.width * 0.42,
        options: []
    )

    let coralGlow = [
        RGB(r: 1.00, g: 0.42, b: 0.54).cg(0.42),
        RGB(r: 1.00, g: 0.42, b: 0.54).cg(0.0),
    ] as CFArray
    let g2 = CGGradient(colorsSpace: cs, colors: coralGlow, locations: [0.0, 1.0])!
    ctx.drawRadialGradient(
        g2,
        startCenter: p(rect, 0.68, 0.24),
        startRadius: 0,
        endCenter: p(rect, 0.68, 0.24),
        endRadius: rect.width * 0.34,
        options: []
    )
}

func renderC2TransparentIcon(size: Int = 1024) -> NSImage {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: size, height: size)

    NSGraphicsContext.saveGraphicsState()
    let nsCtx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    let fullRect = CGRect(x: 0, y: 0, width: size, height: size)
    ctx.clear(fullRect)

    // Apple macOS HIG icon canvas: 824x824 squircle inside 1024x1024 transparent frame
    let iconSize = CGFloat(size) * (824.0 / 1024.0)
    let iconRect = CGRect(
        x: (CGFloat(size) - iconSize) / 2,
        y: (CGFloat(size) - iconSize) / 2,
        width: iconSize,
        height: iconSize
    )
    let sq = squirclePath(in: iconRect)

    // Subtle standard macOS icon drop shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -CGFloat(size) * (10.0 / 1024.0)),
        blur: CGFloat(size) * (18.0 / 1024.0),
        color: CGColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 0.22)
    )
    ctx.addPath(sq)
    ctx.setFillColor(CGColor(red: 0.99, green: 0.99, blue: 1.0, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Pearl-white surface inside squircle
    ctx.saveGState()
    ctx.addPath(sq)
    ctx.clip()

    let cs = CGColorSpaceCreateDeviceRGB()
    let bg = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(red: 1.00, green: 1.00, blue: 1.00, alpha: 1.0),
            CGColor(red: 0.968, green: 0.972, blue: 0.985, alpha: 1.0),
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawLinearGradient(
        bg,
        start: CGPoint(x: iconRect.midX, y: iconRect.maxY),
        end: CGPoint(x: iconRect.midX, y: iconRect.minY),
        options: []
    )

    // C2 Symbol: four rounded scan corners + centered download arrow
    let path = CGMutablePath()
    // Slightly bolder stroke for crisp visibility at 16px/32px
    let lw = iconRect.width * 0.068
    let a: CGFloat = 0.21
    let b: CGFloat = 0.79
    let arm: CGFloat = 0.145
    let cr: CGFloat = 0.075

    // Top-left scan corner
    path.move(to: p(iconRect, a, b - arm))
    path.addLine(to: p(iconRect, a, b - cr))
    path.addQuadCurve(to: p(iconRect, a + cr, b), control: p(iconRect, a, b))
    path.addLine(to: p(iconRect, a + arm, b))

    // Top-right scan corner
    path.move(to: p(iconRect, b - arm, b))
    path.addLine(to: p(iconRect, b - cr, b))
    path.addQuadCurve(to: p(iconRect, b, b - cr), control: p(iconRect, b, b))
    path.addLine(to: p(iconRect, b, b - arm))

    // Bottom-left scan corner
    path.move(to: p(iconRect, a, a + arm))
    path.addLine(to: p(iconRect, a, a + cr))
    path.addQuadCurve(to: p(iconRect, a + cr, a), control: p(iconRect, a, a))
    path.addLine(to: p(iconRect, a + arm, a))

    // Bottom-right scan corner
    path.move(to: p(iconRect, b - arm, a))
    path.addLine(to: p(iconRect, b - cr, a))
    path.addQuadCurve(to: p(iconRect, b, a + cr), control: p(iconRect, b, a))
    path.addLine(to: p(iconRect, b, a + arm))

    // Centered crisp download arrow
    path.move(to: p(iconRect, 0.50, 0.65))
    path.addLine(to: p(iconRect, 0.50, 0.36))
    path.move(to: p(iconRect, 0.38, 0.47))
    path.addLine(to: p(iconRect, 0.50, 0.35))
    path.addLine(to: p(iconRect, 0.62, 0.47))

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -iconRect.height * 0.012),
        blur: iconRect.width * 0.026,
        color: CGColor(red: 0.20, green: 0.25, blue: 0.55, alpha: 0.14)
    )
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    ctx.addPath(path)
    ctx.setLineWidth(lw)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    fillWithMuseGradient(ctx: ctx, rect: iconRect)
    ctx.endTransparencyLayer()
    ctx.restoreGState()

    // Crisp hairline inner rim for light/dark wallpaper separation
    ctx.addPath(sq)
    ctx.setStrokeColor(CGColor(red: 0.85, green: 0.87, blue: 0.91, alpha: 0.78))
    ctx.setLineWidth(CGFloat(size) * 0.004)
    ctx.strokePath()

    ctx.restoreGState()
    NSGraphicsContext.restoreGraphicsState()

    let img = NSImage(size: NSSize(width: size, height: size))
    img.addRepresentation(rep)
    return img
}

let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "/Users/yiwen/.gemini/antigravity/brain/fe258fd2-bf32-4b1e-8b34-72acd7b4672c/scratch/AppIcon-1024.png"

let image = renderC2TransparentIcon(size: 1024)
guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    fputs("Failed to encode PNG\n", stderr)
    exit(1)
}
try png.write(to: URL(fileURLWithPath: outputPath))
print("Wrote \(outputPath)")
