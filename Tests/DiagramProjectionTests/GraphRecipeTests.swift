// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Foundation
import Liquid
import Testing
@testable import DiagramProjection

/// Sources in Mermaid, PlantUML and Graphviz, written from rows.
@Suite struct GraphRecipeTests {
    let projector: Projector

    init() throws {
        projector = try Projector.bundled()
    }

    private func source(_ id: String, _ engine: String, data: String? = nil, context: String? = nil, parameters: String? = nil) async throws -> [String] {
        let specimen = try #require(projector.catalog.specimen(id))
        let input = ProjectionInput(selector: specimen.selector, data: try data.map { try JSONValue(json: $0) } ?? specimen.example.data,
                                    context: try context.map { try JSONValue(json: $0) } ?? specimen.example.context,
                                    parameters: try parameters.map { try JSONValue(json: $0) }, theme: ["theme": "editorial"])
        let projection = try await projector.project(input, engine: engine)
        #expect(projection.coverage == .checked && projection.request.chartSize == nil && projection.request.style != nil)
        return projection.request.source.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    @Test func everyRecipeProjectsItsExampleInBothDirections() async throws {
        for (id, engines) in RecipeBookTests.graphRecipes {
            let directed = projector.catalog.specimen(id)?.parameters.schema["properties"]?["direction"] != nil
            for engine in engines {
                let down = try await source(id, engine)
                #expect(!down.contains { $0.contains("{{") || $0.contains("{%") })
                if directed { #expect(try await source(id, engine, parameters: #"{"direction": "right"}"#) != down, "\(id) \(engine)") }
            }
        }
    }

    @Test func aFlowNamesItsStepsAndWays() async throws {
        #expect(try await source("control-flow", "mermaid") == [
            "flowchart TD", #"n0(["Order arrives"])"#, #"n1{"In stock?"}"#, #"n2["Pack"]"#, #"n3["Reorder"]"#, #"n4(["Ship"])"#,
            "n0 --> n1", #"n1 -->|"yes"| n2"#, #"n1 -->|"no"| n3"#, "n3 --> n2", "n2 --> n4",
        ])
        // Without declared steps, they are plain and in order of appearance.
        #expect(try await source("control-flow", "graphviz", data: #"[{"source": "B", "target": "A"}]"#, context: "{}") == [
            "digraph {", "rankdir=TB", "node [shape=box, style=rounded]", #""B" [label="B"]"#, #""A" [label="A"]"#, #""B" -> "A""#, "}",
        ])
    }

    @Test func aTransitionShowsTriggerConditionAndEffect() async throws {
        let lines = try await source("state-transition", "plantuml")
        #expect(lines.contains("s1 --> s2 : approve [two reviewers] / notify authors"))
        #expect(lines.contains("[*] --> s0") && lines.contains("s3 --> [*]"))
        #expect(try await source("state-transition", "mermaid", data: #"[{"source": "A", "target": "B"}]"#, context: #"{"initial": "A"}"#).last == "s0 --> s1")
    }

    @Test func parentsAreAboveInAClassDiagram() async throws {
        for engine in ["mermaid", "plantuml"] {
            let lines = try await source("uml-class", engine)
            #expect(lines.contains("c0 <|.. c1"), "\(engine)")
        }
    }

    @Test func rowsOfATreeCanComeInAnyOrder() async throws {
        let shuffled = #"[{"node": "b", "parent": "B"}, {"node": "A", "parent": "R", "label": "First"}, {"node": "B", "parent": "R"}, {"node": "R"}, {"node": "a", "parent": "A"}]"#
        #expect(try await source("work-breakdown", "plantuml", data: shuffled) == ["@startwbs", "* R", "** First", "*** a", "** B", "*** b", "@endwbs"])
    }

    // MARK: Text

    @Test func namesAreNeverSyntax() {
        #expect(GraphFilters.mermaid(##"a "b" #1; <i>"##) == "a #34;b#34; #35;1#59; #60;i#62;")
        #expect(GraphFilters.mermaid("1. one\n- two") == "1#46; one<br/>#45; two")
        #expect(GraphFilters.mermaid("A & B, 1.5 %") == "A & B, 1.5 #37;")
        #expect(GraphFilters.plantUML(#"a "b" \n **c**"#) == "a <U+0022>b<U+0022> <U+005C>n <U+002A><U+002A>c<U+002A><U+002A> ")
        #expect(GraphFilters.plantUML("snake_case, well-known: 1/2 [x]") == "snake_case, well-known: 1/2 [x]")
        #expect(GraphFilters.plantUML("__a__ /' b\r\n@enduml") == "<U+005F><U+005F>a<U+005F><U+005F> <U+002F>' b\\n<U+0040>enduml")
        #expect(GraphFilters.dot("a \"b\" \\n &amp;\nc") == #""a \"b\" \\n &amp;amp;\nc""#)
    }

    @Test func hostileNamesStayLabels() async throws {
        let data = ##"[{"source": "A\"]; end", "target": "%%{init}%% #35;"}]"##
        #expect(try await source("control-flow", "mermaid", data: data, context: "{}") == [
            "flowchart TD", ##"n0["A#34;]#59; end"]"##, ##"n1["#37;#37;#123;init#125;#37;#37; #35;35#59;"]"##, "n0 --> n1",
        ])
        #expect(try await source("control-flow", "graphviz", data: data, context: "{}").contains(#""A\"]; end" [label="A\"]; end"]"#))
    }
}
