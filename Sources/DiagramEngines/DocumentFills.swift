// SPDX-License-Identifier: Apache-2.0
import ColorKit
import Diagrams
import Foundation
import Paint

/// Gradients and patterns for engines that know plain colours only.
///
/// Every filled colour gets a stand-in that differs by a step or two of one channel. The engine draws with the
/// stand-ins, and ``apply(to:)`` puts the gradients and patterns into the finished SVG. So only areas that the
/// engine itself coloured by category, or that a source gives the palette's colour, are filled. A colour that
/// stands for a number never equals a stand-in. If something goes wrong, the plain colour is left.
struct DocumentFills {
    /// A color of the style, its stand-in and the definition that takes its place.
    struct Entry {
        let color: DiagramColor
        let standIn: DiagramColor
        let id: String
        /// Whether the color belongs to nodes or groups, which may be ellipses. Otherwise ellipses are points.
        let isPart: Bool
        /// The `linearGradient` or `pattern` element.
        let definition: String
    }

    /// Where the fills come from.
    enum Origin {
        /// The categories of the palette, for charts.
        case palette
        /// The nodes and groups, for graphs.
        case parts
    }

    /// The style with the stand-ins in its palette and its accent, or in its parts.
    private(set) var style: DiagramStyle
    private(set) var entries: [Entry] = []

    /// Nil when the style has no gradient and no pattern that can be drawn.
    ///
    /// - Parameters:
    ///   - source: The stand-ins avoid the colours that it names.
    ///   - prefix: Starts the ids of the definitions, so that drawings on one page don't share them.
    init?(_ style: DiagramStyle, appearance: DiagramAppearance, source: String, prefix: String?, origin: Origin = .palette) {
        self.style = style
        let page = style.paper(for: appearance), lowercased = source.lowercased()
        let prefix = prefix ?? "fill"
        var taken = Set(style.palette + [style.accent, style.ink, style.background, style.lineColor].compactMap { $0 })
        taken.formUnion(style.parts.values.flatMap { [$0.fill, $0.ink, $0.lineColor].compactMap { $0 } })

        func add(_ fill: DiagramFill?, _ color: DiagramColor) -> DiagramColor? {
            let id = "\(prefix)-area-\(entries.count + 1)"
            guard let fill, let definition = Self.definition(of: fill, color: color, page: page, id: id),
                  let standIn = Self.neighbours(of: color).first(where: { !taken.contains($0) && !lowercased.contains($0.opaqueHex.lowercased()) })
            else { return nil }
            taken.insert(standIn)
            entries.append(Entry(color: color, standIn: standIn, id: id, isPart: origin == .parts, definition: definition))
            return standIn
        }

        switch origin {
        case .palette:
            for (index, color) in style.palette.enumerated() where index < style.fills.count {
                guard let standIn = add(style.fills[index], color) else { continue }
                self.style.palette[index] = standIn
                if style.accent == color, self.style.accent == color { self.style.accent = standIn }
            }
        case .parts:
            for part in [DiagramPart.node, .group] {
                guard let own = style.parts[part], let color = own.fill, color.alpha == 255,
                      Self.keepsText(own.ink ?? style.ink, readable: own.fillStyle, on: color, page: page),
                      let standIn = add(own.fillStyle, color) else { continue }
                self.style.parts[part]?.fill = standIn
            }
        }
        guard !entries.isEmpty else { return nil }
    }

    /// The fills of nodes and groups in the style of a request, or nil when there are none.
    init?(parts request: DiagramRequest) {
        guard let style = request.style else { return nil }
        self.init(style, appearance: request.appearance, source: request.source, prefix: request.idPrefix, origin: .parts)
    }

    /// The stand-in of each color, the first one where a palette repeats a color.
    var standIns: [DiagramColor: DiagramColor] {
        Dictionary(entries.map { ($0.color, $0.standIn) }, uniquingKeysWith: { first, _ in first })
    }

    /// Colours next to `color`, the closest first.
    private static func neighbours(of color: DiagramColor) -> [DiagramColor] {
        (1...8).flatMap { step -> [DiagramColor] in
            [\DiagramColor.blue, \.red, \.green].flatMap { channel in
                [step, -step].compactMap { change in
                    guard let value = UInt8(exactly: Int(color[keyPath: channel]) + change) else { return nil }
                    var near = color
                    near[keyPath: channel] = value
                    return near
                }
            }
        }
    }

    // MARK: - Definitions

