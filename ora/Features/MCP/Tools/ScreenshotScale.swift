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

    // Returns the region [x0, y0, x1, y1] as a rectangle clamped to the viewport, or throws when nothing is left.
    static func zoomArea(region: [Double], viewportWidth: Double, viewportHeight: Double) throws -> CGRect {
        guard region.count == 4, region.allSatisfy(\.isFinite) else {
            throw AgentError("region must be four finite numbers [x0, y0, x1, y1].")
        }
        let x0 = min(max(min(region[0], region[2]), 0), viewportWidth)
        let y0 = min(max(min(region[1], region[3]), 0), viewportHeight)
        let x1 = min(max(max(region[0], region[2]), 0), viewportWidth)
        let y1 = min(max(max(region[1], region[3]), 0), viewportHeight)
        guard x1 > x0, y1 > y0 else {
            throw AgentError("region must have a width and a height and lie inside the viewport.")
        }
        return CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }
}
