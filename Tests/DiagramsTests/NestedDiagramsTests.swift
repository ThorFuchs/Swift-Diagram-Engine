// SPDX-License-Identifier: Apache-2.0
import Foundation
import Diagrams
import Testing

@Suite struct NestedDiagramsTests {
    static let request = #"{"language": "mermaid", "source": "graph TD", "appearance": "dark"}"#

    @Test(arguments: [#"{"a": 1.50, "diagrams": {"x": R}}"#, #"{"diagrams": {"x": R}, "a": 1.50}"#, #"{"diagrams" : {"x": R}}"#])
    func theDocumentKeepsEveryOtherCharacter(source: String) throws {
        let parts = try #require(try NestedDiagrams.parts(of: source.replacingOccurrences(of: "R", with: Self.request)))
        #expect(parts.document == (source.contains("1.50") ? #"{"a": 1.50}"# : "{}"))
        #expect(parts.diagrams.map(\.id) == ["x"] && parts.diagrams[0].request.appearance == .dark && parts.diagrams[0].request.source == "graph TD")
    }

    @Test func otherSourcesBringNone() throws {
        #expect(try NestedDiagrams.parts(of: "{}") == nil && NestedDiagrams.parts(of: #"graph TD; A["diagrams"]"#) == nil)
        #expect(try NestedDiagrams.parts(of: #"{"a": {"diagrams": 1}}"#) == nil)
    }

    @Test func wrongDiagramsAreRefused() {
        let inner = #"{\"diagrams\": {}}"#
        for source in [#"{"diagrams": 1}"#, #"{"diagrams": {"x": {"language": "mermaid"}}}"#, #"{"diagrams": {"x": {"language": "composition", "source": "\#(inner)", "appearance": "light"}}}"#,
                       "{\"diagrams\": {" + (1...5).map { #""x\#($0)": \#(Self.request)"# }.joined(separator: ", ") + "}}"] {
            #expect(throws: DiagramError.self) { try NestedDiagrams.parts(of: source) }
        }
    }
}
