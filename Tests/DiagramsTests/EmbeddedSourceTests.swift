// SPDX-License-Identifier: Apache-2.0
import Diagrams
import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif
import Testing

struct EmbeddedSourceTests {
    static let svg = "<?xml version=\"1.0\"?>\n<!-- a > b --><svg xmlns=\"http://www.w3.org/2000/svg\"\n  viewBox=\"0 0 10 10\" aria-label=\"1 > 0\">\n\n<rect width=\"4\" height=\"4\"/>\n  \n</svg>\n"

    @Test(arguments: [
        "{ \"version\": 1,\n\n  \"name\": \"Süd & <Nord> ]]> 🙂\" }\n", "a\r\nb\rc", "<diagram:source xmlns:diagram=\"urn:swift-diagram-engine:source\">", "&amp; &#10; \"'", "",
    ])
    func theSourceComesBackExactly(source: String) throws {
        let own = EmbeddedSource(language: DiagramLanguage(id: "diagram")!, source: source)
        let svg = try own.embedding(in: Self.svg)
        #expect(EmbeddedSource(svg: svg) == own)
        // Whole text for text, as an XML parser reads it too.
        let reader = Reader()
        let parser = XMLParser(data: Data(svg.utf8))
        parser.delegate = reader
        #expect(parser.parse(), "\(String(describing: parser.parserError))")
        #expect(reader.source == source)
        let block = try EmbeddedSource.markdownBlock(svg)
        #expect(EmbeddedSource(svg: block) == own)
        let lines = block.split(separator: "\n", omittingEmptySubsequences: false)
        #expect(lines[0].hasPrefix("<svg ") && lines[0].hasSuffix("aria-label=\"1 > 0\">"))
        #expect(lines.allSatisfy { !$0.allSatisfy(\.isWhitespace) })
    }

    @Test func aSecondSourceReplacesTheFirst() throws {
        let first = try EmbeddedSource(language: .mermaid, source: "one").embedding(in: Self.svg)
        let second = EmbeddedSource(language: .graphviz, source: "two")
        #expect(try second.embedding(in: first) == second.embedding(in: Self.svg))
    }

    /// Editors move namespaces to the root, choose other prefixes and write CDATA.
    @Test(arguments: [
        "<svg xmlns:d='urn:swift-diagram-engine:source'><metadata>\n<d:source language='mermaid'><![CDATA[A --> B]]></d:source></metadata></svg>",
        "<svg><metadata><source xmlns=\"urn:swift-diagram-engine:source\" language=\"mermaid\">A --&#x3E; B</source></metadata></svg>",
    ])
    func otherSpellingsAreRead(svg: String) {
        #expect(EmbeddedSource(svg: svg) == EmbeddedSource(language: .mermaid, source: "A --> B"))
    }

    @Test func whatIsNoSVGOrHasNoSource() {
        #expect(EmbeddedSource(svg: Self.svg) == nil)
        let own = EmbeddedSource(language: .mermaid, source: "A")
        for text in ["", "<html></html>", "<svg/>", "<svg"] { #expect(throws: DiagramError.self) { try own.embedding(in: text) } }
        #expect(throws: DiagramError.self) { try EmbeddedSource(language: .mermaid, source: "\u{1}").embedding(in: Self.svg) }
    }

    private final class Reader: NSObject, XMLParserDelegate {
        var source = ""
        private var isInside = false

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String]) {
            isInside = name == "diagram:source"
        }
        func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) { isInside = false }
        func parser(_ parser: XMLParser, foundCharacters string: String) { if isInside { source += string } }
    }
}