    private static func definition(of fill: DiagramFill, color: DiagramColor, page: DiagramColor, id: String) -> String? {
        switch fill {
        case .plain:
            return nil
        case .gradient(let gradient):
            // The line through the middle that reaches the corners, as in CSS.
            let radians = gradient.angle * .pi / 180
            let x = cos(radians), y = sin(radians), length = (abs(x) + abs(y)) / 2
            func n(_ value: Double) -> String { DiagramStyle.number((value * 10000).rounded() / 10000) }
            let stops = gradient.stops.map { stop in
                "<stop offset=\"\(n(stop.offset))\" stop-color=\"\(stop.color.opaqueHex)\""
                    + (stop.color.alpha < 255 ? " stop-opacity=\"\(n(Double(stop.color.alpha) / 255))\"" : "") + "/>"
            }
            return "<linearGradient id=\"\(id)\" x1=\"\(n(0.5 - x * length))\" y1=\"\(n(0.5 - y * length))\""
                + " x2=\"\(n(0.5 + x * length))\" y2=\"\(n(0.5 + y * length))\">\(stops.joined())</linearGradient>"
        case .pattern(let pattern):
            guard let (tile, paint) = tile(pattern, color: color, page: page) else { return nil }
            return try? tile.svgPattern(id: id, fill: paint)
        }
    }

    /// Nil for a pattern that the catalogue does not have.
    private static func tile(_ pattern: DiagramPattern, color: DiagramColor, page: DiagramColor) -> (TilePattern, TileFill)? {
        func rgb(_ color: DiagramColor) -> RGBColor {
            RGBColor(red: Double(color.red) / 255, green: Double(color.green) / 255, blue: Double(color.blue) / 255)
        }
        return (try? TileCatalog.bundled().pattern(pattern.name)).map { tile in
            (tile, TileFill(tile, color: rgb(color), page: rgb(page), ground: pattern.background.map(rgb), cellWidth: pattern.size))
        }
    }

    /// Whether words in `ink` stay as readable on the fill as on its plain color.
    private static func keepsText(_ ink: DiagramColor?, readable fill: DiagramFill?, on color: DiagramColor, page: DiagramColor) -> Bool {
        guard let ink, DiagramStyle.isReadable(ink, on: color) else { return true }
        let grounds: [DiagramColor] = switch fill {
        case nil, .plain: []
        case .gradient(let gradient): gradient.stops.map(\.color)
        case .pattern(let pattern):
            tile(pattern, color: color, page: page)?.1.colors.values.compactMap { (try? $0.hex()).flatMap(DiagramColor.init(hex:)) } ?? []
        }
        return grounds.allSatisfy { DiagramStyle.isReadable(ink, on: $0) }
    }

    // MARK: - The finished drawing

    /// `svg` with the gradients and patterns in place of the stand-ins.
    ///
    /// Lines, text and points take the plain color. The dot of a legend is filled where the drawing has an area of
    /// the same category. The light gradient of the rounded look, which the projection writes into sources, gives
    /// way to the fill.
    func apply(to svg: String) -> String {
        var markup = SVGMarkup(svg)
        let gradients = markup.gradients
        /// The entry whose area `paint` is.
        func entry(_ paint: String?) -> Int? {
            guard let paint else { return nil }
            if let name = SVGMarkup.reference(paint) {
                guard let stops = gradients[name], stops.count == 2, let top = stops[0], let base = stops[1] else { return nil }
                return entries.firstIndex { ($0.color == base || $0.standIn == base) && Self.isLifted(top, from: base) }
            }
            return SVGMarkup.color(paint).flatMap { color in entries.firstIndex { $0.standIn.opaqueHex == color.opaqueHex } }
        }

        let shapes = markup.shapes
        let found = shapes.map { entry($0.fill) }
        let areas = Set(zip(shapes, found).compactMap { shape, index in
            index.flatMap { shape.isDot && !entries[$0].isPart ? nil : $0 }
        })
        var filled: Set<String> = [], used: Set<Int> = []
        for (shape, index) in zip(shapes, found) {
            if let index {
                guard !shape.isScaled || entries[index].isPart, areas.contains(index) else {
                    markup.setFill(entries[index].color.opaqueHex, of: shape)
                    continue
                }
                markup.setFill("url(#\(entries[index].id))", of: shape)
                used.insert(index)
                if let outline = shape.outline { filled.insert(outline) }
            } else if let outline = shape.outline, filled.contains(outline), let name = shape.fill.flatMap(SVGMarkup.reference),
                      let stops = gradients[name], !stops.isEmpty,
                      stops.allSatisfy({ $0.map { $0.red == 255 && $0.green == 255 && $0.blue == 255 } ?? false }) {
                // The white veil that gives a color scale of Vega-Lite its gradient.
                markup.setFill("none", of: shape)
            }
        }
        // What is left of the stand-ins: lines, text and points.
        var result = markup.result
        for entry in entries { result = SVGMarkup.replace(entry.standIn, by: entry.color, in: result) }
        let definitions = used.sorted().map { entries[$0].definition }.joined()
        guard !definitions.isEmpty, let start = SVGMarkup.contentStart(of: result) else { return result }
        result.insert(contentsOf: "<defs>\(definitions)</defs>", at: start)
        return result
    }

