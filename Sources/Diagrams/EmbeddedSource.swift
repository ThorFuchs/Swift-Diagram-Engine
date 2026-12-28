// SPDX-License-Identifier: Apache-2.0
import Foundation

/// The source of a diagram inside its finished SVG, so that every viewer shows the drawing and an editor can open it again.
///
/// The source stands in SVG's own element for such data, `metadata`, in a namespace of its own. Viewers don't draw it:
///
/// ```xml
/// <svg xmlns="http://www.w3.org/2000/svg" …>
/// <metadata><diagram:source xmlns:diagram="urn:swift-diagram-engine:source" language="diagram">{ "version": 1, … }</diagram:source></metadata>
/// ```
///
/// The source is the whole one, with every row of its data, also what the drawing doesn't show. So it is only there
/// when somebody asks for it with ``embedding(in:)``; no engine adds it by itself.
///
/// Text that comes back from ``init(svg:)`` is as trustworthy as the SVG. Draw it like any other source.
public struct EmbeddedSource: Hashable, Sendable {
    /// The XML namespace of the element.
    public static let namespace = "urn:swift-diagram-engine:source"

    public var language: DiagramLanguage
    /// The source exactly as it was drawn.
    public var source: String

    public init(language: DiagramLanguage, source: String) {
        self.language = language
        self.source = source
    }

    /// What was drawn for `request`.
    public init(_ request: DiagramRequest) {
        self.init(language: request.language, source: request.source)
    }

    /// The source in an SVG, or nil if it has none.
    public init?(svg: String) {
        guard let element = Element(in: svg), let language = element.language.flatMap(DiagramLanguage.init(id:)) else { return nil }
        self.init(language: language, source: element.text)
    }

    /// `svg` with this source. A source that it has already is replaced.
    ///
    /// - Throws: `DiagramError.invalidOptions(_:)` if the text is no SVG, or if the source has a control character that XML can't hold.
    public func embedding(in svg: String) throws(DiagramError) -> String {
        guard source.unicodeScalars.allSatisfy({ Self.isAllowed($0) }) else {
            throw .invalidOptions("the source has a control character that an SVG can't hold")
        }
        var result = svg
        if let old = Element(in: svg) { result.removeSubrange(old.range) }
        guard let root = Self.rootTag(of: result), result[root].hasSuffix("/>") == false else {
            throw .invalidOptions("the drawing is not an SVG with content")
        }
        result.insert(contentsOf: "<metadata><diagram:source xmlns:diagram=\"\(Self.namespace)\" language=\"\(language.id)\">"
            + Self.escaped(source) + "</diagram:source></metadata>", at: root.upperBound)
        return result
    }

    /// An SVG as a block of raw HTML in Markdown: without XML declaration, comments and document type before the root,
    /// with the root's tag on a line of its own and without empty lines, which would end the block.
    ///
    /// Not every Markdown program shows raw SVG. Some, such as GitHub, remove it; there the SVG has to be a file with an image link.
    public static func markdownBlock(_ svg: String) throws(DiagramError) -> String {
        guard let root = rootTag(of: svg) else { throw .invalidOptions("the drawing is not an SVG") }
        let tag = svg[root].split(whereSeparator: \.isNewline).joined(separator: " ")
        let lines = svg[root.upperBound...].split(whereSeparator: \.isNewline).filter { !$0.allSatisfy(\.isWhitespace) }
        return ([tag] + lines.map(String.init)).joined(separator: "\n")
    }

    // MARK: - XML

