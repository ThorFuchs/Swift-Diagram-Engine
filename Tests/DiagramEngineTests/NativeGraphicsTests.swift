// SPDX-License-Identifier: Apache-2.0
#if canImport(ChartGraphicsCore) && canImport(GraphGraphicsCore)
import ChartGraphicsCore
import ChartGraphicsStyles
import DiagramCatalog
import DiagramEngines
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
import GraphGraphicsCore
import Testing
#if canImport(ChartGraphicsSwiftUI)
import ChartGraphicsSwiftUI
import PDFKit
#endif

private let projectorResult = Result { try Projector.bundled() }

/// The catalogue's contracts through Swift-Chart-Graphics and
/// Swift-Graph-Graphics: read and planned on every platform, drawn on Apple's.
@MainActor
@Suite(.serialized)
struct NativeGraphicsTests {
    let projector: Projector

    /// Every theme of the charts. Reading one takes a moment, so once is enough.
    static let themes = Result { try ChartTheme.Context.allCases.map { try ChartTheme(profile: .v1, context: $0) } }

    init() throws { projector = try projectorResult.get() }

    nonisolated static func specimens(_ engine: String) -> [String] {
        guard let projector = try? projectorResult.get() else { return [] }
        return projector.catalog.specimens.map(\.id).filter { projector.recipes.recipe(specimen: $0, engine: engine) != nil }
    }

    func project(_ id: String, _ engine: String, theme: String = "editorial") async throws -> DiagramRequest {
        let specimen = try #require(projector.catalog.specimen(id))
        return try await projector.project(DiagramDocument(example: specimen, style: ["theme": theme]), engine: engine).request
    }

    func chart(_ source: String, appearance: DiagramAppearance = .light) throws -> ChartGraphicsSource {
        try ChartGraphicsSource(DiagramRequest(language: .swiftCharts, source: source, appearance: appearance))
    }

    func graph(_ source: String) throws -> GraphGraphicsSource {
        try GraphGraphicsSource(DiagramRequest(language: .graph, source: source))
    }

    /// The message of the parse error that `body` throws.
    func parseError(_ body: () throws -> Any) -> String? {
        do { _ = try body() } catch DiagramError.parse(let diagnostic) { return diagnostic.message } catch { return "not a parse error: \(error)" }
        return nil
    }

    // MARK: - Coverage

    @Test func everyListedChartIsQualifiedAndEveryContractHasARecipe() throws {
        let catalog = projector.catalog
        let drawn = catalog.realizations.filter { $0.engine == "chart-graphics" }
        // The adapter takes no images, so the catalogue doesn't list the image scatter.
        // The gauges and the sunburst draw their gallery examples; their contracts have other columns.
        #expect(drawn.count == 136)
        let images = "multivariate-observations/scatter/image-scatter"
        let listed = Set(drawn.map(\.type.description))
        #expect(!listed.contains(images))
        // A newer Swift-Chart-Graphics may draw charts that the catalogue doesn't list yet, but it has to keep these.
        #expect(listed.subtracting(try ChartGraphicsSource.qualifiedSelectors()) == [])
        let fromDocuments = drawn.filter { $0.route == .recipe }.flatMap { catalog.specimens(for: $0.type) }.map(\.id)
        #expect(Set(Self.specimens("chart-graphics")) == Set(fromDocuments))
        #expect(fromDocuments.count == 133)
        #expect(Self.specimens("graph-graphics").sorted() == ["indented-tree", "mindmap", "radial-node-tree", "tidy-tree"])
    }

    // MARK: - Charts

    @Test func chartsDrawTheRoundedLookUnlessTheSourceNamesAnother() async throws {
        let source = try await project("grouped-column", "chart-graphics").source
        #expect(try chart(source).profile == .rounded)
        let classic = source.replacingOccurrences(of: "diagram-rounded-v1", with: "diagram-v1")
        #expect(classic != source)
        #expect(try chart(classic).profile == .v1)
        let unknown = source.replacingOccurrences(of: "diagram-rounded-v1", with: "round")
        #expect(parseError { try chart(unknown) }?.contains("profile") == true)
    }

