import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation

enum QRCodeGenerator {
    private static let context = CIContext(options: [.useSoftwareRenderer: false])

    /// Generate a crisp, non-interpolated QR code NSImage for the given string.
    /// - Parameters:
    ///   - string: Payload to encode (e.g. share URL).
    ///   - scale: Integer pixel scale multiplier per QR module.
    ///   - quietZoneModules: White border width in QR modules.
    static func generateImage(
        from string: String,
        scale: Int = 10,
        quietZoneModules: Int = 2
    ) -> NSImage? {
        guard let data = string.data(using: .utf8) else { return nil }

        let filter = CIFilter.qrCodeGenerator()
        filter.message = data
        filter.correctionLevel = "M"

        guard let rawImage = filter.outputImage else { return nil }

        let extent = rawImage.extent.integral
        let moduleWidth = Int(extent.width)
        let moduleHeight = Int(extent.height)
        guard moduleWidth > 0, moduleHeight > 0 else { return nil }

        let clampedScale = max(1, scale)
        let padding = max(0, quietZoneModules)
        let totalModulesX = moduleWidth + padding * 2
        let totalModulesY = moduleHeight + padding * 2
        let pixelWidth = totalModulesX * clampedScale
        let pixelHeight = totalModulesY * clampedScale

        guard let rawCGImage = context.createCGImage(rawImage, from: extent) else {
            return nil
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let bitmapContext = CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        bitmapContext.interpolationQuality = .none
        bitmapContext.setShouldAntialias(false)

        // Solid white background for reliable scanning in dark mode.
        bitmapContext.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        bitmapContext.fill(CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))

        let drawRect = CGRect(
            x: padding * clampedScale,
            y: padding * clampedScale,
            width: moduleWidth * clampedScale,
            height: moduleHeight * clampedScale
        )
        bitmapContext.draw(rawCGImage, in: drawRect)

        guard let finalCGImage = bitmapContext.makeImage() else {
            return nil
        }

        return NSImage(
            cgImage: finalCGImage,
            size: NSSize(width: pixelWidth, height: pixelHeight)
        )
    }
}
