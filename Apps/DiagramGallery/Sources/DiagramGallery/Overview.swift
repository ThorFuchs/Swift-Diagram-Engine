import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

/// Overview images: every example of an engine on one contact sheet, drawn
/// by the engine itself.
///
/// `swift run diagram-gallery-overview` writes one JPEG per engine.
@MainActor public enum Overview {
    /// The environment variable that names a folder of drawings. The tests
    /// keep every example they draw there, so the sheets don't draw it again.
    public static let drawingsVariable = "DIAGRAM_GALLERY_DRAWINGS"

    /// One field of a sheet. Without a drawing it says so.
    struct Tile {
        let caption: String
        let pdf: Data?
    }

    /// What a sheet shows.
    public struct Report: Sendable {
        public let examples: Int
        /// The examples that did not draw, with the engine's message.
        public let failures: [String]
    }

    /// Writes the sheet of an engine as JPEG.
    ///
    /// - Parameter drawings: A folder ``keep(_:of:in:)`` wrote to. Examples
    ///   missing there are drawn now.
    public static func write(_ engine: GalleryEngine, from catalogue: Catalogue, drawings: URL? = nil,
                             to file: URL) async throws -> Report {
        var tiles: [Tile] = [], failures: [String] = []
        for example in catalogue.examples(of: engine) {
            var pdf = drawings.flatMap { try? Data(contentsOf: location(of: example, in: $0)) }
            if pdf == nil {
                do {
                    pdf = try await GalleryRenderer.draw(engine, source: example.source, dark: false, hints: example.hints).pdf
                } catch {
                    failures.append("\(example.id): \(error)")
                }
            }
            if let data = pdf, page(of: data) == nil {
                failures.append("\(example.id): the PDF has no readable page")
                pdf = nil
            }
            tiles.append(Tile(caption: caption(of: example), pdf: pdf))
        }
        guard let image = sheet(title: "\(engine.package): \(tiles.count)", tiles: tiles), let data = jpeg(image) else {
            throw DrawingFailure("The overview of \(engine.title) could not be drawn.")
        }
        try data.write(to: file, options: .atomic)
        return Report(examples: tiles.count, failures: failures)
    }

    /// Keeps an example's drawing for a later sheet.
    static func keep(_ drawing: Drawing, of example: GalleryExample, in folder: URL) throws {
        let file = location(of: example, in: folder)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try drawing.pdf.write(to: file, options: .atomic)
    }

    private static func location(of example: GalleryExample, in folder: URL) -> URL {
        folder.appending(path: example.id + ".pdf")
    }

    /// The file without its extensions: `bar/variation-waterfall`.
    static func caption(of example: GalleryExample) -> String {
        let folder = (example.file as NSString).deletingLastPathComponent
        let name = (example.file as NSString).lastPathComponent.prefix { $0 != "." }
        return folder.isEmpty ? String(name) : "\(folder)/\(name)"
    }

    // MARK: - Layout, in pixels

    static let width = 3600
    private static let margin: CGFloat = 48, gap: CGFloat = 20, padding: CGFloat = 14
    private static let header: CGFloat = 80, captionHeight: CGFloat = 36

    /// Fewer examples get larger fields.
    static func columns(for count: Int) -> Int {
        switch count {
        case ...16: 4
        case ...60: 6
        default: 9
        }
    }

    static func sheet(title: String, tiles: [Tile]) -> CGImage? {
        let columnCount = columns(for: tiles.count)
        let rows = (tiles.count + columnCount - 1) / columnCount
        let tileWidth = (CGFloat(width) - 2 * margin - CGFloat(columnCount - 1) * gap) / CGFloat(columnCount)
        let artWidth = tileWidth - 2 * padding, artHeight = (artWidth * 0.8).rounded()
        let tileHeight = artHeight + captionHeight + 2 * padding
        let height = 2 * margin + header + CGFloat(rows) * tileHeight + CGFloat(max(rows - 1, 0)) * gap
        guard let context = CGContext(data: nil, width: width, height: Int(height.rounded(.up)), bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.setFillColor(gray(1))
        context.fill(CGRect(x: 0, y: 0, width: context.width, height: context.height))
        let top = CGFloat(context.height) - margin
        text(title, size: 52, bold: true, at: CGPoint(x: margin, y: top - 44), width: CGFloat(width) - 2 * margin, in: context)

        for (index, tile) in tiles.enumerated() {
            let column = CGFloat(index % columnCount), row = CGFloat(index / columnCount)
            let frame = CGRect(x: margin + column * (tileWidth + gap),
                               y: top - header - row * (tileHeight + gap) - tileHeight,
                               width: tileWidth, height: tileHeight)
            context.addPath(CGPath(roundedRect: frame.insetBy(dx: 1, dy: 1), cornerWidth: 12, cornerHeight: 12, transform: nil))
            context.setStrokeColor(gray(0.86))
            context.setLineWidth(2)
            context.strokePath()

            let art = CGRect(x: frame.minX + padding, y: frame.maxY - padding - artHeight, width: artWidth, height: artHeight)
            if let drawing = tile.pdf.flatMap(page(of:)) {
                draw(drawing, in: art, of: context)
            } else {
                text("Did not draw", size: 24, at: CGPoint(x: art.minX, y: art.midY), width: artWidth, in: context)
            }
            text(tile.caption, size: 22, at: CGPoint(x: art.minX, y: frame.minY + padding + 6), width: artWidth, in: context)
        }
        return context.makeImage()
    }

    /// The first page, if it has an area.
    private static func page(of pdf: Data) -> CGPDFPage? {
        guard let provider = CGDataProvider(data: pdf as CFData), let page = CGPDFDocument(provider)?.page(at: 1) else { return nil }
        let box = page.getBoxRect(.mediaBox)
        return box.width > 0 && box.height > 0 ? page : nil
    }

    /// Fits the page into the field, centred. The PDF stays vector until here.
    private static func draw(_ page: CGPDFPage, in field: CGRect, of context: CGContext) {
        let box = page.getBoxRect(.mediaBox)
        let scale = min(field.width / box.width, field.height / box.height)
        let size = CGSize(width: box.width * scale, height: box.height * scale)
        context.saveGState()
        context.translateBy(x: field.midX - size.width / 2, y: field.midY - size.height / 2)
        context.clip(to: CGRect(origin: .zero, size: size))
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -box.minX, y: -box.minY)
        context.drawPDFPage(page)
        context.restoreGState()
    }

    /// One line, shortened with an ellipsis where it is too long.
    private static func text(_ string: String, size: CGFloat, bold: Bool = false, at point: CGPoint, width: CGFloat,
                             in context: CGContext) {
        guard let font = CTFontCreateUIFontForLanguage(bold ? .emphasizedSystem : .system, size, nil) else { return }
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): gray(0.2),
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: attributes))
        let ellipsis = CTLineCreateWithAttributedString(NSAttributedString(string: "…", attributes: attributes))
        context.textMatrix = .identity // a page drawn before may have changed it
        context.textPosition = point
        CTLineDraw(CTLineCreateTruncatedLine(line, Double(width), .end, ellipsis) ?? line, context)
    }

    private static func gray(_ value: CGFloat) -> CGColor {
        CGColor(srgbRed: value, green: value, blue: value, alpha: 1)
    }

    private static func jpeg(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
