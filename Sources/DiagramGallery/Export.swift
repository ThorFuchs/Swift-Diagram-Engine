import AppKit
import UniformTypeIdentifiers

/// The files the gallery writes for a drawing.
enum ExportFormat: String, CaseIterable, Identifiable, Sendable {
    case pdf, svg, png, source

    var id: Self { self }

    var title: String {
        switch self {
        case .pdf: "PDF"
        case .svg: "SVG"
        case .png: "PNG"
        case .source: "Source"
        }
    }

    var symbol: String {
        switch self {
        case .pdf: "doc.richtext"
        case .svg: "square.on.circle"
        case .png: "photo"
        case .source: "chevron.left.forwardslash.chevron.right"
        }
    }

    func type(for engine: DiagramEngine) -> UTType {
        switch self {
        case .pdf: .pdf
        case .svg: .svg
        case .png: .png
        case .source: UTType(filenameExtension: engine.fileExtension) ?? .plainText
        }
    }

    /// Whether the drawing can be written in this format.
    func isAvailable(for drawing: Drawing?) -> Bool {
        switch self {
        case .pdf, .png: drawing != nil
        case .svg: drawing?.svg != nil
        case .source: true
        }
    }
}

/// Copy, Save As and the bitmap rendering they share.
@MainActor enum Export {
    /// The bytes of a drawing in a format.
    static func data(_ format: ExportFormat, drawing: Drawing?, source: String) throws -> Data {
        switch format {
        case .pdf:
            guard let drawing else { throw DrawingFailure("Nothing is drawn yet.") }
            return drawing.pdf
        case .svg:
            guard let svg = drawing?.svg else { throw DrawingFailure("This engine draws no SVG.") }
            return Data(svg.utf8)
        case .png:
            guard let drawing, let png = png(drawing.pdf, scale: 3) else { throw DrawingFailure("The PNG could not be drawn.") }
            return png
        case .source:
            return Data(source.utf8)
        }
    }

    /// Puts the drawing on the pasteboard as PDF and PNG, so it pastes into
    /// Keynote, Pages, Mail or Preview as vectors where they're accepted and
    /// as pixels elsewhere; the source goes along as text.
    static func copy(_ drawing: Drawing, source: String) {
        let board = NSPasteboard.general
        board.clearContents()
        let item = NSPasteboardItem()
        item.setData(drawing.pdf, forType: .pdf)
        if let png = png(drawing.pdf, scale: 2) { item.setData(png, forType: .png) }
        if let svg = drawing.svg { item.setString(svg, forType: NSPasteboard.PasteboardType(UTType.svg.identifier)) }
        item.setString(source, forType: .string)
        board.writeObjects([item])
    }

    static func copySource(_ source: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(source, forType: .string)
    }

    /// Asks where to save and writes the file.
    static func save(_ format: ExportFormat, drawing: Drawing?, source: String, engine: DiagramEngine, name: String) {
        let panel = NSSavePanel()
        let type = format.type(for: engine)
        panel.allowedContentTypes = [type]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        let ext = format == .source ? engine.fileExtension : (type.preferredFilenameExtension ?? format.rawValue)
        panel.nameFieldStringValue = name + "." + ext
        panel.title = "Save \(format.title)"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try data(format, drawing: drawing, source: source).write(to: url, options: .atomic)
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    /// Asks for a source file.
    static func chooseFile() -> URL? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = DiagramEngine.openableTypes
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.title = "Open a Diagram"
        panel.message = "Mermaid, PlantUML, DOT, Typst, TeX, or a Vega-Lite, ECharts or G2 JSON file"
        return panel.runModal() == .OK ? panel.url : nil
    }

    /// The first page of a PDF as PNG at `scale` pixels per point.
    static func png(_ pdf: Data, scale: CGFloat) -> Data? {
        guard let provider = CGDataProvider(data: pdf as CFData),
              let document = CGPDFDocument(provider),
              let page = document.page(at: 1) else { return nil }
        let box = page.getBoxRect(.mediaBox)
        let width = Int((box.width * scale).rounded(.up)), height = Int((box.height * scale).rounded(.up))
        guard width > 0, height > 0,
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -box.minX, y: -box.minY)
        context.drawPDFPage(page)
        guard let image = context.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }
}

extension String {
    /// A file name from a title: letters, digits and dashes.
    var fileName: String {
        let words = lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
        return words.isEmpty ? "diagram" : words.joined(separator: "-")
    }
}
