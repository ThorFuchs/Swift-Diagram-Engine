// SPDX-License-Identifier: Apache-2.0
import Diagrams
import Foundation
#if canImport(CryptoKit)
import CryptoKit
#else
import Crypto
#endif
#if canImport(FoundationXML)
import FoundationXML
#endif
#if canImport(PDFKit)
import CoreGraphics
import ImageIO
import PDFKit
#endif

func digest(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
func digest(_ text: String) -> String { digest(Data(text.utf8)) }

/// Reads drawings back. A file that decodes can still be blank, cut off or without its words, so each of these
/// is looked at.
struct DrawingCheck {
    /// Words from the data, at least one of which a sound drawing has.
    var labels: [String]
    /// Words that the drawing has to have, because an option adds them.
    var shows: [String]
    /// Words that it can't have.
    var hides: [String] = []
    /// Whether the projection has named the option as left out, so that its words may be missing.
    var isNamed = false
    /// Whether the engine draws glyphs as shapes, so that its files have no words to look for.
    var isOutlined: Bool

    func output(_ format: String, of artwork: DiagramArtwork) -> Output {
        switch format {
        case "svg": svg(artwork)
        case "pdf": pdf(artwork)
        case "png": png(artwork)
        default: Output(format: format, step: Step(.unsupported, "unknownFormat"))
        }
    }

    /// What the words say about a drawing that is otherwise sound.
    private func judge(_ output: inout Output, text: String) {
        output.text = isOutlined ? "outlines" : "searchable"
        output.step = Step(.passed)
        guard !isOutlined else { return }
        // A renderer breaks lines and hyphenates, so the words are compared without what lies between them.
        func plain(_ text: String) -> String {
            text.precomposedStringWithCompatibilityMapping.lowercased().filter { $0.isLetter || $0.isNumber }
        }
        let drawn = plain(text), lost = shows.filter { !drawn.contains(plain($0)) }, stale = hides.filter { drawn.contains(plain($0)) }
        if !shows.isEmpty { (output.wordsExpected, output.wordsFound) = (shows.count, shows.count - lost.count) }
        output.labelsExpected = labels.count
        output.labelsFound = labels.filter { drawn.contains(plain($0)) }.count
        if !stale.isEmpty {
            output.step = Step(.failed, "staleValue", "The drawing still has: \(stale.joined(separator: ", "))")
        } else if !lost.isEmpty, !isNamed {
            output.step = Step(.failed, "optionNotVisible", "The drawing doesn't have: \(lost.joined(separator: ", "))")
        } else if !labels.isEmpty, output.labelsFound == 0 {
            output.step = Step(.unknown, "noLabelFound", "None of these is in the drawing's text: \(labels.joined(separator: ", "))")
        }
    }

    // MARK: SVG

    func svg(_ artwork: DiagramArtwork) -> Output {
        var output = Output(format: "svg", step: Step(.passed))
        guard let source = artwork.svg else {
            output.step = Step(.unsupported, "noSVG", "The drawing has no SVG.")
            return output
        }
        output.digest = digest(source)
        let reader = SVGReader(), parser = XMLParser(data: Data(source.utf8))
        parser.delegate = reader
        guard parser.parse(), reader.isSVG, reader.isClosed else {
            output.step = Step(.failed, "undecodable", "The file is no well-formed SVG.")
            return output
        }
        (output.width, output.height, output.elements) = (artwork.width, artwork.height, reader.elements)
        if !reader.layers.isEmpty { output.layers = reader.layers }
        if let place = reader.invalidNumber {
            output.step = Step(.failed, "invalidNumber", place)
        } else if reader.elements < 2 {
            output.step = Step(.failed, "blank", "The SVG has \(reader.elements) shapes and texts.")
        } else if let size = reader.size, abs(size.width / size.height - artwork.width / artwork.height) > 0.02 * artwork.width / artwork.height {
            output.step = Step(.failed, "wrongSize", "The SVG is \(size.width) × \(size.height), the drawing \(artwork.width) × \(artwork.height).")
        } else {
            judge(&output, text: reader.text)
        }
        return output
    }

    // MARK: PDF and PNG

    func pdf(_ artwork: DiagramArtwork) -> Output {
        var output = Output(format: "pdf", step: Step(.unknown, "noDecoder", "This platform can't read a PDF back."))
        output.digest = digest(artwork.pdf)
        #if canImport(PDFKit)
        guard let document = PDFDocument(data: artwork.pdf), let page = document.page(at: 0) else {
            output.step = Step(.failed, "undecodable", "The file is no PDF with a page.")
            return output
        }
        let box = page.bounds(for: .mediaBox)
        (output.width, output.height, output.pages) = (Double(box.width).rounded(toPlaces: 2), Double(box.height).rounded(toPlaces: 2), document.pageCount)
        if document.pageCount != 1 {
            output.step = Step(.failed, "wrongPageCount", "The PDF has \(document.pageCount) pages.")
        } else if abs(box.width - artwork.width) > 1 || abs(box.height - artwork.height) > 1 {
            output.step = Step(.failed, "wrongSize", "The page is \(box.width) × \(box.height), the drawing \(artwork.width) × \(artwork.height).")
        } else {
            judge(&output, text: page.string ?? "")
            if output.step.state == .passed, let word = labels.first(where: { label in
                document.findString(label, withOptions: []).contains { found in
                    let bounds = found.bounds(for: page)
                    return !bounds.isEmpty && !box.insetBy(dx: -1, dy: -1).contains(bounds)
                }
            }) {
                output.step = Step(.failed, "outsidePage", "\(word) reaches beyond the page.")
            }
        }
        #endif
        return output
    }

    func png(_ artwork: DiagramArtwork) -> Output {
        var output = Output(format: "png", step: Step(.unknown, "noDecoder", "This platform can't draw a PDF as pixels."))
        #if canImport(PDFKit)
        do {
            let data = try artwork.png(scale: 1)
            guard let source = CGImageSourceCreateWithData(data as CFData, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
                output.step = Step(.failed, "undecodable", "The file is no image.")
                return output
            }
            (output.width, output.height) = (Double(image.width), Double(image.height))
            guard image.width == Int(artwork.width.rounded(.up)), image.height == Int(artwork.height.rounded(.up)) else {
                output.step = Step(.failed, "wrongSize", "The image is \(image.width) × \(image.height), the drawing \(artwork.width) × \(artwork.height).")
                return output
            }
            guard let pixels = Self.pixels(image) else {
                output.step = Step(.unknown, "noDecoder", "The image has no pixels to read.")
                return output
            }
            output.digest = digest(pixels)
            let ink = Self.ink(pixels)
            output.ink = ink
            // The words of a picture are those of the PDF that it is made from.
            output.step = ink < 0.0005 ? Step(.failed, "blank", "Fewer than one pixel in 2000 differs from the ground.") : Step(.passed)
        } catch {
            output.step = Step(.failed, "undecodable", "\(error)")
        }
        #endif
        return output
    }

    /// The share of pixels that differ from the most common colour.
    static func ink(_ pixels: Data) -> Double {
        var counts: [UInt32: Int] = [:]
        pixels.withUnsafeBytes { bytes in for pixel in bytes.bindMemory(to: UInt32.self) { counts[pixel, default: 0] += 1 } }
        let all = counts.values.reduce(0, +)
        return all == 0 ? 0 : Double(all - (counts.values.max() ?? 0)) / Double(all)
    }

    #if canImport(PDFKit)
    private static func pixels(_ image: CGImage) -> Data? {
        var data = Data(count: image.width * image.height * 4)
        let isDrawn = data.withUnsafeMutableBytes { bytes in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: bytes.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                                          bytesPerRow: image.width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return true
        }
        return isDrawn ? data : nil
    }
    #endif
}

private final class SVGReader: NSObject, XMLParserDelegate {
    static let shapes: Set<String> = ["path", "rect", "circle", "ellipse", "line", "polyline", "polygon", "text", "image", "use", "foreignObject"]
    static let numbers: Set<String> = ["x", "y", "x1", "x2", "y1", "y2", "cx", "cy", "r", "rx", "ry", "width", "height", "d", "points", "transform", "viewBox"]

    var isSVG = false, elements = 0, text = "", invalidNumber: String?, size: (width: Double, height: Double)?
    /// Not every platform's parser reports a file that ends too early.
    var isClosed: Bool { depth == 0 }
    var layers: [String: Int] = [:]
    /// The layers around the current element, with the depth at which each begins.
    private var open: [(name: String, depth: Int)] = []
    private var depth = 0, definitions = 0, silent = 0

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        let name = name.split(separator: ":").last.map(String.init) ?? name
        if depth == 0 {
            isSVG = name == "svg"
            let box = attributes["viewBox"]?.split(whereSeparator: { " ,\n\t".contains($0) }).compactMap { Double($0) } ?? []
            if box.count == 4, box[2] > 0, box[3] > 0 { size = (box[2], box[3]) }
        }
        depth += 1
        if let layer = attributes["data-layer"] {
            open.append((layer, depth))
            layers[layer, default: 0] += 0
        }
        if ["defs", "clipPath", "mask", "symbol", "marker", "pattern"].contains(name) { definitions += 1 }
        if ["style", "title", "desc", "metadata", "script"].contains(name) { silent += 1 }
        if definitions == 0, Self.shapes.contains(name) {
            elements += 1
            if let layer = open.last { layers[layer.name, default: 0] += 1 }
        }
        for (key, value) in attributes where invalidNumber == nil && Self.numbers.contains(key) {
            if ["NaN", "undefined", "Infinity", "null"].contains(where: value.contains) { invalidNumber = "\(name) has \(key)=\"\(value.prefix(80))\"" }
        }
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        let name = name.split(separator: ":").last.map(String.init) ?? name
        if open.last?.depth == depth { open.removeLast() }
        depth -= 1
        if ["defs", "clipPath", "mask", "symbol", "marker", "pattern"].contains(name) { definitions -= 1 }
        if ["style", "title", "desc", "metadata", "script"].contains(name) { silent -= 1 }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if silent == 0 { text += string }
    }
}

private extension Double {
    func rounded(toPlaces places: Int) -> Double {
        let factor = pow(10, Double(places))
        return (self * factor).rounded() / factor
    }
}
