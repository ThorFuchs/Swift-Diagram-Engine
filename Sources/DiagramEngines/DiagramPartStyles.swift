// SPDX-License-Identifier: Apache-2.0
import Diagrams
import Foundation

// How the adapters turn `DiagramStyle.parts` into engine options. Text on a filled part may be readable
// on that fill only, such as white on a dark accent. Where a source or a language draws the part without
// the fill, the part's ink isn't used either.
extension DiagramStyle {
    /// The part's style, or an empty one.
    func part(_ part: DiagramPart) -> DiagramPartStyle { parts[part] ?? DiagramPartStyle() }

    // MARK: Graphviz

    /// Adds the parts to the default attributes of a DOT graph.
    ///
    /// Graph, clusters and the graph's title share one set of attributes in DOT. They follow the group where
    /// the source has a cluster, and the title otherwise. DOT has no attribute for bold or italic text and
    /// can't tell notes from other nodes.
    func addGraphvizParts(graph: inout [String: String], node: inout [String: String], edge: inout [String: String],
                          source: String) {
        let own = DOTStyleUse(source)
        func color(_ color: DiagramColor) -> String { "\"\(color.hex)\"" }
        func text(_ style: DiagramPartStyle, in attributes: inout [String: String], ink: Bool = true) {
            if let family = style.fontFamily { attributes["fontname"] = "\"\(family)\"" }
            if let size = style.fontSize { attributes["fontsize"] = Self.number(size) }
            if ink, let ink = style.ink { attributes["fontcolor"] = color(ink) }
        }
        func line(_ style: DiagramPartStyle, in attributes: inout [String: String], key: String) {
            if let lineColor = style.lineColor { attributes[key] = color(lineColor) }
            if let width = style.lineWidth {
                attributes["penwidth"] = Self.number(width)
                // Some renderers draw a line of width 0 as a hairline.
                if width == 0 { attributes[key] = "\"transparent\"" }
            }
        }
        func area(_ style: DiagramPartStyle, in attributes: inout [String: String]) {
            var styles: [String] = []
            if let fill = style.fill {
                styles.append("filled")
                attributes["fillcolor"] = color(fill)
            }
            if let radius = style.radius, radius > 0 { styles.append("rounded") }
            if !styles.isEmpty { attributes["style"] = "\"\(styles.joined(separator: ","))\"" }
        }

        let nodeStyle = part(.node)
        text(nodeStyle, in: &node, ink: nodeStyle.fill == nil || !own.stylesNodes)
        line(nodeStyle, in: &node, key: "color")
        if !own.stylesNodes { area(nodeStyle, in: &node) }

        line(part(.edge), in: &edge, key: "color")
        text(part(.edgeLabel), in: &edge)

        if own.hasClusters {
            let group = part(.group)
            text(group, in: &graph, ink: group.fill == nil || !own.stylesClusters)
            if !own.stylesClusters {
                // `color` is also the fill of a cluster that is filled by the source.
                line(group, in: &graph, key: "color")
                area(group, in: &graph)
            }
        } else {
            text(part(.title), in: &graph)
        }
    }

    // MARK: PlantUML

    /// The kinds of PlantUML diagram that take a `<style>` block. In a `ditaa` block, for example, the lines
    /// would become part of the drawing.
    static let plantUMLStyledKinds: Set<String> =
        ["uml", "json", "yaml", "ebnf", "mindmap", "wbs", "gantt", "chen"]

