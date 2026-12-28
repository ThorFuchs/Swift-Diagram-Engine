// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Diagrams
import Foundation
import Testing
@testable import DiagramProjection

private let shared = Result { try Projector.bundled() }

/// Every bundled recipe, projected from its specimen's catalogue example,
/// and the decisions each recipe makes beyond copying the payload.
@Suite struct RecipeBookTests {
    let projector: Projector

    init() throws {
        projector = try shared.get()
    }

    static let recipes: [String: [String]] = [
        "grouped-column": ["echarts", "plot", "vega-lite"],
        "stacked-absolute-column": ["echarts", "plot", "vega-lite"],
        "vertical-category-column": ["echarts", "plot", "vega-lite"],
        "horizontal-ranked-bar": ["echarts", "plot", "vega-lite"],
        "numeric-multiseries-line": ["echarts", "plot", "vega-lite"],
        "zero-baseline-area": ["echarts", "plot", "vega-lite"],
        // Observable Plot has no arc mark.
        "radial-part-to-whole": ["echarts", "vega-lite"],
        "categorical-heatmap": ["echarts", "plot", "vega-lite"],
        "prebinned-frequency": ["echarts", "plot", "vega-lite"],
    ]

    /// Typography specimen requests, tested raw vs projected in TypographyGalleryTests.
    static let typographyRecipes: [String: [String]] = [
        "typography.comparison.face-grid": ["typography-graphics"],
        "typography.comparison.family-grid": ["typography-graphics"],
        "typography.comparison.superfamily": ["typography-graphics"],
        "typography.comparison.type-scale": ["typography-graphics"],
        "typography.comparison.waterfall": ["typography-graphics"],
        "typography.geometry.glyph-anatomy": ["typography-graphics"],
        "typography.geometry.kerning-pairs": ["typography-graphics"],
        "typography.geometry.outline-points": ["typography-graphics"],
        "typography.geometry.proportions": ["typography-graphics"],
        "typography.geometry.spacing": ["typography-graphics"],
        "typography.identity.alphabet": ["typography-graphics"],
        "typography.identity.font-card": ["typography-graphics"],
        "typography.identity.numerals": ["typography-graphics"],
        "typography.identity.pangram": ["typography-graphics"],
        "typography.repertoire.coverage-matrix": ["typography-graphics"],
        "typography.repertoire.emoji-atlas": ["typography-graphics"],
        "typography.repertoire.glyph-grid": ["typography-graphics"],
        "typography.repertoire.unicode-block": ["typography-graphics"],
        "typography.shaping.diacritics": ["typography-graphics"],
        "typography.shaping.feature-proof": ["typography-graphics"],
        "typography.shaping.ligatures": ["typography-graphics"],
        "typography.shaping.numeral-styles": ["typography-graphics"],
        "typography.variation.axis-matrix": ["typography-graphics"],
        "typography.variation.axis-strip": ["typography-graphics"],
        "typography.variation.named-instances": ["typography-graphics"],
    ]

    /// Colours, calendars and cards, drawn by native engines with their own layout.
    static let nativeRecipes: [String: [String]] = [
        "color-graphics": ["color-contrast-matrix", "color-gradient-bar", "color-gradient-samples", "color-hue-spectrum",
                           "color-hue-wheel", "color-palette", "color-proportion-strip", "color-role-board", "color-swatch",
                           "color-table", "color-theme-matrix", "color-tone-scale", "color-vision-preview", "direct-color-grid",
                           "image-palette"],
        "temporal-graphics": ["astronomy.annual-track-matrix", "astronomy.month-event-agenda",
                              "calendar.agenda-list", "calendar.continuous-week-grid", "calendar.day-agenda",
                              "calendar.day-card", "calendar.day-folio", "calendar.day-hour-grid",
                              "calendar.half-year", "calendar.layered-year-wheel", "calendar.month-folio",
                              "calendar.month-grid", "calendar.month-list", "calendar.multi-day-agenda",
                              "calendar.multi-month", "calendar.multi-year", "calendar.period-grid",
                              "calendar.period-panels", "calendar.period-strip", "calendar.quarter",
                              "calendar.radial-week", "calendar.radial-year", "calendar.week-grid",
                              "calendar.week-hour-matrix", "calendar.week-strip", "calendar.week-timetable",
                              "calendar.year", "calendar.year-day-matrix", "calendar.year-week-grid", "clock.analog",
                              "clock.day-cycle", "clock.digital", "clock.world"],
        "composition-graphics": ["composition.before-after", "composition.callout-card", "composition.card-collection",
                                 "composition.checklist-card", "composition.comparison-card", "composition.dashboard-board",
                                 "composition.definition-card", "composition.delta-card", "composition.executive-summary",
                                 "composition.explanatory-figure", "composition.fact-board", "composition.fact-sheet",
                                 "composition.figure-card", "composition.figure-grid", "composition.freeform",
                                 "composition.key-value-card", "composition.metric-grid", "composition.metric-strip",
                                 "composition.multi-panel-figure", "composition.profile-sheet", "composition.progress-card",
                                 "composition.quotation-card", "composition.range-card", "composition.scalar-card",
                                 "composition.scorecard", "composition.side-by-side", "composition.small-multiples",
                                 "composition.status-card", "composition.trend-card"],
    ]

