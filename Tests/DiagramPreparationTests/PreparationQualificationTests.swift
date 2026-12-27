// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramPreparation
import DiagramProfiles
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
import JSON
import Pivot
import PivotStatistics
import Testing

private let bundled = Result { try Projector.bundled() }
private let computations = Result { try DiagramCatalogue.bundled().computations }

/// Raw rows on their way to a request, compared with the same rows prepared by hand or by Swift-Pivot alone.
struct PreparationQualificationTests {
    let projector: Projector

    init() throws { projector = try bundled.get() }

    // MARK: - Every computation of the catalogue

    static let types = ((try? computations.get()) ?? [:]).keys.sorted { $0.description < $1.description }

    @Test func theCatalogueHasItsComputations() {
        #expect(Self.types.count >= 39)
    }

    /// The document with raw rows and the one with the finished rows give every engine the same source.
    @Test(arguments: types)
    func rawRowsDrawLikePreparedRows(type: DiagramType) async throws {
        let computation = try #require(computations.get()[type]), example = computation.example
        let bound = try computation.bound(to: example.columns, settings: example.settings ?? [:])
        let selector = try #require(ProfileSelector(type.description))
        let engines = projector.engines(for: selector)
        try #require(!engines.isEmpty)
        let raw = DiagramDocument(source: .init(content: .rows(example.rows), context: bound.context.merging(example.context ?? [:]) { $1 }),
                                  prepare: bound.pipeline, projection: .init(type: selector, additive: true), style: ["theme": "editorial"])
        let read = try DiagramDocument(parsing: raw.text())
        #expect(read == raw)

        // Nothing draws the raw rows.
        for engine in engines {
            let error = await #expect(throws: DiagramDocumentError.self) { _ = try await projector.project(read, engine: engine) }
            #expect(error?.findings.map(\.path) == ["prepare"])
        }

        let prepared = try projector.prepare(read), computed = try #require(prepared.computation)
        #expect(computed.table.rows.contains { !$0.sourceRows.isEmpty })
        #expect(computed.table.rows.allSatisfy { $0.sourceRows.allSatisfy(example.rows.indices.contains) })

        var pipeline = try PivotPipeline(json: bound.pipeline)
        pipeline.digits = pipeline.digits ?? 15
        let rows = try pipeline.evaluate(PivotSource(json: .array(example.rows))).table.objects().map(JSON.object)
        var finished = raw
        (finished.prepare, finished.source.content) = (nil, .rows(rows))
        finished = try DiagramDocument(parsing: finished.text())
        for engine in engines {
            let one = try await projector.project(prepared.document, engine: engine).request
            let other = try await projector.project(finished, engine: engine).request
            #expect(one == other, "\(type) in \(engine)")
        }
    }

    // MARK: - The shared calculations of Swift-Pivot

