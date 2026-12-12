import AppKit

@MainActor
enum ComputerCapture {
    // Action `screenshot`: the viewport at 1 image pixel per CSS pixel (or smaller with scale), as JPEG.
    static func screenshot(_ request: ComputerRequest) async throws -> [ToolContent] {
        let factor = min(max(request.arguments.number("scale") ?? 1, 0.1), 1)
        let viewport = try await PageViewport.read(request.page)
        let scale = ScreenshotScale.screenshot(
            width: viewport.width, height: viewport.height, dpr: viewport.dpr, factor: factor
        )
        let size = ScreenshotScale.outputSize(
            width: viewport.width, height: viewport.height, scale: scale, dpr: viewport.dpr
        )
        let area = CGRect(x: 0, y: 0, width: viewport.width, height: viewport.height)
        let image = try await capture(request.page, area: area, width: size.width, height: size.height)
        let ratio = String(format: "%.4f", viewport.width / Double(max(size.width, 1)))
        let note = "Screenshot \(size.width)x\(size.height) px of a \(ComputerRequest.number(viewport.width))x"
            + "\(ComputerRequest.number(viewport.height)) CSS px viewport. "
            + "Coordinates are CSS px: multiply image x by \(ratio)."
        return [.text(note), image]
    }

    // Action `zoom`: a region of the viewport enlarged up to the screen's real pixels, as JPEG.
    static func zoom(_ request: ComputerRequest) async throws -> [ToolContent] {
        guard let region = request.arguments.numbers("region", count: 4) else {
            throw AgentError("region [x0, y0, x1, y1] is required for zoom.")
        }
        let (x0, y0) = (min(region[0], region[2]), min(region[1], region[3]))
        let (x1, y1) = (max(region[0], region[2]), max(region[1], region[3]))
        let (width, height) = (x1 - x0, y1 - y0)
        guard width > 0, height > 0 else { throw AgentError("region must have a width and a height.") }
        let viewport = try await PageViewport.read(request.page)
        let scale = ScreenshotScale.zoom(width: width, height: height, dpr: viewport.dpr)
        let size = ScreenshotScale.outputSize(width: width, height: height, scale: scale, dpr: viewport.dpr)
        let area = CGRect(x: x0, y: y0, width: width, height: height)
        let image = try await capture(request.page, area: area, width: size.width, height: size.height)
        let corners = [x0, y0, x1, y1].map(ComputerRequest.number).joined(separator: ", ")
        return [.text("Zoom \(size.width)x\(size.height) px of region [\(corners)] (CSS px of the viewport)."), image]
    }

    // Snapshots a CSS area of the viewport and encodes it at a pixel size.
    private static func capture(_ page: AgentPage, area: CGRect, width: Int, height: Int) async throws -> ToolContent {
        let scale = page.pageScale
        let rect = CGRect(
            x: area.minX * scale, y: area.minY * scale, width: area.width * scale, height: area.height * scale
        )
        let image: NSImage
        do {
            image = try await page.snapshot(rect: rect)
        } catch {
            throw AgentError("The tab did not paint a frame: \(error.localizedDescription)")
        }
        return try .image(base64: ImageEncoder.jpegBase64(image, width: width, height: height), mimeType: "image/jpeg")
    }
}
