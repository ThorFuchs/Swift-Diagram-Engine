// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramPreparation
import DiagramProjection
import JSON
import Testing

struct PreparationTests {
    let projector = try! Projector.bundled()

    static let rows = """
        [{"region": "Nord", "channel": "Direkt", "sales": 10.1}, {"region": "Nord", "channel": "Direkt", "sales": 0.2},
         {"region": "Süd", "channel": "Direkt", "sales": 30}, {"region": "Nord", "channel": "Partner", "sales": 7},
         {"region": "Süd", "channel": "Partner", "sales": 25}]
        """

    func document(_ prepare: String, type: String = "keyed-measures/bar/grouped-column",
                  roles: String = #"{"category": "region", "segment": "channel", "value": "total"}"#,
                  columns: String = #"{"sales": {"kind": "measure", "unit": "EUR"}, "region": {"order": ["Nord", "Süd"]}, "channel": {"order": ["Direkt", "Partner"]}}"#,
                  context: String = "{}") throws -> DiagramDocument {
        try DiagramDocument(parsing: """
            {"version": 1, "source": {"columns": \(columns), "rows": \(Self.rows), "context": \(context)}, "prepare": {"version": 1, "steps": \(prepare)},
             "projection": {"type": "\(type)", "roles": \(roles)}, "style": {"theme": "editorial"}}
            """)
    }

    func total(_ operation: String = "sum") -> String {
        #"[{"pivot": {"groupBy": ["region", "channel"], "measures": [{"as": "total", "op": "\#(operation)", "column": "sales"}]}}]"#
    }

    func finding(_ body: () throws -> Void) throws -> SelectionFinding {
        let error = try #require(throws: DiagramDocumentError.self, performing: body)
        return try #require(error.findings.first)
    }

    @Test func stepsSurviveReadingAndWriting() throws {
        let document = try document(total())
        #expect(document.prepare != nil)
        #expect(try DiagramDocument(parsing: document.text()) == document)
    }

    @Test func rawRowsBecomeTheDrawing() async throws {
        let prepared = try projector.prepare(document(total()))
        #expect(prepared.document.prepare == nil)
        #expect(prepared.computation?.table[0, "total"] == (try JSON.parse("10.3")))
        #expect(prepared.computation?.table.rows[0].sourceRows == [0, 1])
        let resolved = try projector.resolve(prepared.document)
        #expect(resolved.unused.isEmpty)
        #expect(resolved.input.context?["unit"]?.stringValue == "EUR")
        #expect(resolved.input.context?["categoryOrder"] == (try JSON.parse(#"["Nord", "Süd"]"#)))
        for engine in ["vega-lite", "echarts", "plot"] {
            let projection = try await projector.project(prepared.document, engine: engine)
            #expect(projection.request.source.contains("10.3"), "\(engine)")
        }
    }

    @Test func aDocumentWithStepsIsNeverDrawnFromItsRawRows() throws {
        let document = try document(total())
        #expect(try finding { _ = try projector.resolve(document) }.path == "prepare")
    }

    @Test func aDocumentWithoutStepsStaysAsItIs() throws {
        for specimen in projector.catalog.specimens {
            let document = try DiagramDocument(example: specimen)
            let prepared = try projector.prepare(document)
            #expect(prepared.document == document && prepared.computation == nil, "\(specimen.id)")
        }
    }

    /// Sums of parts may be stacked, means may not.
    @Test func additivityComesFromTheComputation() throws {
        #expect(try projector.prepare(document(total("mean"))).document.projection.additive == false)
        // Nobody has said whether sales add up, so the sum doesn't know either.
        #expect(try projector.prepare(document(total())).document.projection.additive == nil)
        let count = #"[{"pivot": {"groupBy": ["region", "channel"], "measures": [{"as": "total", "op": "count"}]}}]"#
        #expect(try projector.prepare(document(count)).document.projection.additive == true)
        var stated = try document(total("mean"))
        stated.projection.additive = true
        #expect(try projector.prepare(stated).document.projection.additive == true)
    }

    /// A count under the name of the counted column isn't an amount of money.
    @Test func aReusedNameDoesNotKeepTheOldUnit() throws {
        let count = #"[{"pivot": {"groupBy": ["region", "channel"], "measures": [{"as": "sales", "op": "count"}]}}]"#
        #expect(try projector.prepare(document(count)).document.source.columns["sales"]?.unit == nil)
    }

    @Test func aComputedColumnCanBeDeclared() throws {
        let count = #"[{"pivot": {"groupBy": ["region", "channel"], "measures": [{"as": "total", "op": "count"}]}}]"#
        let prepared = try projector.prepare(document(count, columns: #"{"total": {"unit": "orders"}}"#))
        #expect(prepared.document.source.columns["total"] == .init(kind: .measure, unit: "orders"))
    }

    @Test func quotientsFitTheNumbersOfAnEngine() async throws {
        let steps = #"[{"pivot": {"groupBy": ["region", "channel"], "measures": [{"as": "n", "op": "count"}]}}, {"pivot": {"select": ["region", "channel", "n"], "calculate": [{"as": "total", "op": "ratio", "column": "n", "to": {"row": {"column": "channel", "op": "equals", "value": "Direkt"}}, "within": ["region"]}]}}, {"pivot": {"derive": [{"as": "third", "op": "divide", "column": "total", "with": 3}], "select": ["region", "channel", "third"], "output": ["region", "channel", {"column": "third", "as": "total"}]}}]"#
        let prepared = try projector.prepare(document(steps, context: #"{"unit": "share"}"#))
        #expect(prepared.computation?.steps.count == 3)
        #expect(prepared.computation?.table.rows[0].sourceRows == [0, 1])
        #expect(try await projector.project(prepared.document, engine: "vega-lite").request.source.contains("0.333333333333333"))
    }

    @Test func statisticsAreAStepToo() throws {
        let steps = #"[{"statistics": {"op": "density", "column": "sales", "bandwidth": 5, "points": 5, "within": ["channel"]}}]"#
        let prepared = try projector.prepare(document(steps, type: "sample-populations/density/overlapping-density-curves",
                                                       roles: #"{"series": "channel"}"#))
        #expect(prepared.computation?.table.columns.map(\.name) == ["channel", "x", "density"])
        #expect(prepared.computation?.table.rows.count == 10)
    }

    @Test func aProblemNamesItsPlaceInTheDocument() throws {
        let unknown = total().replacing(#""column": "sales""#, with: #""column": "amount""#)
        #expect(try finding { _ = try projector.prepare(document(unknown)) }.path == "prepare.steps[0].pivot.measures[0].column")
        #expect(try finding { _ = try projector.prepare(document(#"[{"sql": {}}]"#)) }.path == "prepare.steps[0].sql")
        #expect(try finding { _ = try projector.prepare(document("[]")) }.path == "prepare.steps")
        let list = try document(total()).json.objectValue!
        #expect(try finding { _ = try DiagramDocument(json: .object(list.setting(.array([]), for: "prepare"))) }.path == "prepare")
        let text = total().replacing(#""column": "sales""#, with: #""column": "channel""#)
        let wrong = try finding { _ = try projector.prepare(document(text)) }
        #expect(wrong.path.hasPrefix("prepare.steps[0].pivot.measures[0]"))
        #expect(wrong.related == ["source.rows[0]"])
    }
}