    @Test(arguments: specimens("chart-graphics"))
    func plansTheCatalogueExample(id: String) async throws {
        let request = try await project(id, "chart-graphics")
        #expect(request.language == .swiftCharts)
        let source = try ChartGraphicsSource(request)
        #expect(source.theme == .editorial, "the document's theme by name")
        for theme in try Self.themes.get() {
            #expect(throws: Never.self, "a chart needs a colour for each category") { try theme.categorical(count: source.plan.categoricalCount) }
        }
    }

    @Test func aChartTakesItsThemeOrTheAppearance() throws {
        let plain = Samples.raw["swift-charts"]!
        #expect(try chart(plain).theme == .standard)
        #expect(try chart(plain, appearance: .dark).theme == .midnight)
        let themed = #"{"theme": "editorial", "# + plain.dropFirst()
        #expect(try chart(themed, appearance: .dark).theme == .editorial)
    }

    @Test func reportsWhatIsWrongWithAChart() throws {
        let data = #""data": [{"category": "A", "value": 1}], "context": {"unit": "h", "categoryOrder": ["A"]}"#
        let selector = #""selector": "keyed-measures/bar/vertical-category-column""#
        #expect(try chart("{\(selector), \(data)}").theme == .standard)
        #expect(parseError { try chart("{\(selector), \(data), \"colour\": \"red\"}") }?.contains("/colour") == true)
        #expect(parseError { try chart("{\(selector), \(data), \"theme\": \"neon\"}") }?.contains("/theme") == true)
        #expect(parseError { try chart("{\"selector\": \"keyed-measures/bar/nope\", \(data)}") }?.contains("keyed-measures/bar/nope") == true)
        #expect(parseError { try chart("{\(selector)}") }?.contains("required") == true)
        #expect(parseError { try chart("[1]") } != nil)
        #expect(parseError { try chart("{") } != nil)
        let wrongRow = data.replacingOccurrences(of: #""value": 1"#, with: #""value": "one""#)
        #expect(parseError { try chart("{\(selector), \(wrongRow)}") }?.contains("/data/0") == true)
        #expect(throws: DiagramError.tooLong(limit: ChartGraphicsSource.maximumSourceLength)) {
            try chart(String(repeating: " ", count: ChartGraphicsSource.maximumSourceLength + 1))
        }
    }