    /// Whether `top` is `base` moved towards white.
    private static func isLifted(_ top: DiagramColor, from base: DiagramColor) -> Bool {
        let channels = [(top.red, base.red), (top.green, base.green), (top.blue, base.blue)].map { (Double($0), Double($1)) }
        guard let widest = channels.min(by: { $0.1 < $1.1 }), widest.1 < 255 else { return false }
        let share = (widest.0 - widest.1) / (255 - widest.1)
        return share > 0 && share < 1 && channels.allSatisfy { abs($0.1 + (255 - $0.1) * share - $0.0) <= 2 }
    }
}

/// The few things that ``DocumentFills`` needs to know of an SVG text. It changes attributes in place and leaves
/// everything else alone.
struct SVGMarkup {
    struct Shape {
        /// The fill as written, in the attribute or in `style`.
        let fill: String?
        /// Where the fill stands.
        let fillRange: Range<String.Index>?
        /// The geometry and its place, to find a second shape on top.
        let outline: String?
        /// Whether the shape is a circle, a small symbol or the key of a legend, which are no areas on their own.
        let isDot: Bool
        /// Whether its own transform changes its size, which would also change the size of a pattern.
        let isScaled: Bool
    }

    private let text: String
    private(set) var shapes: [Shape] = []
    /// The colors of the stops of each linear gradient; nil for one that can't be read.
    private(set) var gradients: [String: [DiagramColor?]] = [:]
    private var edits: [Range<String.Index>: String] = [:]

    init(_ svg: String) {
        text = svg
        var gradient: String?
        // The open groups, and the places of fills that text takes from its group.
        var groups: [Substring?] = []
        var ofText: Set<String.Index> = []
        for tag in Self.tags(in: svg) {
            switch tag.name {
            // The key of a legend in Observable Plot is an `svg` with the color and a `rect` without one.
            case "g", "svg":
                if tag.isEnd { _ = groups.popLast() } else if !tag.isEmpty { groups.append(Self.fill(of: tag)) }
            case "text", "tspan":
                if !tag.isEnd, Self.fill(of: tag) == nil, let fill = groups.compactMap({ $0 }).last { ofText.insert(fill.startIndex) }
            case _ where tag.isEnd:
                continue
            case "linearGradient":
                gradient = tag.attributes["id"].map(String.init)
                if let gradient { gradients[gradient] = [] }
            case "stop":
                guard let gradient else { continue }
                let color = tag.attributes["stop-color"] ?? tag.attributes["style"].flatMap { Self.declaration("stop-color", in: $0) }
                gradients[gradient]?.append(color.flatMap(Self.color))
            case "path", "rect", "circle", "ellipse", "polygon":
                shapes.append(Self.shape(tag, group: groups.compactMap { $0 }.last))
            default:
                continue
            }
        }
        shapes.removeAll { $0.fillRange.map { ofText.contains($0.lowerBound) } ?? false }
    }

    /// The first call counts for shapes that share the fill of their group.
    mutating func setFill(_ fill: String, of shape: Shape) {
        if let range = shape.fillRange, edits[range] == nil { edits[range] = fill }
    }

    var result: String {
        var output = "", position = text.startIndex
        for (range, fill) in edits.sorted(by: { $0.key.lowerBound < $1.key.lowerBound }) {
            output += text[position..<range.lowerBound]
            output += fill
            position = range.upperBound
        }
        return output + text[position...]
    }

    // MARK: Reading

    private struct Tag {
        let name: Substring
        let isEnd: Bool
        /// Whether it closes itself.
        let isEmpty: Bool
        let attributes: [Substring: Substring]
    }