    /// Order and structure, written in the diagram languages.
    static let graphRecipes: [String: [String]] = [
        "agent-workflow": ["mermaid"],
        "block-layout": ["mermaid"],
        "c4-container": ["mermaid"],
        "c4-deployment": ["mermaid"],
        "c4-system-context": ["mermaid"],
        "circular-network": ["graphviz"],
        "clustered-network": ["graphviz", "mermaid"],
        "commit-history": ["mermaid"],
        "component-interface": ["plantuml"],
        "equal-points": ["composition-graphics"],
        "strategy-house": ["composition-graphics"],
        "argument-steps": ["composition-graphics"],
        "level-pyramid": ["composition-graphics"],
        "core-rings": ["composition-graphics"],
        "four-fields": ["composition-graphics"],
        "grouped-points": ["composition-graphics"],
        "pros-and-cons": ["composition-graphics"],
        "hub-and-spokes": ["composition-graphics"],
        "described-cycle": ["composition-graphics"],
        "people-cards": ["composition-graphics"],
        "described-milestones": ["composition-graphics"],
        "quotes": ["composition-graphics"],
        "organization-chart": ["composition-graphics"],
        "nested-blocks": ["composition-graphics"],
        "composition.message-figure": ["composition-graphics"],
        "statement-matrix": ["composition-graphics"],
        "shifts": ["composition-graphics"],
        "lane-roadmap": ["composition-graphics"],
        "portfolio-map": ["composition-graphics"],
        "linked-statements": ["composition-graphics"],
        "reasons-and-conclusion": ["composition-graphics"],
        "choice-grid": ["composition-graphics"],
        "driver-tree": ["composition-graphics"],
        "question-tree": ["composition-graphics"],
        "steps-and-support": ["composition-graphics"],
        "control-flow": ["graphviz", "mermaid"],
        "cynefin-context-framework": ["mermaid"],
        "deployment-topology": ["plantuml"],
        "enterprise-architecture": ["plantuml"],
        "entity-relationship": ["graphviz", "mermaid", "plantuml"],
        "entity-relationship-chen": ["plantuml"],
        "force-network": ["graphviz"],
        "gantt-task-schedule": ["composition-graphics", "mermaid", "plantuml"],
        "ishikawa-cause-effect": ["mermaid"],
        "kanban-workflow": ["composition-graphics", "mermaid"],
        "linked-data-structure": ["graphviz"],
        "mindmap": ["mermaid", "plantuml"],
        "network-topology": ["plantuml"],
        "object-instance": ["plantuml"],
        "ordered-event-timeline": ["mermaid"],
        "packed-containment": ["graphviz"],
        "packet-layout": ["mermaid", "plantuml"],
        "radial-network": ["graphviz"],
        "radial-node-tree": ["graphviz"],
        "rank-constrained-event-timeline": ["graphviz"],
        "rank-constrained-network": ["graphviz"],
        "record-port-network": ["graphviz"],
        "requirement-traceability": ["mermaid"],
        "sequence-interaction": ["mermaid", "plantuml"],
        "state-timing-traces": ["chart-graphics", "plantuml"],
        "state-transition": ["graphviz", "mermaid", "plantuml"],
        "swimlane-process": ["mermaid"],
        "tournament-bracket": ["graphviz"],
        "uml-class": ["mermaid", "plantuml"],
        "use-case": ["mermaid", "plantuml"],
        "user-journey": ["composition-graphics", "mermaid"],
        "venn-membership-regions": ["mermaid"],
        "wardley-map": ["mermaid"],
        "work-breakdown": ["plantuml"],
        "architecture-topology": ["mermaid"],
        "event-model": ["mermaid"],
        "process-chain": ["graphviz", "mermaid"],
        "railroad-grammar": ["mermaid"],
        "railroad-regex": ["plantuml"],
        "structured-data-inspection": ["plantuml"],
        "styled-network": ["graphviz"],
        "typed-component-network": ["plantuml"],
        "venn-weighted-overlap": ["mermaid"],
    ]

    /// Maps, drawn by Observable Plot; Cartography adds coasts and borders.
    /// Maps of Natural Earth's shapes; only a few parameters are the same.
    static let referenceRecipes: [String: [String]] = [
        "geographic-centered-distance-map": ["cartography", "plot"],
        "geographic-graticule-map": ["cartography", "plot"],
        "geographic-land-outline": ["cartography"],
        "geographic-locator-inset": ["cartography"],
        "geographic-locator-map": ["cartography"],
        "geographic-place-outline": ["cartography"],
        "hydrographic-reference-map": ["cartography"],
        "layered-reference-map": ["cartography"],
        "physical-reference-map": ["cartography"],
        "political-reference-map": ["cartography"],
    ]

    static let mapRecipes: [String: [String]] = [
        "bivariate-region-choropleth": ["cartography", "plot"],
        "geographic-bounding-boxes": ["cartography", "plot"],
        "geographic-density-contours": ["cartography", "plot"],
        "geographic-flow-map": ["plot"],
        "geographic-grid-contours": ["cartography", "plot"],
        "geographic-grid-raster": ["cartography", "plot"],
        "geographic-hexbin": ["cartography", "plot"],
        "geographic-point-map": ["cartography", "plot"],
        "geographic-route-line": ["cartography", "plot"],
        "geographic-spike-map": ["cartography", "plot"],
        "geographic-valued-route": ["cartography", "plot"],
        "geographic-vector-arrows": ["cartography", "plot"],
        "projected-voronoi-map": ["cartography", "plot"],
        "proportional-symbol-map": ["cartography", "plot"],
        "region-choropleth": ["cartography", "plot"],
    ]

