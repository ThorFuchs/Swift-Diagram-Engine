// SPDX-License-Identifier: Apache-2.0
import Testing
import Foundation
import Diagrams
@testable import DiagramEngines

private let style = DiagramStyle(fontFamily: "Source Serif 4", fontSize: 12, ink: DiagramColor(hex: "#222222"),
    lineColor: DiagramColor(hex: "#888888"), accent: DiagramColor(hex: "#0B6E75"),
    palette: [DiagramColor(hex: "#0B6E75")!, DiagramColor(hex: "#D55E00")!])

@Test func styleGraphvizDefaultsFollowTheOpeningBrace() throws {
    let src = "// c {\ndigraph \"a{b\" { a -> b\n x [label=<<b>{</b>>] }"
    let inj = try #require(style.graphvizInjection(for: src))
    let out = inj.apply(to: src)
    #expect(out.hasPrefix("// c {\ndigraph \"a{b\" { graph ["))
    #expect(out.contains("node [color=\"#0B6E75\", fontcolor=\"#222222\", fontname=\"Source Serif 4\", fontsize=12]"))
    let len = inj.text.utf16.count
    let d = DiagramDiagnostic(message: "x", line: 2, column: 18 + len, utf16Offset: 30 + len)
    let r = inj.restore(d)
    #expect(r.line == 2 && r.column == 18 && r.utf16Offset == 30)
    #expect(inj.restore(DiagramDiagnostic(message: "x", line: 3, column: 2)).column == 2)
    #expect(DiagramStyle.graphBodyStart(in: "/* { */ graph { }") == 15)
    #expect(DiagramStyle.graphBodyStart(in: "# x {\ngraph {}") == 13)
}

@Test func stylePlantUMLSkinparamsFollowTheStartLine() throws {
    let src = "@startuml\nA -> B\nfoo bar\n@enduml"
    let inj = try #require(style.plantUMLInjection(for: src))
    let out = inj.apply(to: src)
    let lines = out.split(separator: "\n", omittingEmptySubsequences: false)
    #expect(lines[0] == "@startuml")
    #expect(lines[1] == "skinparam defaultFontName Source Serif 4")
    #expect(lines[2] == "skinparam defaultFontSize 16")
    let n = inj.text.filter { $0 == "\n" }.count
    #expect(lines[1 + n] == "A -> B")
    let r = inj.restore(DiagramDiagnostic(message: "x", line: 3 + n, column: 1))
    #expect(r.line == 3 && r.column == 1)
    #expect(style.plantUMLInjection(for: "A -> B") == nil)
}

@Test func adaptersUseTheirOwnFontUnits() throws {
    #expect(DiagramStyle().cssFontSize == nil)
    #expect(DiagramStyle(fontSize: 150).cssFontSize == 200)
    let fractional = DiagramStyle(fontSize: 7.875)
    #expect(fractional.cssFontSize == 10.5)
    let dot = try #require(fractional.graphvizInjection(for: "digraph { a -> b }"))
    #expect(dot.text.contains("fontsize=7.875"))
    let source = "@startuml\nA -> B\n@enduml"
    let uml = try #require(fractional.plantUMLInjection(for: source))
    #expect(uml.text == "\nskinparam defaultFontSize 11")
    #expect(DiagramStyle(fontSize: 0.1).plantUMLInjection(for: source)?.text == "\nskinparam defaultFontSize 1")
}

#if canImport(Mermaid)
import Mermaid

@MainActor @Test func mermaidReceivesCSSPixels() {
    #expect(MermaidDiagramEngine.variables(style, appearance: .light).fontSize == 16)
}

/// Edge labels sit on the document's background, or on the paper the appearance stands for (#27).
@MainActor @Test func mermaidEdgeLabelsSitOnThePaper() {
    func box(_ background: String?, _ appearance: DiagramAppearance) -> String? {
        var style = style
        style.background = background.flatMap(DiagramColor.init(hex:))
        return MermaidDiagramEngine.variables(style, appearance: appearance).additional["edgeLabelBackground"]
    }
    #expect(box("#222D36", .dark) == "#222D36")
    #expect(box("#F7F2E8", .light) == "#F7F2E8")
    #expect(box(nil, .light) == "#FFFFFF")
    #expect(box(nil, .dark) == "#000000")
}
#endif

@Test func styleG2ThemeDefaultsYieldToTheSpecification() throws {
    let src = #"{"type":"interval","theme":{"axis":{"labelFill":"red"}},"data":[1]}"#
    let out = try #require(style.g2Source(for: src))
    let obj = try JSONSerialization.jsonObject(with: Data(out.utf8)) as! [String: Any]
    let theme = obj["theme"] as! [String: Any]
    let axis = theme["axis"] as! [String: Any]
    #expect(axis["labelFill"] as? String == "red")
    #expect(axis["gridStroke"] as? String == "#888888")
    #expect((theme["category10"] as? [String])?.count == 2)
    #expect(style.g2Source(for: "not json") == nil)
}

@Test func styleColorsMixAndFontsFallBack() {
    let m = DiagramStyle.mix(DiagramColor(hex: "#000000")!, into: DiagramColor(hex: "#FFFFFF")!, amount: 0.5)
    #expect(m.hex == "#808080")
    #expect(style.cssFontFamily == "\"Source Serif 4\", system-ui, sans-serif")
}
