// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Diagrams
import Foundation
import JSON
import Testing
@testable import DiagramProjection

private let shared = Result { try Projector.bundled() }

/// Arrows between marks, a break in the value axis and filled circles in a table.
@Suite struct AdditionTests {
    let projector: Projector

    init() throws { projector = try shared.get() }

    static let arrow = #"[{"kind":"change","from":{"region":"Nord","channel":"Direkt"},"to":{"region":"Süd","channel":"Direkt"},"form":"straight","position":"middle"}]"#

    func document(annotations: String = arrow, valueBreak: String? = nil) throws -> DiagramDocument {
        var text = DiagramDocumentTests.sales.replacingOccurrences(of: #""presentation": {"#, with: "\"annotations\": \(annotations), \"presentation\": {")
        if let valueBreak { text = text.replacingOccurrences(of: #""legend": false"#, with: "\"legend\": false, \"valueBreak\": \(valueBreak)") }
        return try DiagramDocument(parsing: text)
    }

    func findings(_ body: () async throws -> Void) async -> [SelectionFinding] {
        do { try await body() } catch let error as DiagramDocumentError { return error.findings } catch { Issue.record(error) }
        return []
    }

    /// The document names columns, the renderer gets roles, and nothing else changes on the way.
    @Test func anArrowReachesTheRendererByRole() async throws {
        let document = try document(valueBreak: #"{"from":70,"to":75.5}"#)
        #expect(try DiagramDocument(parsing: document.text()) == document)
        let source = try JSONValue(json: try await projector.project(document, engine: "chart-graphics").request.source)
        let arrow = try #require(source["annotations"]?.arrayValue?.first)
        #expect(arrow["from"] == .object(["category": .string("Nord"), "segment": .string("Direkt")]))
        #expect(arrow["to"] == .object(["category": .string("Süd"), "segment": .string("Direkt")]))
        #expect(arrow["form"] == .string("straight") && arrow["position"] == .string("middle"))
        #expect(source["valueBreak"] == .object(["from": .number(70), "to": .number(75.5)]))
        #expect(source["parameters"]?["valueBreak"] == nil)
    }

    @Test func aLineReachesTheRendererByRole() async throws {
        let document = try document(annotations: #"[{"kind":"valueLine","at":"mean","of":{"channel":"Direkt"}},{"kind":"valueLine","at":130.5,"label":"Ziel"}]"#)
        #expect(try DiagramDocument(parsing: document.text()) == document)
        let source = try JSONValue(json: try await projector.project(document, engine: "chart-graphics").request.source)
        #expect(source["annotations"] == .array([
            .object(["kind": .string("valueLine"), "at": .string("mean"), "of": .object(["segment": .string("Direkt")])]),
            .object(["kind": .string("valueLine"), "at": .number(130.5), "label": .string("Ziel")]),
        ]))
        await #expect(throws: ProjectionError.additionNotDrawn("valueLine", engine: "echarts", engines: ["chart-graphics"])) {
            _ = try await projector.project(document, engine: "echarts")
        }
    }

    @Test func aDocumentWithoutAdditionsHasNoneInItsSource() async throws {
        let source = try await projector.project(DiagramDocument(parsing: DiagramDocumentTests.sales), engine: "chart-graphics").request.source
        #expect(!source.contains("annotations") && !source.contains("valueBreak"))
    }

    /// Every type that says it takes an addition gets it through to the renderer's own reading.
    @Test func everyAcceptingTypeIsDrawnByOneEngine() throws {
        let accepting = projector.catalog.specimens.filter { !$0.parameters.accepts.isEmpty }
        #expect(!accepting.isEmpty)
        for specimen in accepting {
            #expect(projector.recipes.recipe(specimen: specimen.id, engine: "chart-graphics") != nil, "\(specimen.id)")
        }
    }

    @Test(arguments: ["vega-lite", "echarts", "plot"])
    func otherEnginesRefuseInsteadOfLeavingItOut(engine: String) async throws {
        await #expect(throws: ProjectionError.additionNotDrawn("change", engine: engine, engines: ["chart-graphics"])) {
            _ = try await projector.project(try document(), engine: engine)
        }
        await #expect(throws: ProjectionError.additionNotDrawn("valueBreak", engine: engine, engines: ["chart-graphics"])) {
            _ = try await projector.project(try document(annotations: "[]", valueBreak: #""auto""#), engine: engine)
        }
    }

    @Test func aTypeThatTakesNoneSaysSo() async throws {
        let field = try #require(projector.catalog.specimen("categorical-heatmap"))
        var document = try DiagramDocument(example: field)
        let column = "column"
        document.annotations = [.object(try JSONObject(members: [
            JSONMember("kind", value: .string("change")),
            JSONMember("from", value: .object(try JSONObject(members: [JSONMember(column, value: .string("a"))]))),
            JSONMember("to", value: .object(try JSONObject(members: [JSONMember(column, value: .string("b"))]))),
        ]))]
        document.presentation["valueBreak"] = .string("auto")
        let paths = await findings { _ = try await projector.project(document, engine: "chart-graphics") }.map(\.path)
        #expect(paths.contains("annotations") && paths.contains("presentation.valueBreak"))
    }

    @Test func aColumnTheDiagramDoesNotShowIsNamed() async throws {
        let document = try document(annotations: #"[{"kind":"change","from":{"region":"Nord"},"to":{"city":"Süd"}}]"#)
        let found = await findings { _ = try await projector.project(document, engine: "chart-graphics") }
        #expect(found.map(\.path) == ["annotations[0].to.city"])
    }

    @Test(arguments: [
        (#"{}"#, ["annotations"]),
        (#"[{"kind":"arrow","from":{"region":"Nord"},"to":{"region":"Süd"}}]"#, ["annotations[0].kind"]),
        (#"[{"kind":"change","from":{},"show":"ratio","form":"round","position":"below"}]"#,
         ["annotations[0].show", "annotations[0].form", "annotations[0].position", "annotations[0].from", "annotations[0].to"]),
        (#"[{"kind":"change","from":{"region":"Nord"},"to":{"region":"Süd"},"value":3}]"#, ["annotations[0].value"]),
        (#"[{"kind":"valueLine"},{"kind":"valueLine","at":"mode","label":3,"of":{}},{"kind":"valueLine","at":1,"show":"percent"}]"#,
         ["annotations[0].at", "annotations[1].at", "annotations[1].label", "annotations[1].of", "annotations[2].show"]),
    ])
    func theReaderNamesWhatIsWrong(annotations: String, paths: [String]) async {
        let found = await findings { _ = try document(annotations: annotations) }
        #expect(Set(found.map(\.path)) == Set(paths), "\(found)")
    }

    @Test func thePublishedSchemaKnowsTheAdditions() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("schema/diagram-document-1.schema.json")
        let schema = try JSONValue(data: Data(contentsOf: url))
        let good = try JSONValue(json: document(valueBreak: #"{"from":70,"to":75}"#).text())
        #expect(SchemaValidator.validate(good, against: schema).isEmpty)
        let line = try JSONValue(json: document(annotations: #"[{"kind":"valueLine","at":"median","label":"Mitte"},{"kind":"valueLine","at":3}]"#).text())
        #expect(SchemaValidator.validate(line, against: schema).isEmpty)
        let bad = try JSONValue(json: DiagramDocumentTests.sales.replacingOccurrences(of: #""legend": false"#, with: #""valueBreak": {"from":70}"#))
        #expect(!SchemaValidator.validate(bad, against: schema).isEmpty)
    }

    // MARK: The data table

    func table(_ table: String, additive: Bool? = true) throws -> DiagramDocument {
        var text = DiagramDocumentTests.sales.replacingOccurrences(of: #""legend": false"#, with: "\"legend\": false, \"dataTable\": \(table)")
        for (sales, stores) in [("125.1", "12"), ("80", "12"), ("60", "\"neu\"")] {
            text = text.replacingOccurrences(of: "\"sales\": \(sales) }", with: "\"sales\": \(sales), \"stores\": \(stores) }")
        }
        if let additive { text = text.replacingOccurrences(of: #""projection": {"#, with: "\"projection\": { \"additive\": \(additive),") }
        return try DiagramDocument(parsing: text)
    }

    @Test func aTableReachesTheRendererWithTheValuesOfItsColumns() async throws {
        let document = try table(#"{ "total": true, "columns": ["stores"] }"#)
        #expect(try DiagramDocument(parsing: document.text()) == document)
        let resolved = try projector.resolve(document)
        #expect(resolved.input.dataTable == DiagramDataTable(total: true, columns: [.init(name: "stores", values: [try JSON.parse("12"), try JSON.parse("12"), .string("neu"), .null])]))
        let source = try JSONValue(json: try await projector.project(document, engine: "chart-graphics").request.source)
        #expect(source["dataTable"] == .object(["total": .bool(true), "columns": .array([.object([
            "name": .string("stores"), "values": .array([.number(12), .number(12), .string("neu"), .null])])])]))
        // The rows of the data have the roles of the diagram type only.
        #expect(source["data"]?.arrayValue?.allSatisfy { $0["stores"] == nil } == true)
        // The way back to a document keeps the table and its column.
        let specimen = try #require(projector.catalog.specimens(for: document.projection.type).first)
        #expect(try projector.resolve(DiagramDocument(resolved.input, for: specimen)).input.dataTable == resolved.input.dataTable)
    }

    @Test func noTableIsTheDefaultAndFalse() async throws {
        #expect(try projector.resolve(table("false")).input.dataTable == nil)
        #expect(try projector.resolve(table("true", additive: nil)).input.dataTable == DiagramDataTable())
        #expect(try projector.resolve(table("{}", additive: nil)).input.dataTable == DiagramDataTable())
    }

    @Test(arguments: [
        (#"{ "total": true }"#, Bool?.none, "presentation.dataTable.total"),
        (#"{ "total": true }"#, false, "presentation.dataTable.total"),
        (#"{ "total": 1 }"#, true, "presentation.dataTable.total"),
        (#"{ "sum": true }"#, true, "presentation.dataTable.sum"),
        (#"{ "columns": "stores" }"#, true, "presentation.dataTable.columns"),
        (#"{ "columns": ["city"] }"#, true, "presentation.dataTable.columns[0]"),
        (#"{ "columns": ["sales"] }"#, true, "presentation.dataTable.columns[0]"),
        (#"{ "columns": ["stores", "stores"] }"#, true, "presentation.dataTable.columns[1]"),
        (#""below""#, true, "presentation.dataTable"),
    ])
    func aWrongTableIsNamed(text: String, additive: Bool?, path: String) async throws {
        let document = try table(text, additive: additive)
        #expect(await findings { _ = try projector.resolve(document) }.map(\.path) == [path])
    }

    @Test func onlyOurOwnRendererGetsATable() async throws {
        for engine in ["vega-lite", "echarts", "plot"] {
            await #expect(throws: ProjectionError.additionNotDrawn("dataTable", engine: engine, engines: ["chart-graphics"])) {
                _ = try await projector.project(try table("true"), engine: engine)
            }
        }
    }

    @Test func aTypeWithoutATableOrATotalSaysSo() async throws {
        var field = try DiagramDocument(example: try #require(projector.catalog.specimen("categorical-heatmap")))
        field.presentation["dataTable"] = .boolean(true)
        #expect(await findings { _ = try projector.resolve(field) }.map(\.path) == ["presentation.dataTable"])
        var index = try DiagramDocument(example: try #require(projector.catalog.specimen("relative-index-line")))
        index.projection.additive = true
        index.presentation["dataTable"] = try JSON.parse(#"{"total": true}"#)
        #expect(await findings { _ = try projector.resolve(index) }.map(\.path) == ["presentation.dataTable.total"])
    }

    /// The same rule holds for an input that comes from no document.
    @Test func aTotalNeedsAdditiveValuesWithoutADocumentToo() async throws {
        var input = try projector.resolve(table("true", additive: nil)).input
        input.dataTable?.total = true
        await #expect(throws: ProjectionError.self) { _ = try await projector.project(input, engine: "chart-graphics") }
        input.qualifications.additive = true
        _ = try await projector.project(input, engine: "chart-graphics")
    }

    /// Only a document that names a size keeps it, because the default of a type can be too small for its table.
    @Test func aTableWithoutAChosenSizeLeavesTheSizeToTheEngine() async throws {
        let specimen = try #require(projector.catalog.specimen("temporal-period-column"))
        var document = try DiagramDocument(example: specimen, style: ["theme": "editorial"])
        (document.presentation["width"], document.presentation["height"]) = (nil, nil)
        #expect(try await projector.project(document, engine: "chart-graphics").request.chartSize != nil)
        document.presentation["dataTable"] = .boolean(true)
        #expect(try await projector.project(document, engine: "chart-graphics").request.chartSize == nil)
        document.presentation["width"] = try JSON.parse("700")
        #expect(try await projector.project(document, engine: "chart-graphics").request.chartSize?.width == 700)
    }

    @Test func thePublishedSchemaKnowsTheTable() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("schema/diagram-document-1.schema.json")
        let schema = try JSONValue(data: Data(contentsOf: url))
        for good in ["true", #"{ "total": true, "columns": ["stores"] }"#] {
            #expect(SchemaValidator.validate(try JSONValue(json: table(good).text()), against: schema).isEmpty)
        }
        #expect(!SchemaValidator.validate(try JSONValue(json: table(#"{ "sum": true }"#).text()), against: schema).isEmpty)
    }

    // MARK: Filled circles

    static let columns = #"{"columns":[{"name":"Projekt","type":"text"},{"name":"Reife","type":"number","display":"filledCircleWithValue","maximum":5}]}"#

    func table(engine: String) async throws -> String {
        let specimen = try #require(projector.catalog.specimen("typed-data-table"))
        return try await projector.project(ProjectionInput(selector: specimen.selector, data: try JSONValue(json: #"[{"cells":["A",3]}]"#),
                                                           context: try JSONValue(json: Self.columns)), engine: engine).request.source
    }

    @Test func aFilledCircleReachesTheTable() async throws {
        let source = try await table(engine: "composition-graphics")
        #expect(source.contains(#""display": "filledCircleWithValue""#) && source.contains(#""maximum": 5"#), "\(source)")
    }

    @Test func aTableWithoutCirclesRefusesThem() async throws {
        do {
            _ = try await table(engine: "plot")
            Issue.record("Observable Plot has no circles.")
        } catch ProjectionError.optionsNotDrawn(let found) {
            #expect(found.map(\.path).contains("context.columns[1].display") && found.allSatisfy { $0.engines == ["composition-graphics"] }, "\(found)")
        }
    }
}
