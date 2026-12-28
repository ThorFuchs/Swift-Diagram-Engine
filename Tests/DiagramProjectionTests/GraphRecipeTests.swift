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
        projector = try Projector.bundled(profile: .v1)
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
                let standard = try await source(id, engine)
                #expect(!standard.contains { $0.contains("{{ ") || $0.contains("{%") })
                guard directed else { continue }
                let sources = [try await source(id, engine, parameters: #"{"direction": "right"}"#),
                               try await source(id, engine, parameters: #"{"direction": "down"}"#)]
                // One of the two is the default.
                #expect(sources[0] != sources[1] && sources.contains(standard), "\(id) \(engine)")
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

    /// The rows of the catalogue are the cards, tasks and steps of the package, with every field and nothing else.
    @Test(arguments: [("kanban-workflow", "kanban", "cards"), ("gantt-task-schedule", "gantt", "tasks"), ("user-journey", "journey", "steps")])
    func aBoardAPlanAndAJourneyKeepTheirRows(id: String, block: String, rows: String) async throws {
        let example = try #require(projector.catalog.specimen(id)?.example)
        let document = try JSONValue(json: try await source(id, "composition-graphics").joined(separator: "\n"))
        #expect(document[block]?[rows] == example.data)
        #expect(document[block]?["columns"] == example.context?["columns"])
        #expect(document["frame"]?["width"]?.numberValue == ["kanban": 780, "gantt": 760, "journey": 624][block])
        let quoted = #"[{"column": "a \"b\"", "card": "{{ x }} \\ é"}]"#
        if id == "kanban-workflow" {
            let board = try JSONValue(json: try await source(id, "composition-graphics", data: quoted, context: "{}").joined(separator: "\n"))[block]
            #expect(try board?[rows] == JSONValue(json: quoted) && board?["columns"] == nil)
        }
    }

    private func argument(_ id: String, data: String? = nil, context: String? = nil, parameters: String? = nil) async throws -> (JSONValue, width: Double?) {
        let text = try await source(id, "composition-graphics", data: data, context: context, parameters: parameters).joined(separator: "\n")
        let document = try JSONValue(json: text)
        return (try #require(document["argument"]), document["frame"]?["width"]?.numberValue)
    }

    @Test func aHouseStatesWhatSupportsWhat() async throws {
        let data = #"""
        [{"part": "base", "title": "Upper"}, {"part": "pillar", "title": "a \"b\"", "statement": "{{ x }} \\ é", "short": "s"},
         {"part": "goal", "title": "G"}, {"part": "base", "title": "Lower"}, {"part": "pillar", "title": "B"}]
        """#
        let (house, width) = try await argument("strategy-house", data: data, context: #"{"message": "M"}"#)
        let units = try #require(house["units"]?.arrayValue)
        #expect(units.map { $0["title"]?.stringValue } == ["G", nil, "Upper", "Lower"])
        #expect(try units[1]["items"] == JSONValue(json: #"""
        [{"id": "pillar-1", "title": "a \"b\"", "text": "{{ x }} \\ é", "short": "s"}, {"id": "pillar-2", "title": "B"}]
        """#))
        #expect(try house["relations"] == JSONValue(json: #"""
        [{"kind": "supports", "from": "pillars", "to": "goal"}, {"kind": "enables", "from": "base-1", "to": "pillars"},
         {"kind": "enables", "from": "base-2", "to": "base-1"}]
        """#))
        #expect(house["message"]?.stringValue == "M" && house["layout"]?["prefer"]?.stringValue == "house" && width == 640)
    }

    @Test func pointsHaveNoOrderAndStepsFollowTheirs() async throws {
        let (points, _) = try await argument("equal-points", data: #"[{"point": "A"}, {"point": "B"}]"#, context: "{}")
        #expect(points["units"]?.arrayValue?.map { $0["group"]?.stringValue } == ["peers"] && points["message"] == nil && points["layout"] == nil)
        let eight = "[" + (1...8).map { #"{"point": "P\#($0)"}"# }.joined(separator: ",") + "]"
        #expect(try await argument("equal-points", data: eight, context: "{}", parameters: #"{"arrangement": "columns"}"#).width == 1280)
        #expect(try await argument("equal-points", data: eight, context: "{}").width == 640)
        let (steps, _) = try await argument("argument-steps", data: #"[{"step": "A", "statement": "a"}, {"step": "B"}]"#, context: #"{"stepOrder": ["B", "A"]}"#,
                                            parameters: #"{"arrangement": "stairs"}"#)
        let items = try #require(steps["units"]?.arrayValue?.first?["items"]?.arrayValue)
        #expect(items.map { $0["title"]?.stringValue } == ["B", "A"] && items.map { $0["text"]?.stringValue } == [nil, "a"])
        #expect(steps["units"]?.arrayValue?.first?["group"]?.stringValue == "steps" && steps["layout"]?["prefer"]?.stringValue == "stairs")
    }

    private func outline(_ id: String, data: String? = nil, context: String? = nil, parameters: String? = nil) async throws -> JSONValue {
        let text = try await source(id, "composition-graphics", data: data, context: context, parameters: parameters).joined(separator: "\n")
        return try #require(try JSONValue(json: text)["outline"])
    }

    @Test func pointsInWordsKeepTheirFieldsAndOrder() async throws {
        let levels = try await outline("level-pyramid", data: #"[{"level": "a \"b\"", "text": "{{ x }} \\ é"}, {"level": "B"}]"#,
                                       context: #"{"levelOrder": ["B", "a \"b\""], "message": "M"}"#, parameters: #"{"tip": "bottom"}"#)
        #expect(try levels["items"] == JSONValue(json: #"[{"title": "B"}, {"title": "a \"b\"", "text": "{{ x }} \\ é"}]"#))
        #expect(levels["form"]?.stringValue == "pyramid" && levels["direction"]?.stringValue == "down" && levels["message"]?.stringValue == "M")

        let mixed = #"[{"side": "Con", "point": "1"}, {"side": "Pro", "point": "2"}, {"side": "Con", "point": "3"}]"#
        let sides = try await outline("pros-and-cons", data: mixed, context: #"{"sideOrder": ["Pro", "Con"]}"#, parameters: #"{"signs": "plus-minus", "headings": "bar"}"#)
        #expect(try sides["items"] == JSONValue(json: #"[{"group": "Pro", "text": "2"}, {"group": "Con", "text": "1"}, {"group": "Con", "text": "3"}]"#))
        #expect(sides["marks"]?.stringValue == "plus-minus" && sides["headings"]?.stringValue == "bar")

        let events = try await outline("described-milestones", data: #"[{"time": "May", "event": "A"}, {"time": "June", "event": "B", "text": "b"}]"#, context: "{}")
        #expect(try events["items"] == JSONValue(json: #"[{"period": "May", "title": "A"}, {"period": "June", "title": "B", "text": "b"}]"#))
        #expect(events["layout"] == nil, "The drawing chooses by the number of events")
        #expect(try await outline("described-milestones", parameters: #"{"arrangement": "alternating"}"#)["layout"]?["prefer"]?.stringValue == "alternating")

        let quotes = try await outline("quotes", data: #"[{"person": "A", "quote": "q"}, {"person": "B", "quote": "r", "role": "s", "picture": "b"}]"#,
                                       context: "{}", parameters: #"{"locale": "de"}"#)
        #expect(try quotes["items"] == JSONValue(json: #"[{"title": "A", "text": "q"}, {"title": "B", "text": "r", "role": "s", "picture": "b"}]"#))
        #expect(quotes["locale"]?.stringValue == "de")
    }

    @Test func reasoningInWordsKeepsItsFieldsAndOrder() async throws {
        let matrix = try await outline("statement-matrix", data: #"[{"aspect": "p", "thing": "a \"b\"", "statement": "{{ x }} \\ é"}, {"aspect": "q", "thing": "B", "statement": "s"}]"#,
                                       context: #"{"thingOrder": ["B", "a \"b\""], "highlight": "B"}"#)
        #expect(try matrix["columns"] == JSONValue(json: #"["B", "a \"b\""]"#) && matrix["rows"] == nil && matrix["highlight"]?.stringValue == "B")
        #expect(try matrix["items"] == JSONValue(json: #"[{"column": "a \"b\"", "row": "p", "text": "{{ x }} \\ é"}, {"column": "B", "row": "q", "text": "s"}]"#))

        let shifts = try await outline("shifts", data: #"[{"before": "a", "after": "b"}]"#, context: #"{"beforeName": "Now", "afterName": "Then"}"#)
        #expect(try shifts["columns"] == JSONValue(json: #"["Now", "Then"]"#) && shifts["items"] == JSONValue(json: #"[{"before": "a", "after": "b"}]"#))

        let plans = #"[{"lane": "A", "plan": "p", "start": "1", "end": "2"}, {"lane": "B", "plan": "q", "start": "2", "milestone": true}, {"lane": "A", "plan": "r", "start": "1", "milestone": false}]"#
        let roadmap = try await outline("lane-roadmap", data: plans, context: #"{"periodOrder": ["1", "2"], "laneOrder": ["B", "A"]}"#)
        #expect(try roadmap["items"] == JSONValue(json: #"""
        [{"group": "B", "title": "q", "start": "2", "milestone": true}, {"group": "A", "title": "p", "start": "1", "end": "2"}, {"group": "A", "title": "r", "start": "1"}]
        """#))

        // `size` is also what Liquid calls the number of members.
        let axes = #""xAxis": {"title": "X", "low": "l", "high": "h"}, "yAxis": {"title": "Y", "low": "l", "high": "h"}"#
        let bare = try await outline("portfolio-map", data: #"[{"thing": "A", "x": 0, "y": 12.5}]"#, context: "{\(axes)}")
        #expect(try bare["items"] == JSONValue(json: #"[{"title": "A", "x": 0, "y": 12.5}]"#) && bare["size"] == nil && bare["layout"] == nil)
        let sized = try await outline("portfolio-map", data: #"[{"thing": "A", "x": 0, "y": 1, "size": 7}]"#, context: #"{\#(axes), "sizeName": "Cost"}"#)
        #expect(sized["items"]?.arrayValue?.first?["size"]?.numberValue == 7 && sized["size"]?.stringValue == "Cost")

        let drivers = try await outline("driver-tree", data: #"[{"driver": "P", "value": "1", "combine": "add"}, {"driver": "S", "parent": "P"}, {"driver": "T", "parent": "P"}]"#, context: "{}")
        #expect(try drivers["items"] == JSONValue(json: #"[{"title": "P", "value": "1", "combine": "add"}, {"title": "S", "parent": "P"}, {"title": "T", "parent": "P"}]"#))
        let choices = try await outline("choice-grid", data: #"[{"question": "A", "option": "a", "chosen": false}, {"question": "A", "option": "b", "chosen": true}]"#, context: "{}")
        #expect(try choices["items"] == JSONValue(json: #"[{"row": "A", "text": "a"}, {"row": "A", "text": "b", "chosen": true}]"#))
    }

    @Test func argumentsHaveFiguresListsAndNamedSteps() async throws {
        let (points, _) = try await argument("equal-points", data: #"[{"point": "A", "figure": "3 %"}, {"point": "B"}]"#, context: #"{"ranked": true}"#)
        #expect(points["units"]?.arrayValue?.first?["group"]?.stringValue == "ranking")
        #expect(points["units"]?.arrayValue?.first?["items"]?.arrayValue?.map { $0["figure"]?.stringValue } == ["3 %", nil])
        let (steps, _) = try await argument("argument-steps", data: #"[{"step": "A"}, {"step": "B", "details": ["x", "y"]}, {"step": "C"}]"#,
                                            context: #"{"stepOrder": ["C", "B", "A"], "currentStep": "C", "targetStep": "A", "turnStep": "B"}"#, parameters: #"{"arrangement": "valley"}"#)
        let group = try #require(steps["units"]?.arrayValue?.first)
        #expect(group["current"]?.stringValue == "step-1" && group["turn"]?.stringValue == "step-2" && group["target"]?.stringValue == "step-3")
        #expect(group["items"]?.arrayValue?[1]["points"]?.arrayValue?.compactMap(\.stringValue) == ["x", "y"])
        let (house, _) = try await argument("strategy-house", data: #"[{"part": "goal", "title": "G"}, {"part": "pillar", "title": "A", "details": ["x"]}, {"part": "pillar", "title": "B"}]"#,
                                            context: "{}", parameters: #"{"arrangement": "layers"}"#)
        #expect(house["layout"]?["prefer"]?.stringValue == "layers" && house["units"]?.arrayValue?[1]["items"]?.arrayValue?[0]["points"]?.arrayValue?.count == 1)
        let groups = try await outline("grouped-points", data: #"[{"group": "A", "point": "a", "stressed": true}, {"group": "B", "point": "b", "stressed": false}]"#, context: #"{"numbered": true}"#)
        #expect(try groups["numbers"]?.boolValue == true && groups["items"] == JSONValue(json: #"[{"group": "A", "title": "a", "stressed": true}, {"group": "B", "title": "b"}]"#))
    }

    @Test func aHierarchyKeepsNodesApartFromTheirLabels() async throws {
        let data = #"""
        [{"node": "1", "label": "Lee"}, {"node": "2", "label": "Lee", "parent": "1", "role": "Law", "assistant": true},
         {"node": "3", "parent": "1", "assistant": false}]
        """#
        let chart = try await outline("organization-chart", data: data, context: #"{"levelNames": ["Head", "Teams"]}"#)
        #expect(try chart["items"] == JSONValue(json: #"""
        [{"id": "1", "title": "Lee"}, {"id": "2", "title": "Lee", "role": "Law", "parent": "1", "assistant": true}, {"id": "3", "title": "3", "parent": "1"}]
        """#))
        #expect(try chart["levels"] == JSONValue(json: #"["Head", "Teams"]"#))
        let blocks = try await outline("nested-blocks", data: #"[{"node": "a"}, {"node": "b", "parent": "a", "text": "t"}]"#, context: "{}", parameters: #"{"root": "bottom"}"#)
        #expect(blocks["direction"]?.stringValue == "up")
        #expect(try blocks["items"] == JSONValue(json: #"[{"id": "a", "title": "a"}, {"id": "b", "title": "b", "text": "t", "parent": "a"}]"#))
    }

    @Test func pointsAndStepsHaveIcons() async throws {
        let (points, _) = try await argument("equal-points", data: #"[{"point": "A", "icon": "users"}, {"point": "B"}]"#, context: "{}")
        #expect(points["units"]?.arrayValue?.first?["items"]?.arrayValue?.map { $0["icon"]?.stringValue } == ["users", nil])
        let (steps, _) = try await argument("argument-steps", data: #"[{"step": "A"}, {"step": "B", "icon": "calendar"}]"#, context: "{}")
        #expect(steps["units"]?.arrayValue?.first?["items"]?.arrayValue?.map { $0["icon"]?.stringValue } == [nil, "calendar"])
    }

    /// Without the field `first`, Liquid would write the row's first pair.
    @Test func anOpenMatchHasNoSides() async throws {
        let lines = try await source("tournament-bracket", "graphviz", data: #"[{"match": "Final"}, {"match": "Semi", "second": "B", "next": "Final"}]"#, context: "{}")
        #expect(lines.filter { $0.contains("ALIGN") } == ["…", "…", "…", "B"].map { #"<TR><TD ALIGN="LEFT">\#($0)</TD></TR>"# })
        #expect(try await source("tournament-bracket", "graphviz").contains(#"<TR><TD ALIGN="LEFT"><B>Otters</B></TD></TR>"#))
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

    @Test func partsAreDrawnInsideWhatHoldsThem() async throws {
        let rows = #"[{"node": "R"}, {"node": "A", "parent": "R"}, {"node": "a", "parent": "A"}, {"node": "b", "parent": "R"}]"#
        #expect(try await source("packed-containment", "graphviz", data: rows) == [
            "graph {", "layout=osage", "pack=12", "node [shape=box, style=rounded]", "subgraph cluster_0 {", #"label="R""#,
            "subgraph cluster_1 {", #"label="A""#, #""a" [label="a"]"#, "}", #""b" [label="b"]"#, "}", "}",
        ])
        let nodes = #"[{"node": "A", "kind": "node"}, {"node": "B", "parent": "A", "kind": "node"}, {"node": "b", "parent": "B", "kind": "artifact"}, {"node": "C", "kind": "cloud"}]"#
        #expect(try await source("deployment-topology", "plantuml", data: nodes, context: "{}") == [
            "@startuml", #"node "A" as n0 {"#, #"node "B" as n1 {"#, #"artifact "b" as n2"#, "}", "}", #"cloud "C" as n3"#, "@enduml",
        ])
    }

    @Test func fieldsFollowOneAnother() async throws {
        let rows = #"[{"field": "a", "bits": 4}, {"field": "b", "bits": 1}, {"field": "c", "bits": 11}]"#
        #expect(try await source("packet-layout", "mermaid", data: rows, parameters: #"{"bitsPerRow": 16}"#) == [
            #"%%{init: {"packet": {"bitsPerRow": 16}}}%%"#, "packet-beta", #"0-3: "a""#, #"4-4: "b""#, #"5-15: "c""#,
        ])
        #expect(try await source("packet-layout", "plantuml", data: rows).suffix(5) == ["0-3: a", "4-4: b", "5-15: c", "}", "@endpacketdiag"])
    }

    @Test func aNetworkHasADirectionOnlyIfDeclared() async throws {
        let link = #"[{"source": "A", "target": "B", "label": "x"}]"#
        for id in ["force-network", "circular-network"] {
            let plain = try await source(id, "graphviz", data: link, context: "{}")
            #expect(plain.first == "graph {" && plain.contains(#""A" -- "B" [label="x"]"#))
            let directed = try await source(id, "graphviz", data: link, context: #"{"directed": true}"#)
            #expect(directed.first == "digraph {" && directed.contains(#""A" -> "B" [label="x"]"#))
        }
        let nodes = #""nodes": [{"node": "A", "group": "G"}, {"node": "B"}]"#
        #expect(try await source("clustered-network", "mermaid", data: link, context: "{\(nodes)}").last == #"n0 ---|"x"| n1"#)
        #expect(try await source("clustered-network", "mermaid", data: link, context: "{\(nodes), \"directed\": true}").last == #"n0 -->|"x"| n1"#)
    }

    @Test func levelsKeepTheirOrder() async throws {
        let context = #"{"levels": ["top", "low"], "nodes": [{"node": "A", "level": "low"}, {"node": "B", "level": "top"}]}"#
        let lines = try await source("rank-constrained-network", "graphviz", data: #"[{"source": "A", "target": "B"}]"#, context: context)
        #expect(lines.contains("level0 -> level1") && lines.contains(#"level0 [label="top"]"#))
        let hidden = try await source("rank-constrained-network", "graphviz", parameters: #"{"showLevels": false}"#)
        #expect(!hidden.contains { $0.contains("Grandparents") })
    }

    @Test func columnsWithoutCardsStay() async throws {
        let lines = try await source("kanban-workflow", "mermaid")
        #expect(lines.contains(#"c1["Research"]"#))
        #expect(lines.contains(#"k2["Ferry captains"]@{ assigned: "Mia", ticket: "POD-6", priority: "High" }"#))
    }

    @Test func aTaskWithoutAnEndIsAMilestone() async throws {
        let rows = #"[{"task": "Build [1]", "start": "2027-03-02", "end": "2027-03-04", "state": "done", "critical": true}, {"task": "Open", "start": "2027-03-01"}]"#
        #expect(try await source("gantt-task-schedule", "mermaid", data: rows).suffix(2).map { String($0.split(separator: ":").last!) }
            == ["crit, done, t0, 2027-03-02, 2027-03-04", "milestone, t1, 2027-03-01, 0d"])
        #expect(try await source("gantt-task-schedule", "plantuml", data: rows) == [
            "@startgantt", "Project starts 2027-03-01", "[Build <U+005B>1<U+005D>] as [t0] starts 2027-03-02 and ends 2027-03-04", "[t0] is 100% completed",
            "[t0] is colored in #F4B6B6/#C62828", "[Open] as [t1] happens 2027-03-01", "@endgantt",
        ])
    }

    @Test func aBranchBeginsBeforeItsFirstCommit() async throws {
        let rows = #"[{"commit": "1", "branch": "trunk"}, {"commit": "2", "branch": "a"}, {"commit": "3", "branch": "b"}, {"commit": "4", "branch": "trunk", "merges": "a", "tag": "v1"}]"#
        let context = #"{"branches": [{"branch": "a", "from": "trunk"}, {"branch": "b", "from": "trunk"}]}"#
        #expect(try await source("commit-history", "mermaid", data: rows, context: context).dropFirst() == [
            "gitGraph", #"commit id: "1""#, #"branch "a""#, #"commit id: "2""#, #"checkout "trunk""#, #"branch "b""#, #"commit id: "3""#,
            #"checkout "trunk""#, #"merge "a" id: "4" tag: "v1""#,
        ])
    }

    @Test func changesAreDrawnInOrderOfTime() async throws {
        let rows = #"[{"signal": "A", "time": 0, "state": "x"}, {"signal": "A", "time": 5, "state": "y"}, {"signal": "B", "time": 0, "state": "x"}, {"signal": "B", "time": 3, "state": "z"}]"#
        #expect(try await source("state-timing-traces", "plantuml", data: rows, context: #"{"unit": "s", "end": 8}"#) == [
            "@startuml", "caption s", #"robust "A" as s0"#, #"robust "B" as s1"#, "@0", #"s0 is "x""#, "@0", #"s1 is "x""#, "@3", #"s1 is "z""#,
            "@5", #"s0 is "y""#, "@8", "@enduml",
        ])
    }

    @Test func anOverlapNamesTheRowsOfItsSets() async throws {
        let rows = #"[{"sets": ["A", "B"], "size": 1, "label": "both"}, {"sets": ["B"], "size": 3}, {"sets": ["A"], "size": 2}]"#
        #expect(try await source("venn-membership-regions", "mermaid", data: rows) == ["venn-beta", #"set s1["B"]:3"#, #"set s2["A"]:2"#, #"union s2,s1["both"]:1"#])
    }

    // MARK: Text

    @Test func namesAreNeverSyntax() {
        #expect(GraphFilters.mermaid(##"a "b" #1; <i>"##) == "a #34;b#34; #35;1#59; #60;i#62;")
        #expect(GraphFilters.mermaid("1. one\n- two") == "1#46; one<br/>#45; two")
        #expect(GraphFilters.mermaid("A & B, 1.5 %") == "A & B, 1.5 #37;")
        #expect(GraphFilters.plantUML(#"a "b" \n **c**"#) == "a <U+0022>b<U+0022> <U+005C>n <U+002A><U+002A>c<U+002A><U+002A> ")
        #expect(GraphFilters.plantUML("snake_case, well-known: 1/2 [x]") == "snake_case, well-known: 1/2 [x]")
        #expect(GraphFilters.plantUML("__a__ /' b\r\n@enduml") == "<U+005F><U+005F>a<U+005F><U+005F> <U+002F>' b\\n<U+0040>enduml")
        #expect(GraphFilters.plantUML("100 %, $5, %n and $x") == "100 %, $5, <U+0025>n and <U+0024>x")
        #expect(GraphFilters.c4("a \"b\" & c") == "a \u{201D}b\u{201D} & c")
        #expect(GraphFilters.c4("#1; &amp;\n<b>") == "#\u{200B}1; &\u{200B}amp;<br/><\u{200B}b>")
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