    /// The tags, with quoted values read as a whole.
    private static func tags(in svg: String) -> [Tag] {
        var tags: [Tag] = []
        for match in svg.matches(of: /<(\/?)([A-Za-z][\w:.-]*)((?:\s+[\w:.-]+\s*=\s*(?:"[^"]*"|'[^']*'))*)\s*(\/?)>/) {
            var attributes: [Substring: Substring] = [:]
            for one in match.3.matches(of: /([\w:.-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')/) {
                if let value = one.2 ?? one.3 { attributes[one.1] = value }
            }
            tags.append(Tag(name: match.2, isEnd: !match.1.isEmpty, isEmpty: !match.4.isEmpty, attributes: attributes))
        }
        return tags
    }

    /// The fill that a tag has itself. A declaration in `style` wins over the attribute.
    private static func fill(of tag: Tag) -> Substring? {
        tag.attributes["style"].flatMap { declaration("fill", in: $0) } ?? tag.attributes["fill"]
    }

    /// - Parameter group: The fill that the shape takes from its group when it has none.
    private static func shape(_ tag: Tag, group: Substring?) -> Shape {
        let fill = fill(of: tag) ?? group
        let transform = tag.attributes["transform"] ?? ""
        let path = tag.attributes["d"]
        return Shape(fill: fill.map(String.init), fillRange: fill.map { $0.startIndex..<$0.endIndex },
                     outline: path.map { "\($0)|\(transform)" },
                     isDot: tag.name == "circle" || tag.name == "ellipse" || (path.map(isDot) ?? false)
                         || tag.attributes["width"] == "100%",
                     isScaled: transform.contains(/matrix|scale/))
    }

    /// Whether a path is a circle or a small symbol around the origin.
    private static func isDot(_ path: Substring) -> Bool {
        if path.contains(where: { "Aa".contains($0) }), !path.contains(where: { "LlHhVvCcQqSsTt".contains($0) }) { return true }
        // The square key of a legend starts left of the origin and gives its size in one step.
        let limit = path.hasPrefix("M-") ? 16.0 : 8
        return path.matches(of: /-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?/).allSatisfy { abs(Double($0.0) ?? .infinity) <= limit }
    }

    /// The value of a CSS property in a `style` attribute.
    private static func declaration(_ property: String, in style: Substring) -> Substring? {
        for part in style.split(separator: ";") {
            guard let colon = part.firstIndex(of: ":"),
                  part[..<colon].trimmingCharacters(in: .whitespaces) == property else { continue }
            let value = part[part.index(after: colon)...].drop(while: \.isWhitespace)
            return value.isEmpty ? nil : value
        }
        return nil
    }

    /// The id in `url(#id)`.
    static func reference(_ paint: some StringProtocol) -> String? {
        String(paint).wholeMatch(of: /\s*url\(\s*(?:&quot;|["'])?#([^"')&]+)(?:&quot;|["'])?\s*\)\s*/).map { String($0.1) }
    }

    /// A color in hex, `rgb()` or `rgba()`.
    static func color(_ text: some StringProtocol) -> DiagramColor? {
        let text = text.trimmingCharacters(in: .whitespaces)
        if let color = DiagramColor(hex: text) { return color }
        guard let match = text.wholeMatch(of: /rgba?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*(?:,\s*([\d.]+)\s*)?\)/),
              let red = UInt8(match.1), let green = UInt8(match.2), let blue = UInt8(match.3) else { return nil }
        let alpha = match.4.flatMap { Double($0) } ?? 1
        return DiagramColor(red: red, green: green, blue: blue, alpha: UInt8((min(max(alpha, 0), 1) * 255).rounded()))
    }

    static func replace(_ color: DiagramColor, by other: DiagramColor, in svg: String) -> String {
        let hex = String(color.opaqueHex.dropFirst())
        var result = svg.replacing("#" + hex.lowercased(), with: other.opaqueHex).replacing("#" + hex.uppercased(), with: other.opaqueHex)
        for space in ["", " "] {
            func list(_ color: DiagramColor) -> String { "\(color.red),\(space)\(color.green),\(space)\(color.blue)" }
            for name in ["rgb(", "rgba("] {
                for end in [")", ","] { result = result.replacing(name + list(color) + end, with: name + list(other) + end) }
            }
        }
        return result
    }

    /// The place right after the opening tag of the root element.
    static func contentStart(of svg: String) -> String.Index? {
        svg.firstMatch(of: /<svg(?:\s+[\w:.-]+\s*=\s*(?:"[^"]*"|'[^']*'))*\s*>/)?.range.upperBound
    }
}
