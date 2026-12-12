#if DEBUG
    import AppKit
    import os.log

    private let logger = Logger(subsystem: "com.orabrowser.ora", category: "MCP")

    @MainActor
    enum AgentRenderCheck {
        // Logs whether a tab's page answers scripts and paints, to prove background tabs render.
        static func log(tabID: Int, page: AgentPage, isActiveTab: Bool) async {
            let title = (try? await page.evaluate("document.title", in: .page)) as? String ?? "<no answer>"
            do {
                let image = try await page.snapshot(rect: nil)
                let colors = distinctColors(in: image)
                logger.info(
                    """
                    render check tab=\(tabID, privacy: .public) active=\(isActiveTab, privacy: .public) \
                    title=\(title, privacy: .public) snapshot=\(Int(image.size.width), privacy: .public)x\
                    \(Int(image.size.height), privacy: .public) colors=\(colors, privacy: .public)
                    """
                )
            } catch {
                logger.error(
                    """
                    render check tab=\(tabID, privacy: .public) title=\(title, privacy: .public) \
                    snapshot failed: \(error.localizedDescription, privacy: .public)
                    """
                )
            }
        }

        // Counts the distinct colours in a 32x32 downscale of an image (1 means blank).
        static func distinctColors(in image: NSImage) -> Int {
            let side = 32
            guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
                  let context = CGContext(
                      data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  )
            else {
                return 0
            }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))
            guard let data = context.data else { return 0 }
            let pixels = data.bindMemory(to: UInt32.self, capacity: side * side)
            return Set((0 ..< side * side).map { pixels[$0] }).count
        }
    }
#endif
