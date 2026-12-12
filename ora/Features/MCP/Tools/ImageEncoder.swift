import AppKit

enum ImageEncoder {
    // Draws an image at an exact pixel size and returns it as base64 JPEG (quality 80).
    static func jpegBase64(_ image: NSImage, width: Int, height: Int) throws -> String {
        guard width > 0, height > 0,
              let bitmap = NSBitmapImageRep(
                  bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
                  hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
              ),
              let context = NSGraphicsContext(bitmapImageRep: bitmap)
        else {
            throw AgentError("Ora could not encode the screenshot.")
        }
        bitmap.size = NSSize(width: width, height: height)
        let bounds = NSRect(x: 0, y: 0, width: width, height: height)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        NSColor.white.setFill()
        bounds.fill()
        image.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        guard let data = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.8]) else {
            throw AgentError("Ora could not encode the screenshot.")
        }
        return data.base64EncodedString()
    }
}