    /// Observations, samples, sets, flows, gauges, tables and plans.
    static let sampleRecipes: [String: [String]] = [
        "beeswarm": ["plot"],
        "image-beeswarm": ["plot"],
        "image-scatter": ["plot"],
        "bivariate-density-contours": ["plot"],
        "delaunay-neighborhood": ["plot"],
        "folded-horizon-series": ["plot"],
        "grouped-hexbin": ["plot"],
        "hexbin-count": ["plot"],
        "hexbin-size": ["plot"],
        "hypothetical-outcome-swarm": ["plot"],
        "planar-voronoi": ["plot"],
        "raincloud-distribution": ["plot"],
        "scatterplot-matrix": ["plot"],
        "frequency-sequence-logo": ["plot"],
        "prepared-parallel-sets": ["plot"],
        "upset-intersections": ["plot"],
        "prepared-sankey": ["echarts"],
        "regression-interval-scatter": ["plot"],
        "sampled-contours": ["plot"],
        "stem-and-leaf": ["plot"],
        "stratified-regression": ["plot"],
        "weighted-density-contours": ["plot"],
        "streamgraph": ["plot"],
        "bounded-value-gauge": ["echarts"],
        "chord-flow": ["echarts"],
        "concentric-progress-rings": ["echarts"],
        "consistent-hash-ring": ["echarts"],
        "hierarchical-index-table": ["composition-graphics", "plot"],
        "liquid-fill-gauge": ["antv-g2"],
        "planar-region-map": ["plot"],
        "proportional-tile-composition": ["echarts"],
        "radial-hierarchy": ["echarts"],
        "regression-with-marginals": ["plot"],
        "typed-data-table": ["composition-graphics", "plot"],
        "weighted-packed-containment": ["plot"],
        "weighted-schematic-routes": ["plot"],
    ]

    /// Ratings, responsibilities, cycles, sensitivities, and events and measures over time.
    static let assessmentRecipes: [String: [String]] = [
        "criteria-rating-matrix": ["echarts"],
        "dated-event-timeline": ["plot"],
        "period-column-with-line": ["vega-lite"],
        "process-cycle": ["echarts"],
        "responsibility-assignment-matrix": ["echarts"],
        "sensitivity-tornado": ["vega-lite"],
    ]

    static var cases: [(String, String)] {
        recipes.sorted { $0.key < $1.key }.flatMap { specimen, engines in engines.map { (specimen, $0) } }
    }

    func input(_ specimen: String, theme: String = "editorial", parameters: [String: JSONValue] = [:],
               data: JSONValue? = nil, context: JSONValue? = nil) throws -> ProjectionInput {
        let entry = try #require(projector.catalog.specimen(specimen))
        var merged = entry.example.parameters?.objectValue ?? [:]
        merged.merge(parameters) { $1 }
        return ProjectionInput(selector: entry.selector, data: data ?? entry.example.data,
                               context: context ?? entry.example.context, parameters: .object(merged),
                               theme: ["theme": theme])
    }

    func project(_ specimen: String, _ engine: String, theme: String = "editorial", parameters: [String: JSONValue] = [:],
                 data: JSONValue? = nil, context: JSONValue? = nil) async throws -> (Projection, JSONValue) {
        let projection = try await projector.project(
            input(specimen, theme: theme, parameters: parameters, data: data, context: context), engine: engine)
        return (projection, try JSONValue(json: projection.request.source))
    }

    /// Horizontal bars swap the axes and nothing else; the first category is on top.
    @Test func groupedBarsRunHorizontally() async throws {
        let across: [String: JSONValue] = ["orientation": .string("horizontal")]
        let vega = [try await project("grouped-column", "vega-lite").1["encoding"], try await project("grouped-column", "vega-lite", parameters: across).1["encoding"]]
        #expect(vega[0]?["y"] == vega[1]?["x"] && vega[0]?["xOffset"] == vega[1]?["yOffset"])
        #expect(vega[1]?["y"]?["field"]?.stringValue == "category" && vega[1]?["xOffset"] == nil)
        let plot = [try await project("grouped-column", "plot").1, try await project("grouped-column", "plot", parameters: across).1]
        #expect(plot[0]["y"] == plot[1]["x"] && plot[0]["x"] == plot[1]["y"] && plot[0]["fx"]?["domain"] == plot[1]["fy"]?["domain"])
        #expect(plot[1]["marks"]?.arrayValue?.compactMap { $0["mark"]?.stringValue } == ["barX", "ruleX"])
        let echarts = [try await project("grouped-column", "echarts").1, try await project("grouped-column", "echarts", parameters: across).1]
        #expect(echarts[0]["series"] == echarts[1]["series"] && echarts[0]["xAxis"]?["data"] == echarts[1]["yAxis"]?["data"])
        #expect(echarts[1]["yAxis"]?["inverse"]?.boolValue == true && echarts[1]["xAxis"]?["type"]?.stringValue == "value")
    }

    @Test func theBookIsReadFromTheRecipesFolder() throws {
        let book = try RecipeBook.bundled()
        var expected = Self.recipes.merging(Self.typographyRecipes) { $1 }.merging(Self.graphRecipes) { $1 }.merging(Self.mapRecipes) { $1 }.merging(Self.referenceRecipes) { $1 }.merging(Self.sampleRecipes) { $1 }.merging(Self.assessmentRecipes) { $1 }
        for (engine, specimens) in Self.nativeRecipes {
            for specimen in specimens { expected[specimen] = [engine] }
        }
        #expect(Dictionary(grouping: book.recipes, by: \.specimen).mapValues { $0.map(\.engine).sorted() } == expected)
        for recipe in book.recipes {
            #expect(projector.catalog.specimen(recipe.specimen) != nil, "\(recipe.specimen) is a catalogue specimen")
            #expect(projector.catalog.engines.contains { $0.id == recipe.engine && $0.language != nil }, "\(recipe.engine)")
        }
    }