    @Test func aStateLastsUntilTheNextChangeOfItsSignal() async throws {
        let data = #"[{"signal": "A", "time": 0, "state": "x"}, {"signal": "B", "time": 0, "state": "x"}, {"signal": "A", "time": 5, "state": "y"}]"#
        func rows(_ context: String) async throws -> DiagramCatalog.JSONValue? {
            let input = ProjectionInput(selector: ProfileSelector("indexed-series/state-timing/state-timing-traces")!, data: try DiagramCatalog.JSONValue(json: data),
                                        context: try DiagramCatalog.JSONValue(json: context), theme: ["theme": "editorial"])
            let request = try await projector.project(input, engine: "chart-graphics").request
            _ = try ChartGraphicsSource(request)
            return try DiagramCatalog.JSONValue(json: request.source)["data"]
        }
        #expect(try await rows(#"{"unit": "s", "end": 8}"#) == DiagramCatalog.JSONValue(json: """
            [{"trace": "A", "start": 0, "end": 5, "state": "x"}, {"trace": "A", "start": 5, "end": 8, "state": "y"},
             {"trace": "B", "start": 0, "end": 8, "state": "x"}]
            """))
        // Without an end the drawing stops at the last change, whose state has no length.
        #expect(try await rows(#"{"unit": "s"}"#) == DiagramCatalog.JSONValue(json: """
            [{"trace": "A", "start": 0, "end": 5, "state": "x"}, {"trace": "B", "start": 0, "end": 5, "state": "x"}]
            """))
    }

    @Test func eventsOfAPeriodShareItsPlace() async throws {
        let request = try await project("ordered-event-timeline", "chart-graphics")
        let rows = try #require(try DiagramCatalog.JSONValue(json: request.source)["data"]?.arrayValue)
        #expect(rows.compactMap { $0["index"]?.numberValue } == [1, 2, 2, 3, 4, 5])
        #expect(rows[2]["label"]?.stringValue == "2003: First concert")
    }

    // MARK: - Trees

    /// Fixed letter sizes, so that the placement is the same on every platform.
    nonisolated static func measure(_ id: NodeID, _ label: String) throws -> MeasuredNode {
        try MeasuredNode(id: id, label: label, width: Double(label.count) * 8 + 16, height: 28)
    }

    @Test(arguments: specimens("graph-graphics"))
    func placesTheCatalogueExample(id: String) async throws {
        let request = try await project(id, "graph-graphics")
        #expect(request.language == .graph)
        #expect(request.style?.ink != nil, "the document style reaches the engine")
        let source = try GraphGraphicsSource(request)
        let scene = try source.scene(measure: Self.measure)
        let rows = try #require(projector.catalog.specimen(id)?.example.data.arrayValue)
        #expect(scene.nodes.count == rows.count && scene.edges.count == rows.count - 1)
        let svg = SVGExporter(style: source.style(for: request)).svg(scene)
        for node in source.nodes { #expect(svg.contains(">\(node.label)</text>"), "\(node.label)") }
        let ink = try #require(request.style?.ink)
        #expect(svg.lowercased().contains(String(ink.hex.prefix(7)).lowercased()), "the document's ink")
    }

    /// The same tree as parents and as paths, in every layout.
    @Test(arguments: GraphGraphicsSource.Layout.allCases)
    func readsParentsAndPaths(layout: GraphGraphicsSource.Layout) throws {
        let parents = try graph("""
            {"selector": "\(layout.rawValue)", "context": {"rootSentinel": "-"},
             "data": [{"node": "r", "parent": "-", "label": "Root"}, {"node": "a", "parent": "r"}, {"node": "b", "parent": "a"}]}
            """)
        #expect(parents.nodes.map(\.id) == ["r", "a", "b"])
        #expect(parents.nodes.map(\.label) == ["Root", "a", "b"])
        #expect(parents.nodes.map(\.parent) == [nil, "r", "a"])
        let paths = try graph("""
            {"selector": "\(layout.rawValue)", "context": {"pathDelimiter": "/", "rootIdentity": "r"},
             "data": [{"path": "r", "label": "Root"}, {"path": "r/a"}, {"path": "r/a/b"}]}
            """)
        #expect(paths.nodes.map(\.label) == ["Root", "a", "b"])
        #expect(paths.nodes.map(\.parent) == [nil, "r", "r/a"])
        #expect(try paths.scene(measure: Self.measure).nodes.count == 3)
    }

    @Test func labelsCanBeHiddenAndDeclaredRowsDecideTheOrder() throws {
        let source = try graph("""
            {"selector": "trees/tree/indented-tree", "parameters": {"showLabels": false},
             "data": [{"node": "b", "parent": "r", "row": 2, "depth": 1}, {"node": "r", "row": 0, "depth": 0},
                      {"node": "a", "parent": "r", "row": 1, "depth": 1}]}
            """)
        #expect(source.nodes.map(\.id) == ["r", "a", "b"])
        #expect(source.nodes.allSatisfy { $0.label.isEmpty })
    }

    @Test(arguments: [
        (#"{"data": [{"node": "a"}]}"#, "selector"),
        (#"{"selector": "trees/mindmap/mindmap", "data": []}"#, "/data"),
        (#"{"selector": "graphs/network/force", "data": [{"node": "a"}]}"#, "/selector"),
        (#"{"selector": "trees/mindmap/mindmap", "data": [{"node": "a", "colour": "red"}]}"#, "colour"),
        (#"{"selector": "trees/mindmap/mindmap", "data": [{"node": 1}]}"#, "/data/0/node"),
        (#"{"selector": "trees/mindmap/mindmap", "data": [{"node": "a"}, {"path": "a/b"}], "context": {"pathDelimiter": "/"}}"#, "/data/0"),
        (#"{"selector": "trees/mindmap/mindmap", "data": [{"path": "a"}]}"#, "pathDelimiter"),
        (#"{"selector": "trees/mindmap/mindmap", "data": [{"path": "x"}], "context": {"pathDelimiter": "/", "rootIdentity": "a"}}"#, "root 'a'"),
        (#"{"selector": "trees/mindmap/mindmap", "data": [{"node": "a", "row": 0}, {"node": "b", "parent": "a", "row": 2}]}"#, "/data/1/row"),
        (#"{"selector": "trees/mindmap/mindmap", "data": [{"node": "a", "depth": 0}, {"node": "b", "parent": "a", "depth": 2}]}"#, "/data/1/depth"),
        (#"{"selector": "trees/mindmap/mindmap", "data": [{"node": "a"}, {"node": "b"}]}"#, "one root"),
        (#"{"selector": "trees/mindmap/mindmap", "data": [{"node": "a"}, {"node": "b", "parent": "c"}]}"#, "'c'"),
        (#"{"selector": "trees/mindmap/mindmap", "data": [{"node": "a"}, {"node": "a", "parent": "a"}]}"#, "'a'"),
        (#"{"selector": "trees/mindmap/mindmap", "data": [{"node": "a"}, {"node": "b", "parent": "c"}, {"node": "c", "parent": "b"}]}"#, "below itself"),
        ("{", "JSON"),
    ])
    func reportsWhatIsWrongWithATree(source: String, message: String) throws {
        let found = parseError { try graph(source).scene(measure: Self.measure) }
        #expect(found?.contains(message) == true, "\(found ?? "accepted")")
    }

    // MARK: - Drawing

    #if canImport(ChartGraphicsSwiftUI)
    @Test func theRendererVersionIsThePackagesOwn() {
        #expect(ChartGraphicsDiagramEngine.descriptor.upstreamVersion == ChartScene.rendererVersion)
    }

    @Test(arguments: specimens("chart-graphics"), ["editorial", "midnight"])
    func drawsTheCatalogueExample(id: String, theme: String) async throws {
        let request = try await project(id, "chart-graphics", theme: theme)
        let artwork = try await DiagramRuntime.standard().render(request)
        let size = request.chartSize ?? ChartGraphicsDiagramEngine.defaultSize
        let page = try #require(PDFDocument(data: artwork.pdf)?.page(at: 0)).bounds(for: .mediaBox)
        #expect(artwork.width == size.width && artwork.height == size.height)
        #expect(abs(page.width - size.width) < 1 && abs(page.height - size.height) < 1, "the page has the declared size")
        #expect(artwork.svg == nil)
        Evidence.record("native \(id) \(theme)", artwork)
    }

    @Test func aChartHasALargestSize() async throws {
        let request = DiagramRequest(language: .swiftCharts, source: Samples.raw["swift-charts"]!, chartSize: DiagramSize(width: 1e6, height: 400))
        do {
            _ = try await DiagramRegistry.standard().render(request)
            Issue.record("drew a page of a million points")
        } catch DiagramError.invalidOptions {}
    }

    @Test(arguments: GraphGraphicsSource.Layout.allCases, [DiagramAppearance.light, .dark])
    func drawsEveryTreeLayout(layout: GraphGraphicsSource.Layout, appearance: DiagramAppearance) async throws {
        let source = #"{"selector": "\#(layout.rawValue)", "data": [{"node": "Garden"}, {"node": "Plants", "parent": "Garden"}, {"node": "Tools", "parent": "Garden"}]}"#
        let registry = DiagramRegistry.standard()
        #expect(registry.language(forFence: "graph") == .graph)
        #expect(registry.language(forFileName: "garden.graph.json") == .graph)
        let artwork = try await registry.render(DiagramRequest(language: .graph, source: source, appearance: appearance))
        let page = try #require(PDFDocument(data: artwork.pdf)?.page(at: 0))
        for label in ["Garden", "Plants", "Tools"] {
            #expect(page.string?.contains(label) == true && artwork.svg?.contains(label) == true, "\(label)")
        }
        #expect(abs(page.bounds(for: .mediaBox).width - artwork.width) < 1)
        Evidence.record("native \(layout) \(appearance)", artwork)
    }

    @Test func aMissingFontBecomesTheSystemFont() async throws {
        let request = DiagramRequest(language: .graph, source: Samples.raw["graph"]!,
                                     style: DiagramStyle(fontFamily: "No Such Font", ink: DiagramColor(hex: "#123456")))
        let svg = try #require(try await DiagramRegistry.standard().render(request).svg)
        #expect(!svg.contains("No Such Font") && svg.lowercased().contains("#123456"))
    }
    #endif
}
#endif
