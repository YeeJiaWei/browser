import Foundation

enum ScreenshotScale {
    static let maxImageSide = 1568.0

    // Returns the scale for a viewport screenshot: CSS size at most, longest side at most 1568 px.
    static func screenshot(width: Double, height: Double, dpr: Double, factor: Double) -> Double {
        min(maxImageSide / max(width, height), 1) * factor / dpr
    }

    // Returns the scale for a zoomed region, enlarging up to the device's real pixels.
    static func zoom(width: Double, height: Double, dpr: Double) -> Double {
        min(maxImageSide / max(width, height), dpr) / dpr
    }

    // Returns the pixel size of an image of a CSS area at a scale.
    static func outputSize(width: Double, height: Double, scale: Double, dpr: Double) -> (width: Int, height: Int) {
        (Int((width * scale * dpr).rounded()), Int((height * scale * dpr).rounded()))
    }
}
