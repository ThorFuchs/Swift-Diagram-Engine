// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Diagrams
import Foundation
import JSON
import Testing
@testable import DiagramProjection

private let shared = Result { try Projector.bundled() }
private let grouped = "keyed-measures/bar/grouped-column"

@Suite struct DiagramDocumentTests {
    let projector: Projector

    init() throws {
        projector = try shared.get()
    }

    /// The document of the documentation: the owner's column names, no engine.
    static let sales = """
        {
          "version": 1,
          "source": {
            "name": "Umsatz 2026",
            "columns": {
              "region": { "kind": "dimension", "order": ["Nord", "Süd"] },
              "channel": { "kind": "dimension", "order": ["Direkt", "Partner"] },
              "sales": { "kind": "measure", "unit": "Stück" }
            },
            "rows": [
              { "region": "Nord", "channel": "Direkt", "sales": 125.1 },
              { "region": "Nord", "channel": "Partner", "sales": 80 },
              { "region": "Süd", "channel": "Direkt", "sales": 60 },
              { "region": "Süd", "channel": "Partner", "sales": 0 }
            ]
          },
          "projection": {
            "type": "keyed-measures/bar/grouped-column",
            "roles": { "category": "region", "segment": "channel", "value": "sales" }
          },
          "presentation": { "width": 640, "height": 360, "legend": false },
          "style": { "theme": "midnight" }
        }
        """

