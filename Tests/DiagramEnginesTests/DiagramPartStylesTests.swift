// SPDX-License-Identifier: Apache-2.0
import Diagrams
import Foundation
import Testing
@testable import DiagramEngines

private func color(_ hex: String) -> DiagramColor { DiagramColor(hex: hex)! }

private let general = DiagramStyle(fontFamily: "Source Serif 4", fontSize: 12, ink: color("#222222"),
    background: color("#F7F2E8"), lineColor: color("#888888"), accent: color("#0B6E75"))

private func styled(_ parts: [DiagramPart: DiagramPartStyle]) -> DiagramStyle {
    var style = general
    style.parts = parts
    return style
}

private let dark = DiagramPartStyle(ink: color("#FFFFFF"), fill: color("#0B4F55"), lineColor: color("#062E31"),
                                    lineWidth: 1.5, radius: 6)
private let group = DiagramPartStyle(fontSize: 9, ink: color("#7A5A00"), fill: color("#FFF3CC"),
                                     lineColor: color("#C99700"))

// MARK: Graphviz

@Test func graphvizPartsBecomeDefaultAttributes() throws {
    let style = styled([.node: dark, .edge: DiagramPartStyle(lineColor: color("#B5451B"), lineWidth: 0),
                        .edgeLabel: DiagramPartStyle(ink: color("#AA0000")), .group: group,
                        .title: DiagramPartStyle(fontSize: 18)])
    let text = try #require(style.graphvizInjection(for: "digraph { subgraph cluster_a { a } a -> b }")).text
    #expect(text.contains(##"node [color="#062E31", fillcolor="#0B4F55", fontcolor="#FFFFFF", "##
        + ##"fontname="Source Serif 4", fontsize=12, penwidth=1.5, style="filled,rounded"]"##))
    #expect(text.contains(##"edge [color="transparent", fontcolor="#AA0000", fontname="Source Serif 4", "##
        + "fontsize=12, penwidth=0]"))
    #expect(text.contains(##"graph [bgcolor="#F7F2E8", color="#C99700", fillcolor="#FFF3CC", fontcolor="#7A5A00", "##
        + ##"fontname="Source Serif 4", fontsize=9, style="filled"]"##))
    // Without a cluster the graph's attributes belong to its title.
    let titled = try #require(style.graphvizInjection(for: "digraph { a -> b }")).text
    #expect(titled.contains("fontsize=18]; node"))
    #expect(!titled.contains("#FFF3CC"))
}

/// DOT replaces `style` as a whole, so white text would lose the dark fill it needs.
@Test(arguments: ["a [style=dashed]", "node [shape=box style=\"rounded\"]", "a [shape=plaintext, label=<<b>x</b>>]",
                  "\"a -> b\" [style=bold]"])
func graphvizKeepsNodesTheSourceStyles(statement: String) throws {
    let text = try #require(styled([.node: dark]).graphvizInjection(for: "digraph { \(statement) }")).text
    #expect(!text.contains("fillcolor") && !text.contains("#FFFFFF") && text.contains("penwidth=1.5"))
}

@Test func dotStyleUseReadsStatements() {
    let plain = DOTStyleUse("""
        # node [style=dashed]
        digraph { // a [style=dashed]
          /* style=filled */ a -> b [style=dashed]; edge [style=bold]
          a [label="{ x; ]"]; b [label=<<i>]</i>>, style=invis]
        }
        """)
    #expect(!plain.stylesNodes && !plain.stylesClusters && !plain.hasClusters)
    let cluster = DOTStyleUse("digraph { subgraph \"cluster 0\"\n{ style=filled; color=lightgrey; a } }")
    #expect(cluster.hasClusters && cluster.stylesClusters && !cluster.stylesNodes)
    #expect(DOTStyleUse("graph { graph [style=rounded]; a }").stylesClusters)
    #expect(!DOTStyleUse("digraph { a [label=\"open").stylesNodes)
    #expect(!DOTStyleUse("digraph { a /* open").hasClusters)
}

// MARK: PlantUML

@Test func plantUMLPartsBecomeAStyleBlock() throws {
    let style = styled([.node: dark, .group: group, .note: DiagramPartStyle(bold: true, italic: true),
                        .edge: DiagramPartStyle(lineColor: color("#B5451B")), .title: DiagramPartStyle(fontSize: 18)])
    let source = "@startuml\nA -> B\n@enduml"
    let injection = try #require(style.plantUMLInjection(for: source))
    let text = injection.text
    #expect(text.hasPrefix(try #require(general.plantUMLInjection(for: source)).text + "\n<style>\n"))
    #expect(text.hasSuffix("\n</style>"))
    #expect(text.contains("document {\ntitle {\nFontSize 24\nBackGroundColor transparent\nLineColor transparent\n}\n}"))
    #expect(text.contains("element {\nFontColor #FFFFFF\nBackGroundColor #0B4F55\nLineColor #062E31\n"
        + "LineThickness 2\nRoundCorner 16\n}"))
    // Names below stick figures aren't on the fill.
    #expect(text.contains("actor, boundary, control, entity, interface, circle, label {\nFontColor #222222\n}"))
    #expect(text.contains("note {\nFontStyle bold italic\n}"))
    #expect(text.contains("arrow {\nLineColor #B5451B\n}\nlifeLine {\nLineColor #B5451B\n}"))
    #expect(!text.contains("stateDiagram"))
    let last = injection.apply(to: source).split(separator: "\n").count - 1
    #expect(injection.restore(DiagramDiagnostic(message: "x", line: last, column: 1)).line == 2)
}

