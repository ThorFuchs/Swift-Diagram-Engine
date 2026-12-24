// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramRuntime
import Diagrams
import Foundation
import JSON
import Testing
@testable import DiagramProjection

private let shared = Result { try Projector.bundled() }
private let grouped = ProfileSelector("keyed-measures/bar/grouped-column")!
private let stacked = ProfileSelector("keyed-measures/bar/stacked-absolute-column")!
private let pilots = [grouped, stacked]

/// The sales-by-channel fixtures: three cities, two disjoint channels,
/// additive counts, rows in a different order than the context declares.
enum SalesFixture {
    static func text(_ name: String) throws -> String {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: "json",
                                                 subdirectory: "Fixtures/sales-by-channel"))
        return try String(contentsOf: url, encoding: .utf8)
    }

    static func dataset(_ data: String = "data", context: String = "context",
                        additive: Bool? = true) throws -> Dataset {
        try Dataset(data: text(data), context: text(context), qualifications: DataQualifications(additive: additive))
    }

    static func parameters() throws -> JSON { try JSON.parse(text("parameters")) }
}

@Suite struct SelectionTests {
    let projector: Projector

    init() throws {
        projector = try shared.get()
    }

    func select(_ dataset: Dataset, support: RenderSupport = .none) -> (SelectionCandidate, SelectionCandidate) {
        let selection = projector.select(dataset, among: pilots, support: support)
        return (selection.candidate(grouped)!, selection.candidate(stacked)!)
    }

    // MARK: - Suitability

    @Test func completeAdditiveDataSuitsBothViews() throws {
        let (g, s) = select(try SalesFixture.dataset())
        #expect(g.suitability == .suitable && g.violations.isEmpty && g.missing.isEmpty, "\(g.violations) \(g.missing)")
        #expect(s.suitability == .suitable && s.violations.isEmpty && s.missing.isEmpty, "\(s.violations) \(s.missing)")
        #expect(g.coverage == .checked && s.coverage == .checked)
        #expect(g.purpose.contains("side by side") && s.purpose.contains("totals"))
    }

    @Test func unconfirmedAdditivityIsAskedForOnlyByTheStack() throws {
        let (g, s) = select(try SalesFixture.dataset(additive: nil))
        #expect(g.suitability == .suitable)
        #expect(s.suitability == .needsInformation)
        #expect(s.violations.isEmpty)
        #expect(s.missing.map(\.rule) == ["additivityUnconfirmed"])
        #expect(s.missing.first?.path == "qualifications.additive")
    }

    @Test func nonAdditiveValuesRuleOutTheStack() throws {
        let (g, s) = select(try SalesFixture.dataset(additive: false))
        #expect(g.suitability == .suitable)
        #expect(s.suitability == .unsuitable)
        #expect(s.violations.map(\.rule) == ["notAdditive"])
        #expect(s.violations.first?.suggestion.contains("grouped") == true)
    }

    @Test func duplicatePairNamesBothRowsAndPicksNoWinner() throws {
        let (g, s) = select(try SalesFixture.dataset("duplicate"))
        for candidate in [g, s] {
            #expect(candidate.suitability == .unsuitable)
            let finding = try #require(candidate.violations.first { $0.rule == "duplicatePair" })
            #expect(finding.path == "data[6]" && finding.related == ["data[0]"])
            #expect(finding.message.contains("Berlin / Direkt"))
            #expect(candidate.violations.count == 1, "\(candidate.violations)")
        }
    }

    @Test func gapIsNotAMeasuredZero() throws {
        let (g, s) = select(try SalesFixture.dataset("gap"))
        for candidate in [g, s] {
            #expect(candidate.suitability == .unsuitable)
            #expect(candidate.violations.map(\.rule) == ["missingPair"])
            #expect(candidate.violations.first?.message.contains("München / Partner") == true)
            #expect(candidate.violations.first?.suggestion.contains("0 if zero was measured") == true)
        }
        // The complete data holds München / Partner = 0 and reports nothing.
        let (complete, _) = select(try SalesFixture.dataset())
        #expect(complete.violations.isEmpty)
    }

    @Test func keyOutsideTheDomainOffersACorrection() throws {
        let (g, s) = select(try SalesFixture.dataset("unexpected"))
        for candidate in [g, s] {
            #expect(candidate.suitability == .unsuitable)
            let outside = try #require(candidate.violations.first { $0.rule == "outsideDomain" })
            #expect(outside.path == "data[0].category")
            #expect(outside.message.contains("Bonn") && outside.related == ["context.categoryOrder"])
            #expect(outside.suggestion.contains("context.categoryOrder"))
            // Bonn replaced Berlin / Direkt, which is now a gap.
            #expect(candidate.violations.contains { $0.rule == "missingPair" && $0.message.contains("Berlin / Direkt") })
        }
    }

