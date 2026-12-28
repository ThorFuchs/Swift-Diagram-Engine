// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Diagrams
import Foundation
import Testing
@testable import DiagramProjection

private let shared = Result { try Projector.bundled(profile: .v1) }
private let groupedColumn = ProfileSelector("keyed-measures/bar/grouped-column")!

/// Two regions with two segments each. The tests name these values, so they don't take them from the example of the catalogue.
enum GroupedColumns {
    static let data: JSONValue = .array([("North", "Direct", 14), ("North", "Partner", 9), ("South", "Direct", 11), ("South", "Partner", 17)].map {
        .object(["category": .string($0.0), "segment": .string($0.1), "value": .number(Double($0.2))])
    })
    static let context: JSONValue = .object([
        "categoryOrder": .array([.string("North"), .string("South")]), "segmentOrder": .array([.string("Direct"), .string("Partner")]), "unit": .string("count"),
    ])
}

@Suite struct ProjectorTests {
    let projector: Projector

    init() throws {
        projector = try shared.get()
    }

    func example(theme: String = "midnight", parameters: JSONValue? = nil) throws -> ProjectionInput {
        let specimen = try #require(projector.catalog.specimens(for: groupedColumn).first)
        return ProjectionInput(selector: groupedColumn, data: GroupedColumns.data, context: GroupedColumns.context,
                               parameters: parameters ?? specimen.example.parameters, theme: ["theme": theme])
    }

    @Test func bundledRecipesCoverSeveralEngines() {
        #expect(projector.engines(for: groupedColumn) == ["chart-graphics", "echarts", "plot", "vega-lite"])
    }

    @Test func projectsGroupedColumnOntoVegaLite() async throws {
        let projection = try await projector.project(example(), engine: "vega-lite")
        #expect(projection.request.language == .vegaLite)
        #expect(projection.request.appearance == .dark)
        let spec = try JSONValue(json: projection.request.source)
        #expect(spec["background"] == .string("#222D36"))
        #expect(spec["width"] == .number(640), "default filled in")
        #expect(spec["data"]?["values"] == GroupedColumns.data)
        let color = try #require(spec["encoding"]?["color"])
        #expect(color["scale"]?["domain"] == .array([.string("Direct"), .string("Partner")]))
        #expect(color["scale"]?["range"] == .array(["#ACD2BD", "#B5D2F0", "#E9C382"].map(JSONValue.string)))
        #expect(spec["encoding"]?["x"]?["sort"] == .array([.string("North"), .string("South")]))
        #expect(spec["encoding"]?["y"]?["title"] == .string("count"))
        #expect(spec["config"]?["font"] == .string(#""Source Sans 3", system-ui, sans-serif"#))
        #expect(spec["config"]?["axis"]?["gridColor"] == .string("#344049"), "35 % of the line colour on the background")
        #expect(spec["config"]?["axis"]?["labelFontSize"] == .number(projection.style.fontSize))
        #expect(projection.request.style?.fontSize == projection.style.fontSize * 0.75)
    }

    @Test func projectsGroupedColumnOntoECharts() async throws {
        let projection = try await projector.project(example(), engine: "echarts")
        #expect(projection.request.language == .echarts)
        #expect(projection.request.chartSize == DiagramSize(width: 640, height: 360))
        let option = try JSONValue(json: projection.request.source)
        let series = try #require(option["series"]?.arrayValue)
        #expect(series.map { $0["name"] } == [.string("Direct"), .string("Partner")])
        // Values in declared category order: North, South.
        #expect(series.map { $0["data"] } == [.array([.number(14), .number(11)]), .array([.number(9), .number(17)])])
        #expect(option["xAxis"]?["data"] == .array([.string("North"), .string("South")]))
        #expect(option["backgroundColor"] == .string("#222D36"))
        #expect(option["textStyle"]?["fontSize"] == .number(projection.style.fontSize))
        #expect(option["color"]?.arrayValue?.count == 3)
    }

    /// ECharts centres the name of a vertical axis on it, so the left edge would cut off a long unit.
    @Test(arguments: ["vertical-category-column", "grouped-column", "stacked-absolute-column"])
    func theUnitOfAnEChartsColumnChartIsWhole(profile: String) async throws {
        let selector = try #require(ProfileSelector("keyed-measures/bar/\(profile)"))
        let example = try #require(projector.catalog.specimens(for: selector).first).example
        func option(unit: String, parameters: [String: JSONValue] = [:]) async throws -> JSONValue {
            var context = example.context?.objectValue ?? [:]
            context["unit"] = .string(unit)
            let all = (example.parameters?.objectValue ?? [:]).merging(parameters) { $1 }
            let input = ProjectionInput(selector: selector, data: example.data, context: .object(context), parameters: .object(all))
            return try JSONDecoder().decode(JSONValue.self, from: Data(try await projector.project(input, engine: "echarts").request.source.utf8))
        }
        let short = try await option(unit: "count"), long = try await option(unit: "renewable output of the year in terawatt-hours")
        #expect(short["yAxis"]?["nameTextStyle"]?["align"] == .string("left"))
        guard profile != "vertical-category-column" else { return }
        // The legend is in the middle at the top. A unit that would reach it stands below.
        #expect(short["grid"]?["top"] == .number(40) && long["grid"]?["top"] == .number(60))
        #expect(try await option(unit: "count", parameters: ["showLegend": .bool(false)])["grid"]?["top"] == .number(36))
        guard profile == "grouped-column" else { return }
        let horizontal = try await option(unit: "renewable output of the year in terawatt-hours", parameters: ["orientation": .string("horizontal")])
        #expect(horizontal["grid"]?["top"] == .number(40) && horizontal["xAxis"]?["nameTextStyle"]?["align"] == nil)
    }

