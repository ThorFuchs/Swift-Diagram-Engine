import SwiftUI
import ImageIO
import UniformTypeIdentifiers
#if os(macOS)
import AppKit
#else
import UIKit
#endif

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

    func type(for engine: GalleryEngine) -> UTType {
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
        #if os(macOS)
        let board = NSPasteboard.general
        board.clearContents()
        let item = NSPasteboardItem()
        item.setData(drawing.pdf, forType: .pdf)
        if let png = png(drawing.pdf, scale: 2) { item.setData(png, forType: .png) }
        if let svg = drawing.svg { item.setString(svg, forType: NSPasteboard.PasteboardType(UTType.svg.identifier)) }
        item.setString(source, forType: .string)
        board.writeObjects([item])
        #else
        var item: [String: Any] = [UTType.pdf.identifier: drawing.pdf, UTType.utf8PlainText.identifier: source]
        if let png = png(drawing.pdf, scale: 2) { item[UTType.png.identifier] = png }
        if let svg = drawing.svg { item[UTType.svg.identifier] = Data(svg.utf8) }
        UIPasteboard.general.setItems([item])
        #endif
    }

    static func copySource(_ source: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(source, forType: .string)
        #else
        UIPasteboard.general.string = source
        #endif
    }

    /// The name of the file a drawing is written to.
    static func fileName(_ format: ExportFormat, engine: GalleryEngine, name: String) -> String {
        let ext = format == .source ? engine.fileExtension : (format.type(for: engine).preferredFilenameExtension ?? format.rawValue)
        return name + "." + ext
    }

    #if os(macOS)
    /// Asks where to save and writes the file.
    static func save(_ format: ExportFormat, drawing: Drawing?, source: String, engine: GalleryEngine, name: String) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [format.type(for: engine)]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.nameFieldStringValue = fileName(format, engine: engine, name: name)
        panel.title = "Save \(format.title)"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try data(format, drawing: drawing, source: source).write(to: url, options: .atomic)
        } catch {
            NSAlert(error: error).runModal()
        }
    }
    #endif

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
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}

/// Writes a drawing in one format: a save panel on the Mac, the share sheet on iPhone and iPad.
struct ExportButton: View {
    let format: ExportFormat
    let drawing: Drawing?
    let source: String
    let engine: GalleryEngine
    let name: String

    var body: some View {
        #if os(macOS)
        Button("\(format.title)…", systemImage: format.symbol) {
            Export.save(format, drawing: drawing, source: source, engine: engine, name: name)
        }
        .disabled(!format.isAvailable(for: drawing))
        #else
        let file = SharedFile(format: format, drawing: drawing, source: source,
                              fileName: Export.fileName(format, engine: engine, name: name))
        ShareLink(item: file, preview: SharePreview(file.fileName)) {
            Label(format.title, systemImage: format.symbol)
        }
        .disabled(!format.isAvailable(for: drawing))
        #endif
    }
}

#if !os(macOS)
/// A drawing on its way to the share sheet. The file is written only when an app asks for it.
struct SharedFile: Transferable, Sendable {
    let format: ExportFormat
    let drawing: Drawing?
    let source: String
    let fileName: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .pdf) { try await $0.write() }
            .exportingCondition { $0.format == .pdf }
        FileRepresentation(exportedContentType: .svg) { try await $0.write() }
            .exportingCondition { $0.format == .svg }
        FileRepresentation(exportedContentType: .png) { try await $0.write() }
            .exportingCondition { $0.format == .png }
        FileRepresentation(exportedContentType: .plainText) { try await $0.write() }
            .exportingCondition { $0.format == .source }
    }

    private func write() async throws -> SentTransferredFile {
        let data = try await Export.data(format, drawing: drawing, source: source)
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: fileName)
        try data.write(to: file, options: .atomic)
        return SentTransferredFile(file)
    }
}
#endif

extension String {
    /// A file name from a title: letters, digits and dashes.
    var fileName: String {
        let words = lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
        return words.isEmpty ? "diagram" : words.joined(separator: "-")
    }
}