    @Test func negativePartRulesOutOnlyTheAbsoluteStack() throws {
        let (g, s) = select(try SalesFixture.dataset("negative"))
        #expect(g.suitability == .suitable)
        #expect(s.suitability == .unsuitable)
        #expect(s.violations.contains { $0.rule == "schema" && $0.path == "data[0].value" })
        #expect(s.violations.contains { $0.rule == "negativeComponent" && $0.path == "data[0].value" })
    }

    @Test func nullValueIsAViolationAtItsPath() throws {
        let (g, s) = select(try SalesFixture.dataset("null"))
        for candidate in [g, s] {
            #expect(candidate.suitability == .unsuitable)
            let finding = try #require(candidate.violations.first { $0.path == "data[0].value" })
            #expect(finding.rule == "schema" && finding.suggestion.contains("not read as 0"))
        }
    }

    @Test func missingUnitIsAskedForNotGuessed() throws {
        let (g, s) = select(try SalesFixture.dataset(context: "no-unit"))
        for candidate in [g, s] {
            #expect(candidate.suitability == .needsInformation)
            #expect(candidate.missing.map(\.path) == ["context.unit"])
            #expect(candidate.violations.isEmpty)
        }
    }

    @Test func missingContextAsksForEveryDeclaration() throws {
        let dataset = try Dataset(data: SalesFixture.text("data"), qualifications: DataQualifications(additive: true))
        let (g, _) = select(dataset)
        #expect(g.suitability == .needsInformation)
        #expect(Set(g.missing.map(\.path)) == ["context.unit", "context.categoryOrder", "context.segmentOrder"])
    }

    @Test func numberThatWouldRoundMakesEveryCandidateUnsuitable() throws {
        let dataset = try SalesFixture.dataset("precision")
        let selection = projector.select(dataset, among: pilots)
        #expect(selection.inputFindings.map(\.path) == ["data[0].value"])
        #expect(selection.inputFindings.first?.message.contains("9007199254740993") == true)
        #expect(selection.candidates.allSatisfy { $0.suitability == .unsuitable })
        // A policy that allows rounding of data values clears the finding.
        var rounding = dataset
        rounding.precision = PrecisionPolicy(roundingAllowed: ["data["])
        #expect(projector.select(rounding, among: pilots).inputFindings.isEmpty)
    }