    @Test func projectsGroupedColumnOntoPlot() async throws {
        let projection = try await projector.project(example(), engine: "plot")
        #expect(projection.request.language == DiagramLanguage(id: "observable-plot"))
        let spec = try JSONValue(json: projection.request.source)
        #expect(spec["fx"]?["domain"] == .array([.string("North"), .string("South")]))
        #expect(spec["color"]?["range"] == .array(["#ACD2BD", "#B5D2F0", "#E9C382"].map(JSONValue.string)))
        #expect(spec["style"]?["background"] == .string("#222D36"))
        let size = try #require(spec["style"]?["fontSize"]?.stringValue)
        #expect(size.hasSuffix("px"))
        #expect(Double(size.dropLast(2)) == projection.style.fontSize)
        #expect(spec["data"]?["rows"] == GroupedColumns.data)
        #expect(spec["marks"]?.arrayValue?.first?["mark"] == .string("barY"))
    }

    @Test func themeAndParametersChangeTheSource() async throws {
        let light = try await projector.project(example(theme: "editorial", parameters: .object(["showLegend": .bool(false), "grid": .bool(false)])),
                                                engine: "echarts")
        #expect(light.request.appearance == .light)
        let option = try JSONValue(json: light.request.source)
        #expect(option["backgroundColor"] == .string("#F7F2E8"))
        #expect(option["legend"]?["show"] == .bool(false))
        #expect(option["yAxis"]?["splitLine"]?["show"] == .bool(false))

        let spec = try JSONValue(json: try await projector.project(example(theme: "editorial", parameters: .object(["showLegend": .bool(false)])),
                                                                   engine: "vega-lite").request.source)
        #expect(spec["encoding"]?["color"]?["legend"] == .null)
    }

    @Test func labelsAreEscapedByTheJSONFilter() async throws {
        var input = try example()
        let label = #"Nord "Ost" \ 1"#
        input.data = .array([.object(["category": .string(label), "segment": .string("Direct"), "value": .number(1.5)])])
        input.context = .object(["categoryOrder": .array([.string(label)]), "segmentOrder": .array([.string("Direct")]),
                                 "unit": .string("€")])
        for engine in ["vega-lite", "echarts", "plot"] {
            let source = try await projector.project(input, engine: engine).request.source
            let parsed = try JSONValue(json: source)
            #expect(source.contains("1.5"))
            if engine == "echarts" { #expect(parsed["xAxis"]?["data"] == .array([.string(label)])) }
        }
    }

    @Test func rejectsWhatItCannotProject() async throws {
        var input = try example()
        input.data = .array([.object(["category": .string("North"), "value": .number(1)])])
        await #expect(throws: ProjectionError.self) { try await projector.project(input, engine: "vega-lite") }
        do {
            _ = try await projector.project(input, engine: "vega-lite")
        } catch ProjectionError.invalidPayload(let violations) {
            #expect(violations.contains { $0.path == "data[0]" })
        }

        await #expect(throws: ProjectionError.noRecipe(specimen: "grouped-column", engine: "graphviz")) {
            try await projector.project(example(), engine: "graphviz")
        }
        await #expect(throws: ProjectionError.unknownSelector("a/b/c")) {
            try await projector.project(ProjectionInput(selector: ProfileSelector("a/b/c")!, data: .array([])), engine: "echarts")
        }
    }

    @Test func anAddedRecipeReplacesTheOneForItsEngine() throws {
        var book = RecipeBook([try Recipe(specimen: "a", engine: "plot", source: "1"),
                               try Recipe(specimen: "a", engine: "mermaid", source: "2")])
        try book.add(Recipe(specimen: "a", engine: "plot", source: "3"))
        try book.add(Recipe(specimen: "b", engine: "plot", source: "4"))
        #expect(book.recipe(specimen: "a", engine: "plot")?.source == "3")
        #expect(book.recipe(specimen: "b", engine: "mermaid") == nil)
        #expect(book.engines(for: "a") == ["mermaid", "plot"])
        #expect(book.recipes.map(\.source) == ["2", "3", "4"])
    }
}