    /// `Fixtures/calculations.json` is `Examples/calculations.json` of Swift-Pivot at 8d65e1a. Its numbers are worked
    /// out by fractions and formulas, not by Swift-Pivot, and its text goes to the parser as it is.
    static let calculations = Result {
        let url = Bundle.module.url(forResource: "calculations", withExtension: "json", subdirectory: "Fixtures")
        return try JSON.parse(String(contentsOf: #require(url), encoding: .utf8))
    }

    @Test(arguments: (try? calculations.get())?["examples"]?.arrayValue?.indices ?? 0..<0)
    func aSharedCalculationGivesItsNumbers(index: Int) throws {
        let file = try Self.calculations.get(), example = try #require(file["examples"]?.arrayValue)[index]
        let name = try #require(example["name"]?.stringValue), inputName = try #require(example["input"]?.stringValue)
        let input = try #require(file["inputs"]?[inputName])
        var columns: [String: DiagramDocument.Column] = [:]
        for column in input["columns"]?.arrayValue ?? [] {
            columns[try #require(column["name"]?.stringValue)] = .init(unit: column["unit"]?.stringValue)
        }
        var pipeline = try #require(example["pipeline"])
        // Without `digits` a document has the 15 of an engine's numbers, and this example has the 34 of Swift-Pivot.
        if name == "mean-by-region" { pipeline = .object(try #require(pipeline.objectValue).setting(.number(JSONNumber(integer: 34)), for: "digits")) }
        let document = try DiagramDocument(source: .init(columns: columns, content: .rows(#require(input["rows"]?.arrayValue))), prepare: pipeline,
                                           projection: .init(type: #require(ProfileSelector("keyed-measures/bar/grouped-column"))))

        if let expected = example["expectedError"] {
            let error = #expect(throws: DiagramDocumentError.self) { _ = try projector.prepare(document) }
            let finding = try #require(error?.findings.first)
            let path = try #require(expected["path"]?.stringValue), row = try #require(expected["row"])
            #expect(finding.path == "prepare." + path, "\(name)")
            #expect(finding.related == ["source.rows[\(row)]"], "\(name)")
            return
        }
        let expected = try #require(example["expected"]), prepared = try projector.prepare(document)
        let table = try #require(prepared.computation?.table)
        let given = try #require(expected["columns"]?.arrayValue), rows = try #require(expected["rows"]?.arrayValue)
        #expect(table.columns.map(\.name) == given.compactMap { $0["name"]?.stringValue }, "\(name)")
        for (column, facts) in zip(table.columns, given) {
            if let unit = facts["unit"] { #expect(.string(column.unit ?? "") == unit, "\(name) \(column.name)") }
            if let isRounded = facts["isRounded"] { #expect(.boolean(column.isRounded) == isRounded, "\(name) \(column.name)") }
        }
        try #require(table.rows.count == rows.count, "\(name)")
        for (position, row) in rows.enumerated() {
            #expect(table.rows[position].sourceRows.map { "\($0)" } == row["sourceRows"]?.arrayValue?.map(\.description), "\(name) row \(position)")
            for column in table.columns {
                let value = table[position, column.name], wanted = row["values"]?[column.name]
                if let tolerance = example["tolerance"]?[column.name] {
                    let one = try #require(Double(value?.description ?? "")), other = try #require(Double(wanted?.description ?? ""))
                    let allowed = try #require(Double(tolerance.description))
                    #expect(abs(one - other) <= allowed * abs(other), "\(name) row \(position) \(column.name)")
                } else {
                    #expect(value == wanted, "\(name) row \(position) \(column.name)")
                }
            }
        }
    }

    // MARK: - Six rows with a repeated group and a missing quantity

    /// As text, because 12.10 has to arrive as it was written.
    static let rows = """
        [{"region":"Nord","channel":"A","revenue":12.10,"quantity":2},
         {"region":"Nord","channel":"A","revenue":7.90,"quantity":3},
         {"region":"Nord","channel":"B","revenue":5,"quantity":1},
         {"region":"Süd","channel":"A","revenue":8,"quantity":4},
         {"region":"Süd","channel":"B","revenue":2,"quantity":null},
         {"region":"Süd","channel":"B","revenue":4,"quantity":5}]
        """

    func document(_ steps: String, rows: String = rows, value: String = "total", type: String = "keyed-measures/bar/grouped-column",
                  roles: String? = nil, theme: String = "editorial", pipeline: String = "") throws -> DiagramDocument {
        try DiagramDocument(parsing: """
            {"version": 1,
             "source": {"columns": {"region": {"order": ["Nord", "Süd"]}, "channel": {"order": ["A", "B"]},
                                    "revenue": {"kind": "measure", "unit": "EUR"}, "quantity": {"kind": "measure", "unit": "pieces"}}, "rows": \(rows)},
             "prepare": {"version": 1\(pipeline), "steps": [\(steps)]},
             "projection": {"type": "\(type)", "roles": \(roles ?? #"{"category": "region", "segment": "channel", "value": "\#(value)"}"#)},
             "style": {"theme": "\(theme)"}}
            """)
    }

    func grouped(_ operation: String, _ column: String = "revenue", by keys: String = #""region", "channel""#) -> String {
        #"{"pivot": {"groupBy": [\#(keys)], "measures": [{"as": "total", "op": "\#(operation)", "column": "\#(column)"}]}}"#
    }

    @Test func theChosenSumKeepsItsSourceRows() async throws {
        let document = try document(grouped("sum"))
        guard case .rows(let given) = document.source.content else { Issue.record("no rows"); return }
        #expect(given[0].description.contains("12.10") && given[4]["quantity"] == .null)

        let prepared = try projector.prepare(document), table = try #require(prepared.computation?.table)
        #expect(table.rows.indices.map { table[$0, "region"]?.stringValue } == ["Nord", "Nord", "Süd", "Süd"])
        #expect(table.rows.indices.map { table[$0, "channel"]?.stringValue } == ["A", "B", "A", "B"])
        #expect(try table.rows.indices.map { table[$0, "total"] } == [20, 5, 8, 6].map { try JSON.parse("\($0)") })
        #expect(table.rows.map(\.sourceRows) == [[0, 1], [2], [3], [4, 5]])
        #expect(table.columns.last?.isRounded == false)
        #expect(prepared.document.source.columns["total"] == .init(kind: .measure, unit: "EUR"))

        let byHand = try DiagramDocument(parsing: """
            {"version": 1,
             "source": {"columns": {"region": {"order": ["Nord", "Süd"]}, "channel": {"order": ["A", "B"]}, "total": {"kind": "measure", "unit": "EUR"}},
                        "rows": [{"region":"Nord","channel":"A","total":20}, {"region":"Nord","channel":"B","total":5},
                                 {"region":"Süd","channel":"A","total":8}, {"region":"Süd","channel":"B","total":6}]},
             "projection": {"type": "keyed-measures/bar/grouped-column", "roles": {"category": "region", "segment": "channel", "value": "total"}},
             "style": {"theme": "editorial"}}
            """)
        let engines = projector.engines(for: byHand.projection.type)
        #expect(engines.count > 1)
        for engine in engines {
            #expect(try await projector.project(prepared.document, engine: engine).request == projector.project(byHand, engine: engine).request, "\(engine)")
        }
    }

    @Test func totalAndMeanAreExactUntilTheDeclaredDigits() throws {
        let all = try #require(try projector.prepare(document(grouped("sum", by: ""))).computation?.table)
        #expect(all.rows.map(\.sourceRows) == [Array(0..<6)])
        #expect(all[0, "total"] == (try JSON.parse("39")))

        // 25/3 with 15 digits, as many as every engine keeps, and with the digits that a document asks for.
        let mean = try #require(try projector.prepare(document(grouped("mean", by: #""region""#))).computation?.table)
        #expect(mean[0, "total"] == (try JSON.parse("8.33333333333333")))
        #expect(mean.columns.last?.isRounded == true && mean.rows[0].sourceRows == [0, 1, 2])
        let short = try #require(try projector.prepare(document(grouped("mean", by: #""region""#), pipeline: #", "digits": 4"#)).computation?.table)
        #expect(short[0, "total"] == (try JSON.parse("8.333")))
    }

    /// More digits than an engine's numbers keep are no reason to round in silence: the document names 34, the projection refuses them.
    @Test func moreDigitsThanAnEngineKeepsAreRefused() async throws {
        let long = try projector.prepare(document(grouped("mean"), rows: Self.rows.replacing("12.10", with: "12.11").replacing("\"channel\":\"B\",\"revenue\":5", with: "\"channel\":\"A\",\"revenue\":5"),
                                                  pipeline: #", "digits": 34"#))
        #expect(long.computation?.table[0, "total"] == (try JSON.parse("8.336666666666666666666666666666667")))
        let error = await #expect(throws: ExactPayloadError.self) { _ = try await projector.project(long.document, engine: "vega-lite") }
        #expect(error?.issues.map(\.path) == ["data[0].value"])
    }

    @Test func aMissingQuantityIsNeverZero() async throws {
        let sum = try #require(try projector.prepare(document(grouped("sum", "quantity"))).computation?.table)
        #expect(sum[3, "total"] == (try JSON.parse("5")))
        // Over both rows a null counted as 0 would give 2.5.
        let mean = try #require(try projector.prepare(document(grouped("mean", "quantity"))).computation?.table)
        #expect(mean[3, "total"] == (try JSON.parse("5")))

        // A group with nothing but the missing value has no sum, and a chart that needs one says so.
        let alone = Self.rows.replacing(#""quantity":5"#, with: #""quantity":null"#)
        let prepared = try projector.prepare(document(grouped("sum", "quantity"), rows: alone))
        #expect(prepared.computation?.table[3, "total"] == nil)
        for engine in projector.engines(for: prepared.document.projection.type) {
            await #expect(throws: (any Error).self, "\(engine)") { _ = try await projector.project(prepared.document, engine: engine) }
        }
    }

    @Test func groupsStandInTheOrderOfTheirFirstRow() throws {
        let reversed = try JSON.array(#require(JSON.parse(Self.rows).arrayValue).reversed()).description
        let table = try #require(try projector.prepare(document(grouped("sum"), rows: reversed)).computation?.table)
        #expect(table.rows.map(\.sourceRows) == [[0, 1], [2], [3], [4, 5]])
        #expect(try table.rows.indices.map { table[$0, "total"] } == [6, 8, 5, 20].map { try JSON.parse("\($0)") })
    }

    // MARK: - Edges of bins

    /// Intervals hold their lower edge, so 0 and 5 open one and -5 does too. Counted by hand.
    @Test func valuesOnAnEdgeCountOnce() throws {
        let rows = #"[{"v":-5},{"v":-0.1},{"v":0},{"v":4.9},{"v":4.9},{"v":5},{"v":14.9}]"#
        let steps = #"{"pivot": {"derive": [{"as": "bin", "op": "bin", "column": "v", "lower": "lo", "upper": "hi", "width": 5}], "groupBy": ["bin"], "measures": [{"as": "n", "op": "count"}], "complete": ["bin"], "output": ["lo", "hi", "n"]}}"#
        let table = try #require(try projector.prepare(document(steps, rows: rows)).computation?.table)
        #expect(try table.rows.map { try $0.values.map { try #require($0).description } } == [["-5", "0", "2"], ["0", "5", "3"], ["5", "10", "1"], ["10", "15", "1"]])
        #expect(table.rows.map(\.sourceRows) == [[0, 1], [2, 3, 4], [5], [6]])
        // An empty interval in between is a 0 without source rows.
        let gap = try #require(try projector.prepare(document(steps, rows: #"[{"v":1},{"v":11}]"#)).computation?.table)
        #expect(gap.rows.map(\.sourceRows) == [[0], [], [1]])
        #expect(gap[1, "n"] == (try JSON.parse("0")))
    }

    @Test func textInAMeasureNamesItsRow() throws {
        let rows = Self.rows.replacing(#""revenue":8"#, with: #""revenue":"acht""#)
        let error = #expect(throws: DiagramDocumentError.self) { _ = try projector.prepare(document(grouped("sum"), rows: rows)) }
        #expect(error?.findings.first?.related == ["source.rows[3]"])
    }

    // MARK: - Cache and cancellation

    @Test @MainActor func theCacheFollowsDataPreparationAndStyle() async throws {
        let recorder = Recorder()
        let runtime = try DiagramRuntime(registry: DiagramRegistry([.init(descriptor: Recorder.descriptor) { recorder }]))
        func draw(_ document: DiagramDocument) async throws -> DiagramArtwork {
            try await runtime.render(projector.project(projector.prepare(document).document, engine: "vega-lite").request)
        }
        let first = try await draw(document(grouped("sum")))
        #expect(try await draw(document(grouped("sum"))) == first)
        #expect(runtime.statistics.cacheHits == 1 && recorder.renders == 1)

        _ = try await draw(document(grouped("sum"), rows: Self.rows.replacing("7.90", with: "7.91")))
        _ = try await draw(document(grouped("max")))
        _ = try await draw(document(grouped("sum"), theme: "midnight"))
        #expect(runtime.statistics.cacheHits == 1 && recorder.renders == 4)

        // Other raw rows with the same result are the same drawing. Their source rows belong to the document, not to the artwork.
        let split = Self.rows.replacing(#""revenue":5,"#, with: #""revenue":5.0,"#)
        #expect(try await draw(document(grouped("sum"), rows: split)) == first)
        #expect(recorder.renders == 4)
    }

    /// Whatever noticed it first, a host sees the error that every cancelled task has.
    @Test func aCancelledTaskStopsAPreparation() async throws {
        let rows = "[" + (0..<20_000).map { #"{"region":"\#($0 % 7)","channel":"A","revenue":\#($0)}"# }.joined(separator: ",") + "]"
        let document = try document(grouped("sum"), rows: rows), projector = projector
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try projector.prepare(document)
        }
        await #expect(throws: CancellationError.self) { _ = try await task.value }
    }
}

/// Counts what reaches a renderer.
@MainActor private final class Recorder: DiagramEngine {
    static let descriptor = DiagramEngineDescriptor(
        language: .vegaLite, displayName: "Recorder", engineVersion: "recorder-1", upstreamVersion: "1", package: "Tests",
        fenceNames: ["vega-lite"], fileExtensions: ["vl.json"], sourceFormat: .json, maximumSourceLength: 1_000_000)
    var renders = 0

    func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        renders += 1
        return DiagramArtwork(language: request.language, pdf: Data(request.source.utf8), svg: nil, width: 1, height: 1, engineVersion: "recorder-1")
    }
}