    @Test func canonicallyEquivalentKeysAreAnInputFinding() throws {
        let context = "{\"unit\": \"Stück\", \"categoryOrder\": [\"a\"], \"segmentOrder\": [\"b\"], \"caf\u{E9}\": 1, \"cafe\u{301}\": 2}"
        let dataset = try Dataset(data: #"[{"category": "a", "segment": "b", "value": 1}]"#, context: context)
        let selection = projector.select(dataset, among: [grouped])
        #expect(selection.inputFindings.map(\.rule) == ["precision"])
        #expect(selection.candidate(grouped)?.suitability == .unsuitable)
    }

    @Test func rowOrderDoesNotMatter() throws {
        let rows = try #require(try JSON.parse(SalesFixture.text("data")).arrayValue)
        let dataset = Dataset(data: .array(rows.reversed()), context: try JSON.parse(SalesFixture.text("context")),
                              qualifications: DataQualifications(additive: true))
        let (g, s) = select(dataset)
        #expect(g.suitability == .suitable && s.suitability == .suitable)
    }

    @Test func zeroTotalCategoryIsAllowedInTheStack() throws {
        let data = #"""
            [{"category": "A", "segment": "x", "value": 0}, {"category": "A", "segment": "y", "value": 0},
             {"category": "B", "segment": "x", "value": 3}, {"category": "B", "segment": "y", "value": 4}]
            """#
        let context = #"{"unit": "count", "categoryOrder": ["A", "B"], "segmentOrder": ["x", "y"]}"#
        let (_, s) = select(try Dataset(data: data, context: context, qualifications: DataQualifications(additive: true)))
        #expect(s.suitability == .suitable, "\(s.violations)")
    }

    @Test func declaredSegmentWithoutRowsIsReportedOnce() throws {
        let context = #"{"unit": "Stück", "categoryOrder": ["München", "Berlin", "Hamburg"], "segmentOrder": ["Partner", "Direkt", "Online"]}"#
        let (g, _) = select(try Dataset(data: SalesFixture.text("data"), context: context))
        #expect(g.violations.map(\.rule) == ["emptySegment"])
        #expect(g.violations.first?.message.contains("Online") == true)
    }

    @Test func oversizedGridIsReportedNotEnumerated() throws {
        let names = (0..<1001).map { "\"k\($0)\"" }.joined(separator: ", ")
        let context = #"{"unit": "count", "categoryOrder": [\#(names)], "segmentOrder": [\#(names)]}"#
        let (g, _) = select(try Dataset(data: #"[{"category": "k0", "segment": "k0", "value": 1}]"#, context: context))
        #expect(g.violations.map(\.rule) == ["gridTooLarge"])
    }

    @Test func rolesBindDifferentlyNamedFields() throws {
        let data = #"""
            [{"city": "Berlin", "channel": "Direkt", "units": 125}, {"city": "Berlin", "channel": "Partner", "units": 75},
             {"city": "Hamburg", "channel": "Direkt", "units": 80}, {"city": "Hamburg", "channel": "Partner", "units": 40},
             {"city": "München", "channel": "Direkt", "units": 90}, {"city": "München", "channel": "Partner", "units": 0}]
            """#
        var dataset = try Dataset(data: data, context: SalesFixture.text("context"),
                                  qualifications: DataQualifications(additive: true))
        #expect(select(dataset).0.suitability == .unsuitable, "unbound fields are not guessed")
        dataset.roles = ["category": "city", "segment": "channel", "value": "units"]
        let (g, s) = select(dataset)
        #expect(g.suitability == .suitable && s.suitability == .suitable, "\(g.violations)")
    }

    @Test func everySpecimenIsEvaluatedAndOnlyTypesWithRulesAreFullyChecked() throws {
        let selection = projector.select(try SalesFixture.dataset())
        #expect(selection.candidates.count == projector.catalog.specimens.count)
        // The two columns, the histogram, the colour and calendar types, graphs, maps, samples, cards, typefaces and prepared charts.
        let native = projector.catalog.specimens
            .filter { ["color-graphics", "temporal-graphics", "composition-graphics"].contains($0.implementation.engine) }.map(\.id)
        #expect(native.count == 25 + 29 + 23)
        let charts = projector.catalog.specimens.filter { $0.implementation.engine == "chart-graphics" }.map(\.id)
        #expect(charts.count == 28)
        // The first two typography contracts have constraints without a rule.
        let faces = RecipeBookTests.typographyRecipes.keys.filter { !["typography.geometry.glyph-anatomy", "typography.repertoire.glyph-grid"].contains($0) }
        #expect(faces.count == 23)
        let checked = selection.candidates.filter { $0.coverage == .checked }.map(\.specimen)
        #expect(Set(checked) == Set(native + charts + RecipeBookTests.graphRecipes.keys + RecipeBookTests.assessmentRecipes.keys + RecipeBookTests.mapRecipes.keys
            + RecipeBookTests.referenceRecipes.keys
            + RecipeBookTests.sampleRecipes.keys + faces + ["grouped-column", "prebinned-frequency", "stacked-absolute-column"]))
        // Suitable candidates come first.
        let ranks = selection.candidates.map { [.suitable: 0, .needsInformation: 1, .unsuitable: 2][$0.suitability]! }
        #expect(ranks == ranks.sorted())
    }

    // MARK: - Routes

    @Test func routesSeparateRecipesFromLocalRendering() throws {
        let (g, _) = select(try SalesFixture.dataset())
        #expect(g.routes.map(\.engine) == ["chart-graphics", "echarts", "plot", "vega-lite"])
        #expect(g.routes.allSatisfy { !$0.rendering.isRenderable }, "no runtime: source only")
        let support = RenderSupport([
            .vegaLite: .renderable(engineVersion: "test", outputs: [.pdf, .svg]),
            .echarts: .renderable(engineVersion: "test", outputs: [.pdf]),
        ])
        let (withSupport, _) = select(try SalesFixture.dataset(), support: support)
        #expect(withSupport.renderableRoutes().map(\.engine) == ["echarts", "vega-lite"])
        #expect(withSupport.renderableRoutes(delivering: .svg).map(\.engine) == ["vega-lite"])
        var removed = support
        removed.languages[.echarts] = .sourceOnly(reason: "removed for this test")
        let (withoutECharts, _) = select(try SalesFixture.dataset(), support: removed)
        #expect(withoutECharts.renderableRoutes(delivering: .pdf).map(\.engine) == ["vega-lite"])
        let plot = try #require(withSupport.routes.first { $0.engine == "plot" })
        #expect(plot.language == DiagramLanguage(id: "observable-plot"))
        guard case .sourceOnly(let reason) = plot.rendering else { Issue.record("plot rendered"); return }
        #expect(reason.contains("observable-plot"))
    }

    @Test func aProfileWithoutRecipeIsACandidateWithoutRoutes() throws {
        var trimmed = projector
        trimmed.recipes = RecipeBook(projector.recipes.recipes.filter { $0.specimen != "stacked-absolute-column" })
        let selection = trimmed.select(try SalesFixture.dataset(), among: pilots)
        let s = try #require(selection.candidate(stacked))
        #expect(s.suitability == .suitable && !s.hasRecipe)
    }

    // MARK: - Execution shares the rules

    @Test func projectionEnforcesTheSameRules() async throws {
        for (fixture, rule) in [("duplicate", "duplicatePair"), ("gap", "missingPair"), ("unexpected", "outsideDomain")] {
            do {
                _ = try await projector.project(try SalesFixture.dataset(fixture), as: grouped, engine: "vega-lite")
                Issue.record("\(fixture) projected")
            } catch ProjectionError.semanticViolations(let found) {
                #expect(found.contains { $0.kind.rawValue == rule }, "\(fixture): \(found)")
            }
        }
        do {
            _ = try await projector.project(try SalesFixture.dataset(additive: false), as: stacked, engine: "echarts")
            Issue.record("non-additive stack projected")
        } catch ProjectionError.semanticViolations(let found) {
            #expect(found.map(\.kind) == [.notAdditive])
        }
        do {
            _ = try await projector.project(try SalesFixture.dataset("precision"), as: grouped, engine: "vega-lite")
            Issue.record("rounded number projected")
        } catch let error as ExactPayloadError {
            #expect(error.issues.map(\.path) == ["data[0].value"])
        }
    }

    @Test func unconfirmedAdditivityProjectsWithAnOpenQuestion() async throws {
        let open = try await projector.project(try SalesFixture.dataset(additive: nil), as: stacked, engine: "echarts")
        #expect(open.openQuestions.map(\.kind) == [.additivityUnconfirmed])
        let confirmed = try await projector.project(try SalesFixture.dataset(), as: stacked, engine: "echarts")
        #expect(confirmed.openQuestions.isEmpty && confirmed.coverage == .checked)
    }

    @Test func parameterDefaultsAreTellable() async throws {
        let defaulted = try await projector.project(try SalesFixture.dataset(), as: grouped, engine: "vega-lite")
        #expect(defaulted.defaultedParameters == ["grid", "height", "showLegend", "width"])
        #expect(defaulted.request.chartSize == DiagramSize(width: 640, height: 360))
        let explicit = try await projector.project(try SalesFixture.dataset(), as: grouped, engine: "vega-lite",
                                                   parameters: SalesFixture.parameters())
        #expect(explicit.defaultedParameters.isEmpty)
        #expect(explicit.request.chartSize == DiagramSize(width: 760, height: 420))
        do {
            _ = try await projector.project(try SalesFixture.dataset(), as: grouped, engine: "vega-lite",
                                            parameters: JSON.parse(SalesFixture.text("bad-width")))
            Issue.record("width 0 projected")
        } catch ProjectionError.invalidPayload(let violations) {
            #expect(violations.map(\.path) == ["parameters.width"])
        }
    }

    // MARK: - One dataset, two views, three recipes, two themes

    /// Twelve native sources: values, declared order, stacking, zero and theme.
    @Test(arguments: ["echarts", "plot", "vega-lite"])
    func twelveSourcesKeepValuesAndOrder(engine: String) async throws {
        let dataset = try SalesFixture.dataset()
        let rows = try JSONValue(json: SalesFixture.text("data"))
        for selector in pilots {
            var sources: [JSONValue] = []
            for theme in ["editorial", "midnight"] {
                let projection = try await projector.project(dataset, as: selector, engine: engine,
                                                             parameters: SalesFixture.parameters(), theme: ["theme": theme])
                #expect(projection.request.appearance == (theme == "midnight" ? .dark : .light))
                let source = try JSONValue(json: projection.request.source)
                switch engine {
                case "echarts":
                    #expect(source["xAxis"]?["data"] == .array(["München", "Berlin", "Hamburg"].map(JSONValue.string)))
                    let series = try #require(source["series"]?.arrayValue)
                    #expect(series.map { $0["name"] } == [.string("Partner"), .string("Direkt")])
                    #expect(series.map { $0["data"] } == [.array([0, 75, 40].map(JSONValue.number)),
                                                         .array([90, 125, 80].map(JSONValue.number))],
                            "München / Partner stays a measured 0")
                    #expect(series.allSatisfy { ($0["stack"] != nil) == (selector == stacked) })
                case "vega-lite":
                    #expect(source["data"]?["values"] == rows)
                case "plot":
                    #expect(source["data"]?["rows"] == rows)
                default:
                    Issue.record("unexpected engine")
                }
                sources.append(source)
            }
            #expect(sources[0] != sources[1], "\(selector) \(engine): the theme changes the source")
        }
    }
}
