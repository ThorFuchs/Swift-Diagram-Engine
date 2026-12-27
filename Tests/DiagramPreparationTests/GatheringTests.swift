// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramEngines
import DiagramPreparation
@testable import DiagramProjection
import DiagramRuntime
import Diagrams
import JSON
import Testing
#if canImport(ChartGraphicsCore)
import ChartGraphicsCore
#endif

private let shared = Result { try Projector.bundled() }

/// The smallest members of a role as one.
struct GatheringTests {
    let projector: Projector

    init() throws { projector = try shared.get() }

    /// Eight regions; the sums of the four smallest are worked out by hand: 5 + 4.2 + 3.1 + 1.9 = 14.2.
    static let regions = """
        [{"region": "Ulm", "sales": 3.1}, {"region": "Köln", "sales": 40}, {"region": "Bonn", "sales": 12}, {"region": "Trier", "sales": 1.9},
         {"region": "Mainz", "sales": 30}, {"region": "Essen", "sales": 5}, {"region": "Kiel", "sales": 22.5}, {"region": "Jena", "sales": 4.2}]
        """

    func pie(_ others: String = #"{"max": 5}"#, rows: String = regions, type: String = "keyed-measures/composition/radial-part-to-whole", additive: String = #""additive": true, "#,
             presentation: String = "{}", columns: String = #"{"sales": {"unit": "EUR"}}"#, context: String = "{}", prepare: String = "") throws -> DiagramDocument {
        try DiagramDocument(parsing: """
            {"version": 1, "source": {"columns": \(columns), "rows": \(rows), "context": \(context)}, \(prepare)
             "projection": {"type": "\(type)", "roles": {"category": "region", "value": "sales"}, \(additive)"others": \(others)},
             "presentation": \(presentation), "style": {"theme": "editorial"}}
            """)
    }

    func rows(_ document: DiagramDocument) -> [JSON] {
        if case .rows(let rows) = document.source.content { rows } else { [] }
    }

    func finding(_ body: () throws -> Void) throws -> SelectionFinding {
        try #require(try #require(throws: DiagramDocumentError.self, performing: body).findings.first)
    }