    @Test func aColumnThatIsOnlyInTheRowsIsNamedToo() throws {
        let document = try changed(#""sales": 80 }"#, #""sales": 80, "remark": "Messe" }"#)
        #expect(try projector.resolve(document).unused.map(\.path) == ["source.columns.remark"])
        #expect(try projector.resolve(DiagramDocument(parsing: Self.sales)).unused.isEmpty)
    }

    func changed(_ old: String, _ new: String) throws -> DiagramDocument {
        #expect(Self.sales.contains(old))
        return try DiagramDocument(parsing: Self.sales.replacingOccurrences(of: old, with: new))
    }

    func findings(_ body: () throws -> Void) -> [SelectionFinding] {
        do { try body() } catch let error as DiagramDocumentError { return error.findings } catch { Issue.record(error) }
        return []
    }

    // MARK: - Every contract

    /// Each of the catalogue's contracts can be written as a document and
    /// comes back as exactly the same data, context and parameters.
    @Test func everyCatalogueExampleSurvivesTheDocument() throws {
        for specimen in projector.catalog.specimens {
            let document = try DiagramDocument(example: specimen, style: ["theme": "editorial"])
            let read = try DiagramDocument(parsing: document.text())
            #expect(read == document, "\(specimen.id)")
            let resolved = try projector.resolve(read)
            #expect(resolved.unused.isEmpty, "\(specimen.id): \(resolved.unused)")
            #expect(resolved.input.data == (try ExactPayload.raise(specimen.example.data)), "\(specimen.id)")
            #expect((resolved.input.context?.objectValue?.count ?? 0) == (specimen.example.context?.objectValue?.count ?? 0), "\(specimen.id)")
            if let context = specimen.example.context {
                #expect(resolved.input.context == (try ExactPayload.raise(context)), "\(specimen.id)")
            }
            #expect(resolved.input.parameters == (try ExactPayload.raise(specimen.example.parameters ?? .object([:]))), "\(specimen.id)")
        }
    }

    /// The same source text, through the contract and through the document.
    @Test(arguments: ["editorial", "midnight"])
    func everyRecipeDrawsTheSameFromTheDocument(theme: String) async throws {
        var compared = 0
        for recipe in projector.recipes.recipes {
            let specimen = try #require(projector.catalog.specimen(recipe.specimen))
            let direct = try await projector.project(
                ProjectionInput(selector: specimen.selector, data: specimen.example.data, context: specimen.example.context,
                                parameters: specimen.example.parameters, theme: ["theme": theme]), engine: recipe.engine)
            let document = try DiagramDocument(parsing: DiagramDocument(example: specimen, style: ["theme": theme]).text())
            let projected = try await projector.project(document, engine: recipe.engine)
            #expect(projected.request == direct.request, "\(recipe.specimen) \(recipe.engine)")
            compared += 1
        }
        #expect(compared == projector.recipes.recipes.count && compared >= 215)
    }

    // MARK: - Columns, roles and facts

    @Test func columnsFillRolesAndCarryTheirFacts() throws {
        let input = try projector.resolve(DiagramDocument(parsing: Self.sales)).input
        #expect(input.selector.description == grouped)
        #expect(input.data[0] == (try JSON.parse(#"{"category":"Nord","segment":"Direkt","value":125.1}"#)))
        #expect(input.context == (try JSON.parse(#"{"unit":"Stück","categoryOrder":["Nord","Süd"],"segmentOrder":["Direkt","Partner"]}"#)))
        #expect(input.parameters == (try JSON.parse(#"{"width":640,"height":360,"showLegend":false}"#)))
        #expect(input.theme == ["theme": "midnight"])
        #expect(input.qualifications.additive == nil)
    }

    /// An empty table has no columns to find; the type decides if that is allowed.
    @Test func anEmptyTableIsACalendarWithoutEntries() async throws {
        let document = try DiagramDocument(parsing: #"""
            {"version": 1, "source": {"rows": [], "context": {"period": "2026-12"}},
             "projection": {"type": "civil-temporal-structure/calendar-period-grid/calendar.month-grid"}, "style": {"theme": "editorial"}}
            """#)
        let projection = try await projector.project(document, engine: "temporal-graphics")
        #expect(!projection.request.source.contains("highlight"))
    }

    @Test func oneDocumentServesEveryEngine() async throws {
        let document = try DiagramDocument(parsing: Self.sales)
        for engine in ["vega-lite", "echarts", "plot"] {
            let projection = try await projector.project(document, engine: engine)
            #expect(projection.request.source.contains("125.1"), "\(engine)")
        }
    }

    @Test func columnsWithoutARoleStayOutOfTheProjectionAndAreNamed() throws {
        let resolved = try projector.resolve(changed(
            #""sales": { "kind": "measure", "unit": "Stück" }"#,
            #""sales": { "kind": "measure", "unit": "Stück" }, "note": { "kind": "dimension" }"#))
        #expect(resolved.unused.map(\.path) == ["source.columns.note"])
        let extra = try projector.resolve(changed(#""channel": "Partner", "sales": 0"#, #""channel": "Partner", "id": 7, "sales": 0"#))
        #expect(extra.input.data[3]?.objectValue?.count == 3)
    }

    @Test func aDimensionCantFillAMeasure() throws {
        let document = try changed(#""kind": "measure""#, #""kind": "dimension""#)
        let found = findings { _ = try projector.resolve(document) }
        #expect(found.map(\.path) == ["projection.roles.value"])
        #expect(found.first?.related == ["source.columns.sales.kind"])
    }

    @Test func everyFindingIsReportedAtOnce() throws {
        let document = try changed(#""category": "region", "segment": "channel""#, #""category": "town", "colour": "channel""#)
        var broken = document
        broken.presentation["showLegend"] = .boolean(true)
        broken.projection.options["width"] = .boolean(true)
        let found = findings { _ = try projector.resolve(broken) }
        #expect(found.map(\.path) == ["projection.roles.colour", "projection.roles.category", "projection.roles.segment",
                                      "projection.options.width", "presentation.showLegend"])
        #expect(found.allSatisfy { !$0.suggestion.isEmpty })
    }

    /// A document that names a type by an earlier key is one of the type of today.
    @Test func aDocumentWithAnEarlierKeyStillOpens() async throws {
        let specimen = try #require(projector.catalog.specimen("correlation-matrix"))
        let old = try #require(ProfileSelector("indexed-grids/tensor-heatmap/correlation-matrix"))
        var document = try DiagramDocument(example: specimen)
        let today = try await projector.project(document, engine: "chart-graphics").request.source
        document.projection.type = old
        let resolved = try projector.resolve(document)
        #expect(resolved.unused.isEmpty)
        #expect(try await projector.project(document, engine: "chart-graphics").request.source == today)
        #expect(projector.engines(for: old) == projector.engines(for: specimen.selector))
    }

    @Test func columnsThatShareAUnitMustAgree() throws {
        let specimen = try #require(projector.catalog.specimen("point-interval-estimate"))
        var document = try DiagramDocument(example: specimen)
        document.source.columns["upper"]?.unit = "other"
        let found = findings { _ = try projector.resolve(document) }
        #expect(found.map(\.path) == ["source.columns.upper.unit"])
        #expect(found.first?.related == ["source.columns.estimate.unit"])
    }

    @Test func optionsAndPresentationAreKeptApart() throws {
        let specimen = try #require(projector.catalog.specimen("hexbin-count"))
        let document = try DiagramDocument(example: specimen)
        #expect(document.projection.options.keys.sorted() == ["binWidth"])
        #expect(document.presentation["binWidth"] == nil)
        var moved = document
        moved.presentation["binWidth"] = moved.projection.options.removeValue(forKey: "binWidth")
        let found = findings { _ = try projector.resolve(moved) }
        #expect(found.map(\.path) == ["presentation.binWidth"])
        #expect(found.first?.suggestion.contains("projection.options") == true)
    }

    @Test func additivityBelongsToTheProjection() async throws {
        let stacked = try changed("grouped-column", "stacked-absolute-column")
        #expect(try await projector.project(stacked, engine: "vega-lite").openQuestions.map(\.kind) == [.additivityUnconfirmed])
        var confirmed = stacked
        confirmed.projection.additive = true
        #expect(try await projector.project(confirmed, engine: "vega-lite").openQuestions.isEmpty)
        confirmed.projection.additive = false
        await #expect(throws: ProjectionError.self) { try await projector.project(confirmed, engine: "vega-lite") }
    }

    // MARK: - Numbers

    @Test func ordinaryDecimalsPassAndLostDigitsAreReported() async throws {
        let long = try changed("125.1", "125.12345678901234567890")
        let error = await #expect(throws: ExactPayloadError.self) { try await projector.project(long, engine: "vega-lite") }
        #expect(error?.issues.map(\.path) == ["data[0].value"])
        #expect(try long.text().contains("125.12345678901234567890"))
        // The rule of the other entry points is unchanged.
        let input = try ExactProjectionInput(selector: ProfileSelector(grouped)!,
                                             data: #"[{"category":"A","segment":"x","value":0.1}]"#,
                                             context: #"{"unit":"u","categoryOrder":["A"],"segmentOrder":["x"]}"#)
        await #expect(throws: ExactPayloadError.self) { try await projector.project(input, engine: "vega-lite") }
    }

    // MARK: - Reading

    @Test(arguments: [
        (#""version": 1"#, #""version": 2"#, "version"),
        (#""version": 1,"#, "", "version"),
        (#""source": {"#, #""engine": "vega-lite", "source": {"#, "engine"),
        (#""kind": "measure""#, #""kind": "metric""#, "source.columns.sales.kind"),
        (#""unit": "Stück""#, #""units": "Stück""#, "source.columns.sales.units"),
        (#""rows": ["#, #""value": {}, "rows": ["#, "source.value"),
        (#""legend": false }"#, #""legend": false }, "color": "red""#, "color"),
        (#""keyed-measures/bar/grouped-column""#, #""grouped-column""#, "projection.type"),
        (#""theme": "midnight""#, #""theme": 3"#, "style.theme"),
    ])
    func whatDoesntBelongIsAnError(old: String, new: String, path: String) throws {
        #expect(findings { _ = try changed(old, new) }.map(\.path) == [path])
    }

    @Test func writingIsStable() throws {
        let document = try DiagramDocument(parsing: Self.sales)
        let text = try document.text()
        #expect(try DiagramDocument(parsing: text) == document)
        #expect(try DiagramDocument(parsing: text).text() == text)
    }

    /// The published schema accepts what the package writes.
    @Test func thePublishedSchemaAcceptsEveryExample() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("schema/diagram-document-1.schema.json")
        let schema = try JSONValue(data: Data(contentsOf: url))
        for specimen in projector.catalog.specimens {
            let value = try JSONValue(json: DiagramDocument(example: specimen, style: ["theme": "editorial"]).text())
            #expect(SchemaValidator.validate(value, against: schema).isEmpty, "\(specimen.id)")
        }
        let engine = try JSONValue(json: Self.sales.replacingOccurrences(of: #""version": 1"#, with: #""version": 1, "engine": "plot""#))
        #expect(!SchemaValidator.validate(engine, against: schema).isEmpty)
        #expect(SchemaValidator.validate(try JSONValue(json: Self.sales), against: schema).isEmpty)
        let prepared = Self.sales.replacingOccurrences(
            of: #""projection": {"#, with: #""prepare": {"version": 1, "steps": [{"pivot": {"groupBy": ["region"]}}]}, "projection": {"#)
        #expect(prepared != Self.sales)
        #expect(SchemaValidator.validate(try JSONValue(json: prepared), against: schema).isEmpty)
    }
}