/// PlantUML reads a corner of 10.67 as 1067.
@Test func plantUMLCornersAreWholeNumbers() throws {
    let text = try #require(styled([.group: DiagramPartStyle(lineWidth: 1, radius: 4)])
        .plantUMLInjection(for: "@startuml\n@enduml")).text
    #expect(text.contains("RoundCorner 11\n") && text.contains("LineThickness 1.33\n"))
}

@Test func plantUMLCompositeStatesLookLikeGroups() throws {
    let source = "@startuml\nstate S {\n[*] --> A : go\n}\n@enduml"
    #expect(try #require(styled([.node: dark, .group: group]).plantUMLInjection(for: source)).text
        .contains("stateDiagram {\nelement {\nBackGroundColor #FFF3CC\nFontColor #7A5A00\n}\n}"))
    #expect(try #require(styled([.node: dark]).plantUMLInjection(for: source)).text
        .contains("stateDiagram {\nelement {\nBackGroundColor transparent\nFontColor #222222\n}\n}"))
}

@Test func plantUMLStylesOnlyKindsThatReadStyles() throws {
    let style = styled([.node: dark])
    #expect(try #require(style.plantUMLInjection(for: "@startditaa\n+-+\n@endditaa")).text.contains("<style>") == false)
    // These draw text of tasks and rules on the canvas.
    let gantt = try #require(style.plantUMLInjection(for: "@startgantt\n[A] lasts 3 days\n@endgantt")).text
    #expect(gantt.contains("LineColor #062E31") && !gantt.contains("#FFFFFF") && !gantt.contains("#0B4F55"))
    let partsOnly = DiagramStyle(parts: [.axis: dark])
    #expect(partsOnly.plantUMLInjection(for: "@startuml\n@enduml") == nil)
}

// MARK: Mermaid

@Test func mermaidPartsBecomeThemeVariables() {
    let node = DiagramPartStyle(ink: color("#0B4F55"), fill: color("#CFE8E4"), lineColor: color("#0B6E75"),
                                lineWidth: 1.5, radius: 6)
    let variables = styled([.node: node, .group: group, .title: DiagramPartStyle(fontSize: 18),
                            .edge: DiagramPartStyle(lineColor: color("#B5451B"))]).mermaidPartVariables(for: .light)
    #expect(variables["primaryColor"] == "#CFE8E4" && variables["nodeTextColor"] == "#0B4F55")
    #expect(variables["nodeBorder"] == "#0B6E75" && variables["strokeWidth"] == "2" && variables["radius"] == "8")
    #expect(variables["clusterBkg"] == "#FFF3CC" && variables["titleColor"] == "#7A5A00")
    #expect(variables["scaleLabelColor"] == "#222222")
    #expect(variables["pieTitleTextSize"] == "24px")
    #expect(variables["lineColor"] == "#B5451B" && variables["sequenceNumberColor"] == "#FFFFFF")
    #expect(variables["secondaryColor"] == nil)
    #expect(general.mermaidPartVariables(for: .light).isEmpty)
}

/// Mermaid writes the general ink on nodes and the node's ink on the canvas.
@Test func mermaidKeepsTextReadable() throws {
    let variables = styled([.node: dark]).mermaidPartVariables(for: .light)
    let fill = try #require(variables["primaryColor"].flatMap(DiagramColor.init(hex:)))
    #expect(DiagramStyle.isReadable(color("#222222"), on: fill))
    #expect(variables["primaryTextColor"] == nil && variables["nodeTextColor"] == nil)
    #expect(DiagramStyle.isReadable(color("#767676"), on: color("#FFFFFF")))
    #expect(!DiagramStyle.isReadable(color("#777777"), on: color("#FFFFFF")))
}

/// Without parts the engines get what they got before.
@Test func emptyPartsChangeNothing() {
    let empty = styled([:])
    for source in ["digraph { a -> b }", "@startuml\nA -> B\n@enduml"] {
        #expect(empty.graphvizInjection(for: source) == general.graphvizInjection(for: source))
        #expect(empty.plantUMLInjection(for: source) == general.plantUMLInjection(for: source))
    }
    #expect(empty.plantUMLInjection(for: "@startuml\n@enduml")?.text.contains("<style>") == false)
}

#if canImport(Mermaid)
import Mermaid

@MainActor @Test func mermaidPartsWinOverGeneralValues() {
    let style = styled([.node: DiagramPartStyle(fill: color("#CFE8E4")), .edge: DiagramPartStyle(lineColor: color("#B5451B"))])
    let variables = MermaidDiagramEngine.variables(style, appearance: .light)
    #expect(variables.primaryColor == "#CFE8E4" && variables.lineColor == "#B5451B")
    #expect(variables.additional["mainBkg"] == "#CFE8E4" && variables.primaryBorderColor == "#0B6E75")
}
#endif