    @Test func theLargestStayInTheirOrderAndTheRestComesLast() throws {
        let document = try projector.prepare(pie()).document
        #expect(try rows(document) == JSON.parse("""
            [{"region": "Köln", "sales": 40}, {"region": "Bonn", "sales": 12}, {"region": "Mainz", "sales": 30}, {"region": "Kiel", "sales": 22.5}, {"region": "Other", "sales": 14.2}]
            """).arrayValue.map(Array.init))
        let others = try #require(document.projection.others)
        #expect(others.role == "category" && others.label == "Other" && others.max == 5)
        #expect(others.entries?.map(\.name) == ["Essen", "Jena", "Ulm", "Trier"])
        #expect(others.entries?.map(\.value) == (try ["5", "4.2", "3.1", "1.9"].map { try JSON.parse($0) }))
        #expect(try DiagramDocument(parsing: document.text()) == document)
        #expect(try projector.prepare(document).document == document)
    }

    @Test func withNoMoreThanTheLimitNothingChanges() throws {
        var plain = try pie(#"{"max": 8}"#)
        let prepared = try projector.prepare(plain).document
        plain.projection.others = nil
        #expect(prepared == plain)
        // Eight are too many for the recommended six.
        #expect(try projector.prepare(pie(#""auto""#)).document.projection.others?.entries?.count == 3)
    }

    @Test func anExistingMemberOfThatNameIsPartOfTheRest() throws {
        let rows = #"[{"region": "Sonstige", "sales": 50}, {"region": "Köln", "sales": 40}, {"region": "Bonn", "sales": 12}, {"region": "Ulm", "sales": 3}]"#
        let gathered = try projector.prepare(pie(#"{"max": 3, "label": "Sonstige"}"#, rows: rows)).document
        #expect(gathered.projection.others?.entries?.map(\.name) == ["Sonstige", "Ulm"])
        #expect(self.rows(gathered).last == (try JSON.parse(#"{"region": "Sonstige", "sales": 53}"#)))
        // With room for all it is still the rest, so it goes last.
        let shown = try projector.prepare(pie(#"{"max": 4, "label": "Sonstige"}"#, rows: rows)).document
        #expect(shown.projection.others?.entries == [])
        #expect(self.rows(shown).map { $0.objectValue?["region"]?.stringValue } == ["Köln", "Bonn", "Ulm", "Sonstige"])
        #expect(self.rows(shown).last == (try JSON.parse(#"{"region": "Sonstige", "sales": 50}"#)))
    }

    static let stack = """
        [{"region": "Nord", "channel": "A", "sales": 1}, {"region": "Nord", "channel": "B", "sales": 9}, {"region": "Nord", "channel": "C", "sales": 4}, {"region": "Nord", "channel": "D", "sales": 2},
         {"region": "Süd", "channel": "A", "sales": 20}, {"region": "Süd", "channel": "B", "sales": 2}, {"region": "Süd", "channel": "C", "sales": 3}]
        """

    func columns(_ others: String) throws -> DiagramDocument {
        try DiagramDocument(parsing: """
            {"version": 1, "source": {"columns": {"sales": {"unit": "EUR"}, "region": {"order": ["Süd", "Nord"]}, "channel": {"order": ["D", "C", "B", "A"]}}, "rows": \(Self.stack)},
             "projection": {"type": "keyed-measures/bar/stacked-absolute-column", "roles": {"category": "region", "segment": "channel", "value": "sales"}, "additive": true, "others": \(others)},
             "style": {"theme": "editorial"}}
            """)
    }

    /// A is the smallest segment in the north and the largest of all, so it stays in both.
    @Test func theSumOverAllColumnsDecides() throws {
        let document = try projector.prepare(columns(#"{"max": 3}"#)).document
        #expect(document.projection.others?.entries?.map(\.name) == ["C", "D"])
        #expect(document.source.columns["channel"]?.order == ["B", "A", "Other"].map(JSON.string))
        #expect(document.source.columns["region"]?.order == ["Süd", "Nord"].map(JSON.string))
        #expect(try rows(document).suffix(2) == [#"{"region": "Nord", "channel": "Other", "sales": 6}"#, #"{"region": "Süd", "channel": "Other", "sales": 3}"#].map { try JSON.parse($0) })
    }

    @Test func theOtherRoleCanBeGathered() throws {
        let document = try projector.prepare(pie(#"{"max": 5, "role": "category"}"#, type: "keyed-measures/bar/horizontal-ranked-bar")).document
        #expect(rows(document).count == 5)
        #expect(try finding { _ = try projector.prepare(columns(#"{"max": 3, "role": "value"}"#)) }.path == "projection.others.role")
        #expect(try projector.prepare(columns(#"{"max": 2, "role": "category"}"#)).document.projection.others == nil)
    }

    @Test func itFollowsThePreparation() throws {
        let twice = #"[{"region": "Köln", "sales": 4}, {"region": "Köln", "sales": 5}, {"region": "Bonn", "sales": 6}, {"region": "Ulm", "sales": 1}]"#
        let steps = #""prepare": {"version": 1, "steps": [{"pivot": {"groupBy": ["region"], "measures": [{"as": "sales", "op": "sum", "column": "sales"}]}}]},"#
        let prepared = try projector.prepare(pie(#"{"max": 2}"#, rows: twice, prepare: steps))
        #expect(prepared.computation != nil && prepared.document.prepare == nil)
        #expect(rows(prepared.document) == (try [#"{"region": "Köln", "sales": 9}"#, #"{"region": "Other", "sales": 7}"#].map { try JSON.parse($0) }))
        // Without the sum, two rows of one member are a mistake that gathering must not hide.
        #expect(try finding { _ = try projector.prepare(pie(#"{"max": 2}"#, rows: twice)) }.path == "source.rows[1]")
    }

    @Test func onlyAmountsAreGathered() throws {
        #expect(try finding { _ = try projector.prepare(pie(additive: "")) }.related == ["projection.additive"])
        #expect(try finding { _ = try projector.prepare(pie(additive: #""additive": false, "#)) }.related == ["projection.additive"])
        let below = #"[{"region": "Köln", "sales": 4}, {"region": "Bonn", "sales": -1}, {"region": "Ulm", "sales": 1}]"#
        #expect(try finding { _ = try projector.prepare(pie(#"{"max": 2}"#, rows: below)) }.path == "source.rows[1].sales")
        let missing = #"[{"region": "Köln", "sales": 4}, {"region": "Bonn", "sales": null}, {"region": "Ulm", "sales": 1}]"#
        #expect(try finding { _ = try projector.prepare(pie(#"{"max": 2}"#, rows: missing)) }.path == "source.rows[1].sales")
    }

    @Test func aDocumentThatStillHasToBeGatheredIsNotDrawn() throws {
        #expect(try finding { _ = try projector.resolve(pie()) }.path == "projection.others")
    }

    @Test(arguments: [
        ("3", "projection.others"), (#""always""#, "projection.others"), (#"{"max": 1}"#, "projection.others.max"), (#"{"max": 2.5}"#, "projection.others.max"),
        (#"{"limit": 3}"#, "projection.others.limit"), (#"{"max": 3, "entries": []}"#, "projection.others.entries"),
    ])
    func theReaderNamesWhatIsWrong(others: String, path: String) throws {
        #expect(try finding { _ = try pie(others) }.path == path)
    }

    // MARK: - Drawing

    @Test func ourRendererDrawsTheNoteAndOthersGetItsText() async throws {
        let document = try projector.prepare(pie(presentation: #"{"othersNote": {"more": "und {count} weitere"}}"#)).document
        let own = try await projector.project(document, engine: "chart-graphics")
        let source = try JSONValue(json: own.request.source)
        #expect(own.othersNote == nil && source["parameters"]?["othersNote"] == nil)
        #expect(source["others"]?["note"] == .object(["more": .string("und {count} weitere")]))
        #expect(source["others"]?["role"] == .string("category") && source["others"]?["entries"]?.arrayValue?.count == 4)
        for engine in ["vega-lite", "echarts"] {
            let projection = try await projector.project(document, engine: engine)
            #expect(projection.othersNote == "Other: Essen 5, Jena 4.2, Ulm 3.1, Trier 1.9")
        }
        let quiet = try projector.prepare(pie()).document
        #expect(try await projector.project(quiet, engine: "echarts").othersNote == nil)
        let odd = try projector.prepare(pie(presentation: #"{"othersNote": "yes"}"#)).document
        #expect(try finding { _ = try projector.resolve(odd) }.path == "presentation.othersNote")
    }

    @Test func aTypeWithoutGatheringSaysSo() throws {
        var document = try DiagramDocument(example: #require(projector.catalog.specimen("categorical-heatmap")))
        document.projection.others = .init()
        #expect(try finding { _ = try projector.prepare(document) }.path == "projection.others")
        document.projection.others = nil
        document.presentation["othersNote"] = .boolean(true)
        #expect(throws: DiagramDocumentError.self) { _ = try projector.resolve(document) }
    }

    /// Ranked by value the rest would come first; it stays last and has a grey of its own.
    @Test(arguments: ["keyed-measures/bar/horizontal-ranked-bar", "keyed-measures/bar/vertical-category-column"], ["echarts", "vega-lite", "plot"])
    func theRestIsLastAndGreyInRankedBars(type: String, engine: String) async throws {
        var document = try pie(#"{"max": 2}"#, type: type, columns: #"{"region": {"order": ["Jena", "Bonn", "Köln", "Ulm", "Trier", "Mainz", "Essen", "Kiel"]}, "sales": {"unit": "EUR"}}"#)
        document.projection.options["order"] = .string("descending")
        let gathered = try projector.prepare(document).document
        let source = try JSONValue(json: try await projector.project(gathered, engine: engine).request.source)
        let across = type.contains("horizontal")
        let domain = switch engine {
        case "echarts": source[across ? "yAxis" : "xAxis"]?["data"]
        case "plot": source[across ? "y" : "x"]?["domain"]
        default: source["layer"]?.arrayValue?.first?["encoding"]?[across ? "y" : "x"]?["sort"]
        }
        #expect(domain == .array([.string("Köln"), .string("Other")]))
        #expect(try await projector.project(gathered, engine: engine).request.source.contains(try grey(gathered)))
    }

    private func grey(_ document: DiagramDocument) throws -> String {
        try projector.roles(theme: projector.resolve(document).input.theme).gathered
    }

    @Test(arguments: ["echarts", "vega-lite", "plot"])
    func theRestIsTheLastGreySegment(engine: String) async throws {
        let gathered = try projector.prepare(columns(#"{"max": 3}"#)).document
        let source = try JSONValue(json: try await projector.project(gathered, engine: engine).request.source)
        let colors = switch engine {
        case "echarts": source["color"]
        case "plot": source["color"]?["range"]
        default: source["encoding"]?["color"]?["scale"]?["range"]
        }
        let style = try projector.roles(theme: projector.resolve(gathered).input.theme)
        #expect(colors == .array([.string(style.palette[0]), .string(style.palette[1]), .string(style.gathered)]))
    }

    /// Every type that the catalogue says can gather a role does so, on every engine that draws it.
    @Test func everyTypeGathersEachOfItsRoles() async throws {
        let specimens = projector.catalog.specimens.filter { !$0.parameters.others.isEmpty }
        #expect(!specimens.isEmpty)
        for specimen in specimens {
            for role in specimen.parameters.others.map(\.role) {
                var document = try DiagramDocument(example: specimen, style: ["theme": "editorial"])
                document = try Self.grown(document, column: document.projection.roles[role] ?? role, measure: #require(specimen.input.roles.first { $0.kind == .measure }?.name), order: specimen.input.roles.first { $0.name == role }?.order ?? "\(role)Order")
                document.projection.additive = true
                document.projection.others = .init(max: 2, role: role)
                document.presentation["othersNote"] = .boolean(true)
                let prepared = try projector.prepare(document).document
                #expect((prepared.projection.others?.entries?.count ?? 0) >= 2, "\(specimen.id) \(role)")
                for engine in projector.recipes.engines(for: specimen.id) {
                    let projection = try await projector.project(prepared, engine: engine)
                    #expect(projection.request.source.contains("Other"), "\(specimen.id) \(role) \(engine)")
                    #if canImport(ChartGraphicsCore)
                    guard engine == "chart-graphics" else { continue }
                    let plan = try ChartGraphicsSource(DiagramRequest(language: .swiftCharts, source: projection.request.source)).plan
                    #expect(plan.othersNote?.entries.count == prepared.projection.others?.entries?.count, "\(specimen.id) \(role)")
                    #endif
                }
            }
        }
    }

    /// The example with two more members, each a copy of the first.
    static func grown(_ document: DiagramDocument, column: String, measure: String, order: String) throws -> DiagramDocument {
        guard case .rows(let rows) = document.source.content, let first = rows.first?.objectValue?[column] else { return document }
        var document = document
        let copies = try ["Extra 1", "Extra 2"].flatMap { name in
            try rows.filter { $0.objectValue?[column] == first }.map { row in
                JSON.object(try JSONObject(members: row.objectValue!.map { JSONMember($0.key.string, value: $0.key.string == column ? .string(name) : $0.value) }))
            }
        }
        document.source.content = .rows(rows + copies)
        let more = ["Extra 1", "Extra 2"].map(JSON.string)
        if let known = document.source.columns[column]?.order { document.source.columns[column]?.order = known + more }
        if let known = document.source.context[order]?.arrayValue { document.source.context[order] = .array(Array(known) + more) }
        return document
    }
}