    /// The catalogue example of each recipe's specimen projects onto one JSON
    /// document at the requested size, with its labels, palette and background.
    @Test(arguments: cases, ["editorial", "midnight"])
    func projectsTheCatalogueExample(recipe: (String, String), theme: String) async throws {
        let (specimen, engine) = recipe
        let (projection, document) = try await project(specimen, engine, theme: theme)
        let source = projection.request.source
        #expect(document.objectValue != nil, "\(specimen) \(engine)")
        #expect(projection.request.chartSize == DiagramSize(width: 640, height: 360))
        #expect(projection.request.appearance == (theme == "midnight" ? .dark : .light))
        #expect(source.contains(projection.style.palette[0]), "\(specimen) \(engine) \(theme): palette")
        #expect(source.contains(projection.style.background), "\(specimen) \(engine) \(theme): background")
        let example = try #require(projector.catalog.specimen(specimen)).example
        for row in example.data.arrayValue ?? [] {
            for case .string(let label) in row.objectValue?.values.map({ $0 }) ?? [] {
                #expect(source.contains(JSONFilter.quote(label)), "\(specimen) \(engine): \(label)")
            }
        }
    }

    // MARK: - Typography

    /// The typography recipes write the strict specimen request: the profile,
    /// the data and the properties exactly as given. The theme gives
    /// only the document style of the sheet: the source is the same.
    @Test(arguments: typographyRecipes.keys.sorted())
    func typographyProjectionIsTheSameInEveryTheme(specimen: String) async throws {
        let entry = try #require(projector.catalog.specimen(specimen))
        let themes = projector.resolver.modifiers["theme"] ?? []
        #expect(themes.count >= 2)
        var sources: Set<String> = []
        for theme in themes {
            let (projection, document) = try await project(specimen, "typography-graphics", theme: theme)
            #expect(projection.request.language == DiagramLanguage(id: "typography"))
            #expect(projection.request.style == DiagramStyle(roles: projection.style), "\(theme): the document style")
            #expect(projection.request.chartSize == nil)
            #expect(document == .object(["profile": .string(specimen), "data": entry.example.data,
                                         "properties": entry.example.parameters ?? .object([:])]))
            #expect(projection.parameters == entry.example.parameters, "no defaults filled in")
            sources.insert(projection.request.source)
        }
        #expect(sources.count == 1, "one source in every theme")
    }

    // MARK: - Colours and calendars

    /// The theme never reaches a colour: one source, and only the sheet has the style.
    @Test(arguments: nativeRecipes["color-graphics"]!)
    func coloursAreTheSameInEveryTheme(specimen: String) async throws {
        let (light, document) = try await project(specimen, "color-graphics")
        let (dark, _) = try await project(specimen, "color-graphics", theme: "midnight")
        #expect(light.request.source == dark.request.source)
        #expect(light.request.style == DiagramStyle(roles: light.style) && dark.request.style == DiagramStyle(roles: dark.style))
        #expect(document["request"]?["profile"]?.stringValue == specimen)
        #expect(document["request"]?["frame"]?["width"] == light.parameters["width"])
        #expect(light.coverage == .checked)
    }

    /// Calendars draw a theme of their own by its name: the rounded ones, since that is the default look.
    @Test(arguments: nativeRecipes["temporal-graphics"]!)
    func calendarsTakeTheThemeByName(specimen: String) async throws {
        for theme in ["editorial", "midnight"] {
            let (projection, document) = try await project(specimen, "temporal-graphics", theme: theme)
            #expect(document["theme"]?.stringValue == (theme == "midnight" ? "rounded-midnight" : "rounded"))
            #expect(document["profile"]?.stringValue == specimen)
            #expect(document["period"] == projector.catalog.specimen(specimen)?.example.context?["period"])
            #expect(projection.request.appearance == (theme == "midnight" ? .dark : .light))
            #expect(projection.request.chartSize == nil, "the calendar knows its size")
            #expect(projection.coverage == .checked)
        }
    }

    @Test func calendarRowsBecomeOneKindOfContent() async throws {
        func source(_ rows: String, _ specimen: String = "calendar.week-grid") async throws -> JSONValue {
            try await project(specimen, "temporal-graphics", data: JSONValue(json: rows),
                              context: JSONValue(json: #"{"period": "2026-W51"}"#)).1
        }
        let highlight = try await source(#"[{"date": "2026-12-14"}, {"date": "2026-12-15", "end": "2026-12-17"}]"#)
        #expect(highlight["highlight"] == (try JSONValue(json: #"{"days": ["2026-12-14"], "ranges": [["2026-12-15", "2026-12-17"]]}"#)))
        let text = try await source(#"[{"date": "2026-12-14", "text": "A \"b\""}, {"date": "2026-12-15", "text": "C"}, {"date": "2026-12-14", "text": "D"}]"#)
        #expect(text["content"] == (try JSONValue(json: #"{"2026-12-14": ["A \"b\"", "D"], "2026-12-15": ["C"]}"#)))
        #expect(text["highlight"] == nil)
        #expect(text["annotations"] == nil)
        let empty = try await source("[]")
        for member in ["highlight", "annotations", "content"] { #expect(empty[member] == nil, "\(member)") }
    }

    @Test func hoursAndEntriesFollowTheirPeriod() async throws {
        func source(_ specimen: String, _ rows: String, _ context: String) async throws -> JSONValue {
            try await project(specimen, "temporal-graphics", data: JSONValue(json: rows), context: JSONValue(json: context)).1
        }
        let hours = try await source("calendar.day-hour-grid", #"[{"hour": 9, "end": 11}, {"hour": 0}]"#, #"{"period": "nominal"}"#)
        #expect(hours["highlight"] == (try JSONValue(json: #"{"hours": ["00"], "ranges": [["09", "11"]]}"#)))
        let week = try await source("calendar.week-hour-matrix", #"[{"weekday": "friday", "hour": 0, "mark": "warm"}, {"weekday": "monday", "hour": 13, "mark": "accent"}, {"weekday": "friday", "hour": 0, "mark": "accent"}]"#, #"{"period": "nominal"}"#)
        #expect(week["annotations"] == (try JSONValue(json: #"{"friday 00": ["warm", "accent"], "monday 13": ["accent"]}"#)))
        for (period, unit) in [("2026-12-16", "days"), ("2026-W51", "units"), ("2026", "units")] {
            let strip = try await source("calendar.period-strip", #"[{"unit": "\#(period)"}]"#, #"{"period": "\#(period)"}"#)
            #expect(strip["highlight"]?[unit] == .array([.string(period)]), "\(period)")
        }
        // In a list of one day the entries name none.
        let entry = #"[{"date": "2026-12-16", "title": "A"}]"#
        let one = try await source("calendar.agenda-list", entry, #"{"period": "2026-12-16"}"#)
        #expect(one["entries"] == (try JSONValue(json: #"[{"title": "A"}]"#)))
        let more = try await source("calendar.agenda-list", entry, #"{"period": {"first": "2026-12-16", "last": "2026-12-17"}}"#)
        #expect(more["entries"] == (try JSONValue(json: #"[{"day": "2026-12-16", "title": "A"}]"#)))
        let marks = try await source("clock.day-cycle", #"[{"start": "06:12", "label": "Sunrise"}]"#, "{}")
        #expect(marks["marks"] == (try JSONValue(json: #"[{"time": "06:12", "label": "Sunrise"}]"#)) && marks["spans"] == nil)
    }

    @Test func coloursKeepEveryBit() {
        let expected: [Double] = [31, 82, 135].map { $0 / 255 }
        #expect(ColorFilter.components("#1F5287") == expected)
        for text in ["#fff", "1F52870", "#GG0000"] { #expect(ColorFilter.components(text) == nil, "\(text)") }
    }

    @Test func whatTheWeightsLeaveIsStated() async throws {
        let rows = try JSONValue(json: ##"[{"name": "A", "color": "#112233", "weight": 0.1}, {"name": "B", "color": "#AA2233", "weight": 0.2}]"##)
        for (whole, rest) in [(0.3, 0.0), (1, 0.7)] {
            let (_, document) = try await project("color-proportion-strip", "color-graphics", data: rows,
                                                  context: .object(["whole": .number(whole), "basis": .string("Test")]))
            #expect(document["request"]?["input"]?["residual"]?.numberValue == rest)
        }
    }

    @Test func aMissingColourStaysAGap() async throws {
        let (_, grid) = try await project("direct-color-grid", "color-graphics")
        #expect(grid["request"]?["input"]?["cells"]?.arrayValue?.last?.arrayValue?.last == .null)
        #expect(grid["context"]?["swatches"]?.arrayValue?.count == 5)
    }

    // MARK: - Ordering

    static let tied: JSONValue = .array([
        .object(["category": .string("Research"), "value": .number(18)]),
        .object(["category": .string("Design"), "value": .number(34)]),
        .object(["category": .string("Delivery"), "value": .number(18)]),
        .object(["category": .string("Ops"), "value": .number(-2)]),
    ])
    static let tiedContext: JSONValue = .object([
        "unit": .string("count"),
        "categoryOrder": .array(["Delivery", "Ops", "Research", "Design"].map(JSONValue.string)),
    ])

    func order(_ specimen: String, _ engine: String, _ order: String) async throws -> [JSONValue]? {
        let (_, document) = try await project(specimen, engine, parameters: ["order": .string(order)],
                                              data: Self.tied, context: Self.tiedContext)
        let vertical = specimen == "vertical-category-column"
        switch engine {
        case "vega-lite": return document["layer"]?.arrayValue?.first?["encoding"]?[vertical ? "x" : "y"]?["sort"]?.arrayValue
        case "echarts": return document[vertical ? "xAxis" : "yAxis"]?["data"]?.arrayValue
        default: return document[vertical ? "x" : "y"]?["domain"]?.arrayValue
        }
    }

    /// Ranked bars follow the value; equal values keep the declared order.
    @Test(arguments: ["vertical-category-column", "horizontal-ranked-bar"], ["vega-lite", "echarts", "plot"])
    func barsRankWithDeclaredTies(specimen: String, engine: String) async throws {
        let names = { (list: [String]) in list.map(JSONValue.string) }
        #expect(try await order(specimen, engine, "descending") == names(["Design", "Delivery", "Research", "Ops"]))
        #expect(try await order(specimen, engine, "ascending") == names(["Ops", "Delivery", "Research", "Design"]))
        if specimen == "vertical-category-column" {
            #expect(try await order(specimen, engine, "input") == names(["Delivery", "Ops", "Research", "Design"]))
        }
    }

    @Test func echartsValuesFollowTheRankedAxis() async throws {
        let (_, option) = try await project("horizontal-ranked-bar", "echarts", data: Self.tied, context: Self.tiedContext)
        #expect(option["series"]?.arrayValue?.first?["data"] == .array([34, 18, 18, -2].map(JSONValue.number)))
        #expect(option["yAxis"]?["inverse"] == .bool(true), "first rank on top")
    }

    @Test func zeroRuleIsOptional() async throws {
        let (_, off) = try await project("vertical-category-column", "plot", parameters: ["showZeroRule": .bool(false)])
        #expect(off["marks"]?.arrayValue?.count == 1)
        let (_, on) = try await project("vertical-category-column", "vega-lite")
        #expect(on["layer"]?.arrayValue?.count == 2)
    }

    /// Stacks run in declared segment order, whatever the row order.
    @Test func stacksFollowTheSegmentOrder() async throws {
        let (_, vega) = try await project("stacked-absolute-column", "vega-lite", data: GroupedColumns.data, context: GroupedColumns.context)
        #expect(vega["transform"]?.arrayValue?.first?["calculate"] == .string(#"indexof(["Direct","Partner"], datum.segment)"#))
        #expect(vega["encoding"]?["order"]?["field"] == .string("segmentRank"))
        let (_, option) = try await project("stacked-absolute-column", "echarts", data: GroupedColumns.data, context: GroupedColumns.context)
        let series = try #require(option["series"]?.arrayValue)
        #expect(series.map { $0["stack"] } == [.string("total"), .string("total")])
        #expect(series.map { $0["data"] } == [.array([.number(14), .number(11)]), .array([.number(9), .number(17)])])
        let (_, plot) = try await project("stacked-absolute-column", "plot", data: GroupedColumns.data, context: GroupedColumns.context)
        #expect(plot["marks"]?.arrayValue?.first?["options"]?["order"] == .array([.string("Direct"), .string("Partner")]))
        #expect(plot["height"] == .number(322), "one legend row taken off")
    }

    // MARK: - Series

    @Test func linesRunInXOrder() async throws {
        let shuffled: JSONValue = .array([
            .object(["series": .string("B"), "x": .number(3), "y": .number(1)]),
            .object(["series": .string("A"), "x": .number(2), "y": .number(5)]),
            .object(["series": .string("B"), "x": .number(1), "y": .number(2)]),
            .object(["series": .string("A"), "x": .number(1), "y": .number(4)]),
        ])
        let context: JSONValue = .object(["seriesOrder": .array([.string("B"), .string("A")]),
                                          "xUnit": .string("day"), "yUnit": .string("count")])
        let (_, option) = try await project("numeric-multiseries-line", "echarts", data: shuffled, context: context)
        let series = try #require(option["series"]?.arrayValue)
        #expect(series.map { $0["name"] } == [.string("B"), .string("A")])
        #expect(series[0]["data"] == .array([.array([1, 2].map(JSONValue.number)), .array([3, 1].map(JSONValue.number))]))
        let (_, plot) = try await project("numeric-multiseries-line", "plot", data: shuffled, context: context)
        #expect(plot["data"]?["rows"]?.arrayValue?.map { $0["x"] } == [1, 1, 2, 3].map(JSONValue.number))
        #expect(plot["color"]?["domain"] == .array([.string("B"), .string("A")]))
    }

    @Test(arguments: ["linear", "step"])
    func areaCurve(curve: String) async throws {
        let parameters: [String: JSONValue] = ["curve": .string(curve)]
        let (_, vega) = try await project("zero-baseline-area", "vega-lite", parameters: parameters)
        #expect(vega["mark"]?["interpolate"] == .string(curve))
        let (_, option) = try await project("zero-baseline-area", "echarts", parameters: parameters)
        #expect(option["series"]?.arrayValue?.first?["step"] == (curve == "step" ? .string("middle") : .bool(false)))
        let (_, plot) = try await project("zero-baseline-area", "plot", parameters: parameters)
        #expect(plot["marks"]?.arrayValue?.first?["options"]?["curve"] == .string(curve))
        #expect(plot["height"] == .number(360), "no legend")
    }

    // MARK: - Histogram

    static func bins(_ counts: [Int], from start: Int = 0, width: Int = 10) -> JSONValue {
        .array(counts.enumerated().map { index, count in
            .object(["lower": .number(Double(start + index * width)), "upper": .number(Double(start + (index + 1) * width)),
                     "count": .number(Double(count))])
        })
    }

    /// Every supplied bin arrives with its edges and its count, in order, and
    /// no renderer is asked to bin or count.
    @Test func histogramKeepsTheSuppliedBins() async throws {
        let data = Self.bins([4, 0, 12, 7], from: -20)
        let counts = [4, 0, 12, 7].map(JSONValue.number)
        let ends = [-20, 20].map(JSONValue.number)

        let (projection, vega) = try await project("prebinned-frequency", "vega-lite", data: data)
        #expect(projection.coverage == .checked)
        let encoding = vega["layer"]?.arrayValue?.first?["encoding"]
        #expect(vega["data"]?["values"] == data)
        #expect(encoding?["x"]?["bin"] == .object(["binned": .bool(true)]), "already binned")
        #expect(encoding?["x"]?["scale"]?["domain"] == .array(ends))
        #expect(encoding?["x"]?["title"] == .string("ms"))
        #expect(encoding?["y"]?["aggregate"] == nil)

        let (_, option) = try await project("prebinned-frequency", "echarts", data: data)
        let axes = try #require(option["xAxis"]?.arrayValue)
        #expect([axes[0]["min"], axes[0]["max"]] == ends)
        #expect(axes[1]["data"] == .array([-20, -10, 0, 10].map(JSONValue.number)))
        #expect(option["series"]?.arrayValue?.first?["data"] == .array(counts))
        #expect(option["series"]?.arrayValue?.first?["barCategoryGap"] == .string("0%"))

        let (_, plot) = try await project("prebinned-frequency", "plot", data: data)
        #expect(plot["data"]?["rows"] == data)
        #expect(plot["x"]?["domain"] == .array(ends))
        #expect(plot["marks"]?.arrayValue?.first?["mark"] == .string("rectY"))
        #expect(plot["marks"]?.arrayValue?.first?["transform"] == nil)
    }

    /// Ticks stand on edges only, at most eleven, the first and last included.
    @Test(arguments: [(1, [0, 10]), (5, [0, 10, 20, 30, 40, 50]), (10, Array(stride(from: 0, through: 100, by: 10))),
                      (11, [0, 20, 40, 60, 80, 110]), (100, Array(stride(from: 0, through: 1000, by: 100)))])
    func histogramTicksStandOnEdges(bins: Int, expected: [Int]) async throws {
        let data = Self.bins(Array(repeating: 6, count: bins))
        let edges = JSONValue.array(expected.map { .number(Double($0)) })
        let gap = JSONValue.number(bins <= 60 ? 1 : 0)
        let (_, vega) = try await project("prebinned-frequency", "vega-lite", data: data)
        #expect(vega["layer"]?.arrayValue?.first?["encoding"]?["x"]?["axis"]?["values"] == edges)
        #expect(vega["layer"]?.arrayValue?.first?["mark"]?["binSpacing"] == gap)
        let (_, option) = try await project("prebinned-frequency", "echarts", data: data)
        #expect(option["xAxis"]?.arrayValue?.first?["axisLabel"]?["customValues"] == edges)
        #expect(option["xAxis"]?.arrayValue?.first?["axisTick"]?["customValues"] == edges)
        let (_, plot) = try await project("prebinned-frequency", "plot", data: data)
        #expect(plot["x"]?["ticks"] == edges)
        #expect(plot["marks"]?.arrayValue?.first?["options"]?["insetLeft"] == gap)
    }

    /// There is no half record, so there is no tick at 0.5.
    @Test func histogramCountsInWholeNumbers() async throws {
        let few = try await project("prebinned-frequency", "plot", data: Self.bins([1, 0, 2])).1
        #expect(few["y"]?["ticks"] == .array([0, 1, 2].map(JSONValue.number)))
        let empty = try await project("prebinned-frequency", "plot", data: Self.bins([0, 0])).1
        #expect(empty["y"]?["ticks"] == .array([.number(0)]))
        let many = try await project("prebinned-frequency", "plot", data: Self.bins([5, 90])).1
        #expect(many["y"]?["ticks"] == nil)
    }

    @Test func histogramRefusesUnequalBins() async throws {
        let data = try JSONValue(json: #"[{"lower": 0, "upper": 10, "count": 3}, {"lower": 10, "upper": 30, "count": 9}]"#)
        await #expect(throws: (any Error).self) { try await project("prebinned-frequency", "plot", data: data) }
    }

    // MARK: - Composition and grids

    @Test func ringKeepsInputOrderAndInnerRadius() async throws {
        let shares: JSONValue = .array([("Support", 24), ("Build", 46), ("Research", 30)].map { .object(["category": .string($0.0), "value": .number(Double($0.1))]) })
        let (_, option) = try await project("radial-part-to-whole", "echarts", parameters: ["innerRadius": .number(0.5)], data: shares)
        let pie = try #require(option["series"]?.arrayValue?.first)
        let radius = try #require(pie["radius"]?.arrayValue?.compactMap { $0.stringValue })
        #expect(radius.map { Double($0.dropLast()) } == [35, 70] && radius.allSatisfy { $0.hasSuffix("%") }, "\(radius)")
        #expect(pie["data"]?.arrayValue?.map { $0["name"] } == ["Support", "Build", "Research"].map(JSONValue.string))
        let (_, vega) = try await project("radial-part-to-whole", "vega-lite", parameters: ["innerRadius": .number(0)], data: shares)
        // The rounded look draws the sectors twice: in their colours, and in a white that fades.
        let layers = try #require(vega["layer"]?.arrayValue)
        #expect(layers.count == 2)
        #expect(layers.allSatisfy { $0["mark"]?["innerRadius"]?["expr"] == .string("0 * min(width, height) / 2") })
        #expect(vega["encoding"]?["color"]?["scale"]?["domain"] == .array(["Support", "Build", "Research"].map(JSONValue.string)))
    }

    @Test func heatmapKeepsFirstAppearanceOrder() async throws {
        let cells: JSONValue = .array([
            .object(["row": .string("Z"), "column": .string("Q"), "value": .number(4)]),
            .object(["row": .string("A"), "column": .string("Q"), "value": .number(-1)]),
            .object(["row": .string("Z"), "column": .string("P"), "value": .number(9)]),
        ])
        let (projection, vega) = try await project("categorical-heatmap", "vega-lite", data: cells)
        #expect(vega["encoding"]?["y"]?["sort"] == .array([.string("Z"), .string("A")]))
        #expect(vega["encoding"]?["x"]?["sort"] == .array([.string("Q"), .string("P")]))
        #expect(vega["encoding"]?["color"]?["scale"]?["range"]
            == .array([.string(projection.style.stroke), .string(projection.style.palette[0])]))
        let (_, option) = try await project("categorical-heatmap", "echarts", data: cells)
        #expect(option["visualMap"]?["min"] == .number(-1))
        #expect(option["visualMap"]?["max"] == .number(9))
        #expect(option["yAxis"]?["data"] == .array([.string("Z"), .string("A")]))
        let (_, plot) = try await project("categorical-heatmap", "plot", data: cells)
        #expect(plot["height"] == .number(305), "ramp legend (50 + 5 pt) taken off")
        let (_, bare) = try await project("categorical-heatmap", "plot", parameters: ["showLegend": .bool(false)], data: cells)
        #expect(bare["height"] == .number(360))
    }

    /// Numbers in the cells are a choice. They are the values of the data, readable on their colour and never cut off.
    @Test func heatmapWritesItsValuesOnlyWhenAsked() async throws {
        func cells(_ values: [Double], columns: Int = 2) -> JSONValue {
            .array(values.enumerated().map { .object(["row": .string("R\($0 / columns)"), "column": .string("C\($0 % columns)"), "value": .number($1)]) })
        }
        let data = cells([-1, 13.5, 1200, 700]), on: [String: JSONValue] = ["showCellLabels": .bool(true)]
        let texts = ["\u{2212}1", "13.5", "1,200", "700"].map(JSONValue.string)
        for engine in ["echarts", "vega-lite", "plot"] {
            let (plain, _) = try await project("categorical-heatmap", engine, data: data)
            let (off, _) = try await project("categorical-heatmap", engine, parameters: ["showCellLabels": .bool(false)], data: data)
            #expect(plain.request.source == off.request.source && !plain.request.source.contains("13.5\""), "\(engine)")
        }

        let (projection, option) = try await project("categorical-heatmap", "echarts", parameters: on, data: data)
        let style = projection.style, series = try #require(option["series"]?.arrayValue?.first)
        let items = try #require(series["data"]?.arrayValue)
        #expect(items.map { $0["label"]?["formatter"] } == texts)
        #expect(items.map { $0["value"]?.arrayValue?.last } == [-1, 13.5, 1200, 700].map(JSONValue.number))
        #expect(series["label"]?["show"] == .bool(true) && series["label"]?["fontSize"] == .number(style.fontSize))
        #expect(items[0]["label"]?["color"] == .string(style.labelColor), "dark on the pale end")

        let (_, vega) = try await project("categorical-heatmap", "vega-lite", parameters: on, data: data)
        #expect(vega["data"]?["values"]?.arrayValue?.map { $0["text"] } == texts)
        #expect((vega["layer"]?.arrayValue?.count ?? 0) >= 2 && vega["mark"] == nil && vega["encoding"]?["color"] == nil)
        let (_, plot) = try await project("categorical-heatmap", "plot", parameters: on, data: data)
        let written = try #require(plot["marks"]?.arrayValue).dropFirst().flatMap { $0["data"]?.arrayValue ?? [] }
        #expect(Set(written.map { $0["text"] }) == Set(texts) && written.count == 4)

        // Many columns make the numbers smaller. Without room there is no drawing, and the finding says what is enough.
        let many = cells((0..<40).map { Double($0) * 111 }, columns: 20)
        for engine in ["echarts", "vega-lite", "plot"] {
            await #expect(throws: ProjectionError.self, "\(engine)") { try await project("categorical-heatmap", engine, parameters: on, data: many) }
            let wide = try await project("categorical-heatmap", engine, parameters: on.merging(["width": .number(1100)]) { $1 }, data: many).0
            #expect(wide.request.source.contains("4,329"))
        }
    }

    @Test func cellNumbersContrastWithTheirCell() async throws {
        for theme in ["editorial", "midnight"] {
            let style = try await project("categorical-heatmap", "echarts", theme: theme).0.style
            for step in 0...20 {
                let share = Double(step) / 20
                let ink = StyleRoles.mostReadable([style.labelColor, style.background], on: (style.stroke, style.palette[0]), at: share)
                #expect(StyleRoles.contrast(ink, on: (style.stroke, style.palette[0]), at: share) >= 3, "\(theme) \(share)")
            }
        }
    }

    /// Observable Plot draws labels past the left margin without a warning, so
    /// the recipe has to leave room for the longest one.
    @Test func plotLeavesRoomForLongRowLabels() async throws {
        func margin(heatmap label: String, width: Double = 640) async throws -> Double {
            let cells: JSONValue = .array(["A", label].map {
                .object(["row": .string($0), "column": .string("Q"), "value": .number(4)])
            })
            let (_, plot) = try await project("categorical-heatmap", "plot", parameters: ["width": .number(width)], data: cells)
            return try #require(plot["marginLeft"]?.numberValue)
        }
        #expect(try await margin(heatmap: "B") == 60, "short labels keep the margin")
        let size = try await project("categorical-heatmap", "plot").0.style.fontSize
        #expect(try await margin(heatmap: "München") >= 4.62 * size + 9, "its width in Inter")
        #expect(try await margin(heatmap: "Mecklenburg-Vorpommern") > margin(heatmap: "München"))
        #expect(try await margin(heatmap: "北海道札幌市中央区") >= 9 * size + 9, "a wide character takes a whole em")
        #expect(try await margin(heatmap: "とうきょう") > margin(heatmap: "Tokyo"))

        // What can't be shown in full is reported, with a width that is enough.
        for (label, width) in [(String(repeating: "n", count: 200), 640.0), ("München", 90), ("北海道札幌市中央区", 160)] {
            let error = await #expect(throws: ProjectionError.self) { try await margin(heatmap: label, width: width) }
            guard case .semanticViolations(let found)? = error, let finding = found.first else {
                Issue.record("\(label): \(String(describing: error))")
                continue
            }
            #expect(finding.path == "parameters.width")
            #expect(finding.message.contains(label.prefix(40)))
            let enough = try #require(finding.suggestion.split(separator: " ").compactMap { Double($0) }.first)
            #expect(try await margin(heatmap: label, width: enough) <= enough * 2 / 3)
        }

        func bar(_ label: String) async throws -> Double {
            let rows: JSONValue = .array([.object(["category": .string(label), "value": .number(4)])])
            let context: JSONValue = .object(["unit": .string("h"), "categoryOrder": .array([.string(label)])])
            let (_, plot) = try await project("horizontal-ranked-bar", "plot", data: rows, context: context)
            return try #require(plot["marginLeft"]?.numberValue)
        }
        #expect(try await bar("Delivery") >= 80)
        #expect(try await bar("Customer support") >= 8.55 * size + 9)
    }
}