    /// The characters of XML 1.0.
    private static func isAllowed(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x9, 0xA, 0xD, 0x20...0xD7FF, 0xE000...0xFFFD, 0x10000...0x10FFFF: true
        default: false
        }
    }

    /// Text for an element. Line ends are written as references: XML would change `\r\n`, and an empty line would end a block in Markdown.
    private static func escaped(_ text: String) -> String {
        var result = ""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "&": result += "&amp;"
            case "<": result += "&lt;"
            case ">": result += "&gt;"
            case "\n": result += "&#10;"
            case "\r": result += "&#13;"
            default: result.unicodeScalars.append(scalar)
            }
        }
        return result
    }

    private static func unescaped(_ text: Substring) -> String {
        var result = "", rest = text
        while let start = rest.firstIndex(where: { $0 == "&" || $0 == "<" }) {
            result += rest[..<start]
            rest = rest[start...]
            if rest.hasPrefix("<![CDATA["), let end = rest.range(of: "]]>") {
                result += rest[rest.index(rest.startIndex, offsetBy: 9)..<end.lowerBound]
                rest = rest[end.upperBound...]
            } else if rest.first == "&", let end = rest.prefix(12).firstIndex(of: ";"),
                      let scalar = scalar(rest[rest.index(after: rest.startIndex)..<end]) {
                result.unicodeScalars.append(scalar)
                rest = rest[rest.index(after: end)...]
            } else {
                result.append(rest.removeFirst())
            }
        }
        return result + rest
    }

    private static func scalar(_ name: Substring) -> Unicode.Scalar? {
        switch name {
        case "amp": return "&"
        case "lt": return "<"
        case "gt": return ">"
        case "quot": return "\""
        case "apos": return "'"
        default:
            let number = name.hasPrefix("#x") ? UInt32(name.dropFirst(2), radix: 16) : name.hasPrefix("#") ? UInt32(name.dropFirst()) : nil
            return number.flatMap(Unicode.Scalar.init)
        }
    }

    /// The opening tag of the root, after what may stand before it.
    private static func rootTag(of svg: String) -> Range<String.Index>? {
        var rest = svg[...]
        while true {
            rest = rest.drop { $0.isWhitespace || $0 == "\u{FEFF}" }
            if rest.hasPrefix("<!--") {
                guard let end = rest.range(of: "-->") else { return nil }
                rest = rest[end.upperBound...]
            } else if rest.hasPrefix("<?") || rest.hasPrefix("<!") {
                guard let end = rest.firstIndex(of: ">") else { return nil }
                rest = rest[rest.index(after: end)...]
            } else {
                guard rest.hasPrefix("<svg"), let end = tagEnd(rest) else { return nil }
                return rest.startIndex..<end
            }
        }
    }

    /// The end of the tag that `text` begins with. A `>` in an attribute doesn't end it.
    private static func tagEnd(_ text: Substring) -> String.Index? {
        var quote: Character?
        for index in text.indices {
            let character = text[index]
            if let open = quote {
                if character == open { quote = nil }
            } else if character == "\"" || character == "'" {
                quote = character
            } else if character == ">" {
                return text.index(after: index)
            }
        }
        return nil
    }

    /// The element with the source. Another program may have saved the SVG since, with another prefix or the namespace at the root.
    private struct Element {
        var language: String?
        var text: String
        /// The element, with `metadata` around it if that holds nothing else.
        var range: Range<String.Index>

        init?(in svg: String) {
            guard let space = svg.range(of: EmbeddedSource.namespace) else { return nil }
            // `xmlns:diagram="` or `xmlns="`.
            let before = svg[..<space.lowerBound].dropLast()
            guard let name = before.split(whereSeparator: \.isWhitespace).last, name.hasPrefix("xmlns"), name.hasSuffix("=") else { return nil }
            let prefix = name.dropFirst(5).dropLast().drop { $0 == ":" }
            let tag = prefix.isEmpty ? "source" : "\(prefix):source"
            guard let start = Self.start(of: tag, in: svg), let open = EmbeddedSource.tagEnd(svg[start...]),
                  let close = svg.range(of: "</\(tag)", range: open..<svg.endIndex),
                  let end = svg[close.upperBound...].firstIndex(of: ">") else { return nil }
            language = Self.attribute("language", in: svg[start..<open])
            text = EmbeddedSource.unescaped(svg[open..<close.lowerBound])
            range = start..<svg.index(after: end)
            let outer = svg[..<start], after = svg[range.upperBound...]
            if outer.hasSuffix("<metadata>"), after.hasPrefix("</metadata>") {
                range = svg.index(start, offsetBy: -10)..<svg.index(range.upperBound, offsetBy: 11)
            }
        }

        private static func start(of tag: String, in svg: String) -> String.Index? {
            var from = svg.startIndex
            while let found = svg.range(of: "<" + tag, range: from..<svg.endIndex) {
                if let next = svg[found.upperBound...].first, next.isWhitespace || next == ">" { return found.lowerBound }
                from = found.upperBound
            }
            return nil
        }

        private static func attribute(_ name: String, in tag: Substring) -> String? {
            for quote in ["\"", "'"] {
                guard let start = tag.range(of: " \(name)=\(quote)") ?? tag.range(of: "\n\(name)=\(quote)"),
                      let end = tag[start.upperBound...].range(of: quote) else { continue }
                return EmbeddedSource.unescaped(tag[start.upperBound..<end.lowerBound])
            }
            return nil
        }
    }
}

extension DiagramArtwork {
    /// The SVG with the source that it was drawn from, for an editor to open again; nil if the engine makes no SVG.
    /// See ``EmbeddedSource``.
    public func svg(embedding request: DiagramRequest) throws(DiagramError) -> String? {
        guard let svg else { return nil }
        return try EmbeddedSource(request).embedding(in: svg)
    }
}