    /// A `<style>` block with the parts, one property on each line, for the diagram that `start` (such as
    /// `@startuml`) opens in `source`. Axes have no selector. Empty when nothing applies.
    func plantUMLPartLines(start: String, source: String) -> [String] {
        let kind = start.dropFirst("@start".count).prefix { $0.isLetter }.lowercased()
        guard Self.plantUMLStyledKinds.contains(kind) else { return [] }

        func text(_ style: DiagramPartStyle) -> [String] {
            var lines: [String] = []
            if let family = style.fontFamily { lines.append("FontName \(family)") }
            // Whole pixels, as for the default size.
            if let size = style.fontSize {
                lines.append("FontSize \(Self.number(max(1, (size / Self.pointsPerCSSPixel).rounded())))")
            }
            if style.bold != nil || style.italic != nil {
                let bold = style.bold == true, italic = style.italic == true
                lines.append("FontStyle " + (bold && italic ? "bold italic" : bold ? "bold" : italic ? "italic" : "plain"))
            }
            if let ink = style.ink { lines.append("FontColor \(ink.opaqueHex)") }
            return lines
        }
        func box(_ style: DiagramPartStyle) -> [String] {
            var lines: [String] = []
            if let fill = style.fill { lines.append("BackGroundColor \(Self.plantUML(fill))") }
            if let color = style.lineColor { lines.append("LineColor \(Self.plantUML(color))") }
            if let width = style.lineWidth { lines.append("LineThickness \(Self.pixels(width))") }
            // PlantUML gives the diameter of the corner.
            // It drops the decimal separator here, so only whole numbers work.
            if let radius = style.radius {
                lines.append("RoundCorner \(Self.number((radius * 2 / Self.pointsPerCSSPixel).rounded()))")
            }
            return lines
        }
        func rule(_ selector: String, _ content: [String]) -> [String] {
            content.isEmpty ? [] : ["\(selector) {"] + content + ["}"]
        }

        var node = part(.node)
        let onFill = node.fill != nil && node.ink != nil
        if onFill, ["gantt", "ebnf"].contains(kind) {
            // These draw much of the same text on the canvas.
            node.fill = nil
            node.ink = nil
        }
        let group = part(.group), title = part(.title), legend = part(.legend)
        // Outside `document`, `title` would also match the names inside nodes.
        var titleLines = text(title) + box(title)
        if !titleLines.isEmpty {
            // Without these the title takes the area and the border of nodes.
            if title.fill == nil { titleLines.append("BackGroundColor transparent") }
            if title.lineColor == nil { titleLines.append("LineColor transparent") }
        }
        var lines = rule("document", rule("title", titleLines) + rule("legend", text(legend) + box(legend)))
        lines += rule("element", text(node) + box(node))
        if onFill, let ink {
            let plain = ["FontColor \(ink.opaqueHex)"]
            // Names of stick figures and other text that stands on the canvas.
            lines += rule("actor, boundary, control, entity, interface, circle, label", plain)
            lines += rule("sequenceDiagram", rule("database, delay", plain))
            lines += rule("mindmapDiagram, wbsDiagram", rule("boxless", plain))
            lines += rule("timingDiagram", rule("element", ["BackGroundColor transparent"] + plain
                + (accent.map { ["LineColor \($0.opaqueHex)"] } ?? [])))
            if source.contains(/(?m)^\s*state\b[^\n]*\{\s*$/) {
                // A composite state is drawn as a node, with arrows and their labels on its fill.
                lines += rule("stateDiagram", rule("element", [
                    "BackGroundColor \(group.fill.map(Self.plantUML) ?? "transparent")",
                    "FontColor \((group.fill == nil ? ink : group.ink ?? ink).opaqueHex)",
                ]))
            }
        }
        let groupText = text(group)
        lines += rule("group, package, partition, composite, frame, groupHeader",
                      groupText + box(group) + rule("title", groupText))
        lines += rule("note", text(part(.note)) + box(part(.note)))
        let edge = part(.edge)
        lines += rule("arrow", box(DiagramPartStyle(lineColor: edge.lineColor, lineWidth: edge.lineWidth))
            + text(part(.edgeLabel)))
        if let color = edge.lineColor { lines += rule("lifeLine", ["LineColor \(Self.plantUML(color))"]) }
        return lines.isEmpty ? [] : ["<style>"] + lines + ["</style>"]
    }

    /// `transparent` for a color that can't be seen, or the opaque color.
    private static func plantUML(_ color: DiagramColor) -> String {
        color.alpha == 0 ? "transparent" : color.opaqueHex
    }

    /// Points as CSS pixels with at most two decimals.
    static func pixels(_ points: Double) -> String {
        number((points / pointsPerCSSPixel * 100).rounded() / 100)
    }

    // MARK: Mermaid

    /// Theme variables of Mermaid's `base` theme that carry the parts.
    ///
    /// Mermaid has one font for the whole diagram, and one line width for nodes and edges together, which
    /// follows the node. The titles of flowcharts and sequence diagrams stay in the general ink.
    ///
    /// It also writes the general ink on nodes, as in class and entity diagrams, and the node's ink on the
    /// canvas, as on the edges of flowcharts. So a fill on which the general ink can't be read becomes a light
    /// tint, as the accent does, and the node's ink is used only where both grounds allow it.
    func mermaidPartVariables(for appearance: DiagramAppearance) -> [String: String] {
        var variables: [String: String] = [:]
        func set(_ color: DiagramColor?, _ names: String...) {
            guard let color else { return }
            for name in names { variables[name] = color.alpha == 0 ? "transparent" : color.opaqueHex }
        }
        func pixels(_ points: Double?, _ name: String, unit: String = "px") {
            if let points { variables[name] = Self.pixels(points) + unit }
        }

        let paper = paper(for: appearance)
        let general = ink ?? (appearance == .dark ? DiagramColor(red: 255, green: 255, blue: 255)
                                                  : DiagramColor(red: 0, green: 0, blue: 0))
        func ground(_ fill: DiagramColor?) -> DiagramColor? {
            fill.map { $0.alpha == 0 || Self.isReadable(general, on: $0) ? $0 : Self.mix($0, into: paper, amount: 0.14) }
        }

        let node = part(.node), nodeFill = ground(node.fill)
        set(nodeFill, "primaryColor", "mainBkg")
        if nodeFill != nil, !palette.isEmpty {
            // Mind maps, timelines and boards turn the hue of the node's fill for their sections, away from the
            // palette. They get light tints of the palette, on which the general ink is readable.
            for index in 0..<12 { set(Self.mix(palette[index % palette.count], into: paper, amount: 0.3), "cScale\(index)") }
            set(general, "scaleLabelColor")
            for index in 0..<12 { set(general, "cScaleLabel\(index)") }
        }
        if accent == nil, let fill = nodeFill, fill.alpha > 0 {
            // Mermaid would turn the hue of the fill for these.
            set(Self.mix(fill, into: paper, amount: 0.5), "secondaryColor")
            set(Self.mix(fill, into: paper, amount: 0.25), "tertiaryColor")
        }
        if let ink = node.ink, Self.isReadable(ink, on: paper),
           nodeFill.map({ $0.alpha == 0 || Self.isReadable(ink, on: $0) }) ?? true {
            set(ink, "primaryTextColor", "nodeTextColor")
        }
        set(node.lineColor, "primaryBorderColor", "nodeBorder")
        pixels(node.lineWidth ?? part(.edge).lineWidth, "strokeWidth", unit: "")
        pixels(node.radius, "radius", unit: "")

        set(part(.edge).lineColor, "lineColor", "signalColor")
        if let line = part(.edge).lineColor {
            // The numbers of messages stand on dots in the color of the line.
            let white = DiagramColor(red: 255, green: 255, blue: 255)
            set(Self.isReadable(white, on: line) ? white : DiagramColor(red: 0, green: 0, blue: 0), "sequenceNumberColor")
        }

        let label = part(.edgeLabel)
        set(label.ink, "signalTextColor", "transitionLabelColor", "relationLabelColor")
        set(label.fill, "edgeLabelBackground", "relationLabelBackground")

        let group = part(.group)
        set(ground(group.fill), "clusterBkg", "labelBoxBkgColor", "compositeBackground", "compositeTitleBackground")
        if let ink = group.ink, ground(group.fill).map({ $0.alpha == 0 || Self.isReadable(ink, on: $0) }) ?? true {
            set(ink, "titleColor", "labelTextColor", "loopTextColor")
            // Branches of a git graph and levels of a mind map have their own fills.
            set(general, "branchLabelColor", "scaleLabelColor")
        }
        set(group.lineColor, "clusterBorder", "labelBoxBorderColor", "compositeBorder")

        let note = part(.note)
        set(note.fill, "noteBkgColor")
        set(note.ink, "noteTextColor")
        set(note.lineColor, "noteBorderColor")

        set(part(.title).ink, "pieTitleTextColor", "quadrantTitleFill", "vennTitleTextColor")
        pixels(part(.title).fontSize, "pieTitleTextSize")
        set(part(.legend).ink, "pieLegendTextColor")
        pixels(part(.legend).fontSize, "pieLegendTextSize")
        set(part(.axis).ink, "quadrantXAxisTextFill", "quadrantYAxisTextFill")
        set(part(.axis).lineColor, "gridColor")
        return variables
    }

    /// Whether text in `ink` has the contrast on `ground` that WCAG 2 asks for (AA, 4.5 to 1).
    static func isReadable(_ ink: DiagramColor, on ground: DiagramColor) -> Bool {
        func luminance(_ color: DiagramColor) -> Double {
            func linear(_ channel: UInt8) -> Double {
                let value = Double(channel) / 255
                return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 * linear(color.blue)
        }
        let a = luminance(ink) + 0.05, b = luminance(ground) + 0.05
        return max(a, b) / min(a, b) >= 4.5
    }
}

/// What a DOT source says about the look of its nodes and clusters.
///
/// DOT replaces `style` as a whole: a node with `style=dashed` loses a default fill. Shapes without an outline
/// would gain an area from it. Such sources keep their own look.
struct DOTStyleUse: Equatable {
    /// Whether the source sets the style of a node or uses a shape without an outline.
    var stylesNodes = false
    /// Whether the source sets the style of a graph or a cluster.
    var stylesClusters = false
    /// Whether the source has a cluster.
    var hasClusters = false

    init(_ source: String) {
        var statement = "", attributes = ""
        var inAttributes = false
        func words(_ text: String) -> String { text.lowercased().filter { !$0.isWhitespace && $0 != "\"" } }
        func endStatement() {
            let text = words(statement)
            if text.hasPrefix("style=") { stylesClusters = true }
            if text.hasPrefix("subgraphcluster") { hasClusters = true }
            statement = ""
        }
        func endAttributes() {
            let owner = words(statement)
            for match in attributes.matches(of: /\b(style|shape)\s*=\s*"?\s*(\w+)/.ignoresCase()) {
                let isStyle = match.1.lowercased() == "style", value = match.2.lowercased()
                if owner == "graph" {
                    if isStyle { stylesClusters = true }
                } else if owner != "edge", !owner.contains("->"), !owner.contains("--") {
                    if isStyle ? value != "invis" : ["plaintext", "none", "plain"].contains(value) {
                        stylesNodes = true
                    }
                }
            }
            statement = ""
            attributes = ""
        }

        var characters = Substring(source)
        var atLineStart = true
        while let character = characters.first {
            if characters.hasPrefix("//") || (atLineStart && character == "#") {
                characters = characters.drop { !$0.isNewline }
                continue
            }
            if characters.hasPrefix("/*") {
                characters = characters.dropFirst(2).range(of: "*/").map { characters[$0.upperBound...] } ?? ""
                continue
            }
            var piece = characters.prefix(1)
            if character == "\"" {
                var escaped = false
                let end = characters.dropFirst().firstIndex { next in
                    defer { escaped = next == "\\" && !escaped }
                    return next == "\"" && !escaped
                }
                piece = characters[..<(end.map { characters.index(after: $0) } ?? characters.endIndex)]
            } else if character == "<" {
                var depth = 0
                let end = characters.firstIndex { next in
                    if next == "<" { depth += 1 } else if next == ">" { depth -= 1 }
                    return depth == 0
                }
                piece = characters[..<(end.map { characters.index(after: $0) } ?? characters.endIndex)]
            }
            characters = characters[piece.endIndex...]
            atLineStart = character.isNewline || (atLineStart && character.isWhitespace)

            switch character {
            case "[" where !inAttributes:
                inAttributes = true
            case "]" where inAttributes:
                endAttributes()
                inAttributes = false
            case _ where inAttributes:
                attributes += character == "<" ? "<>" : String(piece)
            case "{", "}", ";":
                endStatement()
            case _ where character.isNewline:
                // `style=filled` may end with its line. A subgraph's brace may follow on the next one.
                if !words(statement).hasPrefix("subgraph") { endStatement() }
            case "\"":
                // A quoted name may contain an arrow.
                statement += piece.filter { $0 != "-" }
            default:
                statement += piece
            }
        }
        endStatement()
    }
}
