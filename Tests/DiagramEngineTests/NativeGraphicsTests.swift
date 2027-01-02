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
import JSON
import Testing
#if canImport(VectorKit)
import DiagramKitUI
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

    // MARK: - Arrows and breaks

    /// The first and the last row of the catalogue's own example, joined by an arrow, for every type that takes one.
    @Test func everyTypeThatTakesAnArrowDrawsIt() async throws {
        let keys: Set = ["category", "segment", "component", "period", "start", "step", "level", "x", "series"]
        let accepting = projector.catalog.specimens.filter { $0.parameters.accepts.contains("change") }
        #expect(!accepting.isEmpty)
        for specimen in accepting {
            var document = try DiagramDocument(example: specimen, style: ["theme": "editorial"])
            // The columns of an example have the names of their roles.
            func place(_ row: JSONObject?) throws -> JSON {
                .object(try JSONObject(members: row?.filter { keys.contains($0.key.string) }.map { $0 } ?? []))
            }
            guard case .rows(let rows) = document.source.content else { Issue.record("\(specimen.id) has no rows"); continue }
            document.annotations = [.object(try JSONObject(members: [
                JSONMember("kind", value: .string("change")), JSONMember("show", value: .string("absolute")),
                JSONMember("from", value: try place(rows.first?.objectValue)), JSONMember("to", value: try place(rows.last?.objectValue)),
            ]))]
            let plan = try chart(try await projector.project(document, engine: "chart-graphics").request.source).plan
            #expect(plan.panels.flatMap { $0.changes ?? [] }.count == 1, "\(specimen.id)")
            #expect(specimen.parameters.accepts.contains("valueLine"), "\(specimen.id)")
            document.annotations = [.object(try JSONObject(members: [JSONMember("kind", value: .string("valueLine")), JSONMember("at", value: .number(3))]))]
            #expect(try chart(try await projector.project(document, engine: "chart-graphics").request.source).plan.panels.contains { $0.valueLines?.count == 1 }, "\(specimen.id)")
        }
    }

    @Test(arguments: [#""auto""#, #"{"from": 1000, "to": 40000}"#])
    func anOutlierIsCutOnlyWhereTheDocumentAsksForIt(valueBreak: String) async throws {
        func document(_ presentation: String) throws -> DiagramDocument {
            try DiagramDocument(parsing: """
                {"version": 1, "source": {"columns": {"land": {"kind": "dimension", "order": ["A", "B", "C"]}, "wert": {"kind": "measure", "unit": "t"}},
                 "rows": [{"land": "A", "wert": 400}, {"land": "B", "wert": 48000}, {"land": "C", "wert": 700}]},
                 "projection": {"type": "keyed-measures/bar/vertical-category-column", "roles": {"category": "land", "value": "wert"}},
                 "presentation": {\(presentation)}, "style": {"theme": "editorial"}}
                """)
        }
        func plan(_ presentation: String) async throws -> ChartPlan {
            try chart(try await projector.project(try document(presentation), engine: "chart-graphics").request.source).plan
        }
        #expect(try await plan("").panels.allSatisfy { $0.valueBreak == nil })
        #expect(try await plan("\"valueBreak\": \(valueBreak)").panels.contains { $0.valueBreak != nil })
    }

    @Test func aWaterfallWithPartsIsDrawnFromADocument() async throws {
        let document = try DiagramDocument(parsing: """
            {"version": 1, "source": {"columns": {"schritt": {"kind": "dimension"}, "region": {"kind": "dimension"}, "betrag": {"kind": "measure", "unit": "Mio. €"}},
             "rows": [{"schritt": "2024", "art": "total", "region": "Nord", "betrag": 60}, {"schritt": "2024", "art": "total", "region": "Süd", "betrag": 40},
                      {"schritt": "Neu", "art": "change", "region": "Nord", "betrag": 25}, {"schritt": "Neu", "art": "change", "region": "Süd", "betrag": 15},
                      {"schritt": "2025", "art": "total"}]},
             "projection": {"type": "indexed-series/waterfall/waterfall-contributions", "roles": {"step": "schritt", "kind": "art", "part": "region", "value": "betrag"}},
             "annotations": [{"kind": "change", "from": {"schritt": "2024"}, "to": {"schritt": "2025"}}]}
            """)
        let plan = try chart(try await projector.project(document, engine: "chart-graphics").request.source).plan
        #expect(plan.legend.map(\.label) == ["Nord", "Süd", "Total"])
        #expect(plan.panels[0].changes?.map(\.text) == ["+40\u{A0}%"])
    }

    // MARK: - The data table

    /// The catalogue says which types take a table and a total, and the renderer agrees for every one of them.
    @Test func everyTypeThatTakesATableDrawsIt() async throws {
        let specimens = projector.catalog.specimens.filter { $0.parameters.accepts.contains("dataTable") }
        #expect(specimens.count == 38)
        for specimen in specimens {
            var document = try DiagramDocument(example: specimen, style: ["theme": "editorial"])
            document.presentation["dataTable"] = .boolean(true)
            let table = try #require(try chart(try await projector.project(document, engine: "chart-graphics").request.source).plan.dataTable, "\(specimen.id)")
            #expect(!table.lines.isEmpty && !table.lines.contains { $0.isTotal || $0.sum != nil }, "\(specimen.id)")
            guard specimen.parameters.accepts.contains("dataTableTotal") else { continue }
            document.projection.additive = true
            document.presentation["dataTable"] = try JSON.parse(#"{"total": true}"#)
            let totalled = try #require(try chart(try await projector.project(document, engine: "chart-graphics").request.source).plan.dataTable, "\(specimen.id)")
            #expect(totalled.lines.contains { $0.isTotal || $0.sum != nil }, "\(specimen.id)")
        }
    }

    // MARK: - Coverage

    @Test func everyListedChartIsQualifiedAndEveryContractHasARecipe() throws {
        let catalog = projector.catalog
        let drawn = catalog.realizations.filter { $0.engine == "chart-graphics" }
        #expect(drawn.count == 135)
        let listed = Set(drawn.map(\.type.description))
        // A newer Swift-Chart-Graphics may draw charts that the catalogue doesn't list yet, but it has to keep these.
        #expect(listed.subtracting(try ChartGraphicsSource.qualifiedSelectors()) == [])
        let fromDocuments = drawn.filter { $0.route == .recipe }.flatMap { catalog.specimens(for: $0.type) }.map(\.id)
        #expect(Set(Self.specimens("chart-graphics")) == Set(fromDocuments))
        #expect(fromDocuments.count == 135)
        let graphs = catalog.realizations.filter { $0.engine == "graph-graphics" && $0.route == .recipe }
        #expect(Set(graphs.map(\.type.description)) == Set(GraphGraphicsSource.Layout.allCases.map(\.rawValue)).subtracting(["graphs/network/prepared-directed-network"]),
                "that one is read only for earlier sources")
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

    nonisolated static let ownStyle: DiagramStyle = {
        var style = DiagramStyle(ink: DiagramColor(hex: "#3B0A45"), background: DiagramColor(hex: "#FFF4D6"),
                                 palette: ["#C2185B", "#00796B"].compactMap { DiagramColor(hex: $0) })
        style.marks.radius = 0
        style.marks.lift = 0
        return style
    }()

    /// Colours, fills and the shape of marks. A theme in the source wins over all of them.
    @Test func aChartTakesTheDocumentStyle() throws {
        var request = DiagramRequest(language: .swiftCharts, source: Samples.raw["swift-charts"]!, style: Self.ownStyle)
        request.style?.fills = [.pattern(DiagramPattern("stripes.diagonal", size: 12)), .gradient(DiagramGradient(angle: 0, colors: Self.ownStyle.palette))]
        let source = try ChartGraphicsSource(request)
        let theme = try ChartTheme(profile: source.profile, context: source.theme).styled(#require(source.style))
        #expect(try theme.categorical(count: 2) == ["#C2185B", "#00796B"].compactMap(ChartRGB.init(hex:)))
        #expect(theme.shape.markRadius == 0 && theme.shape.markGradient == 0)
        if case .tile(let tile)? = try theme.fill(.area) { #expect(tile.width == 12) } else { Issue.record("no pattern") }
        if case .gradient(let stops, _, _)? = try theme.fill(.categorical(1)) { #expect(stops.count == 2) } else { Issue.record("no gradient") }

        #expect(try chart(request.source).style == nil)
        request.style = DiagramStyle()
        #expect(try ChartGraphicsSource(request).style == nil)
        request.style = Self.ownStyle
        request.source = #"{"theme": "standard", "# + request.source.dropFirst()
        #expect(try ChartGraphicsSource(request).style == nil)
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

    /// The engine reads the rows of the contract. An event without a section, and one with another section, make other plans.
    @Test func aTimelineHasItsPeriodsAndSections() async throws {
        func plan(_ section: (String) -> String?) async throws -> (texts: [String], periods: [String]) {
            let specimen = try #require(projector.catalog.specimen("ordered-event-timeline"))
            let rows = try #require(specimen.example.data.arrayValue).map { row -> DiagramCatalog.JSONValue in
                var fields = row.objectValue ?? [:]
                fields["section"] = fields["section"]?.stringValue.flatMap(section).map { .string($0) }
                return .object(fields)
            }
            let request = try await projector.project(ProjectionInput(selector: specimen.selector, data: .array(rows), theme: ["theme": "editorial"]), engine: "chart-graphics").request
            let panel = try #require(try ChartGraphicsSource(request).plan.panels.first)
            let texts = panel.layers.flatMap { layer -> [String] in if case .labels(let labels) = layer { labels.map(\.text) } else { [] } }
            return (texts, panel.x.ticks.map(\.label))
        }
        let events = ["Club meets in a garage", "Land donated", "First concert", "Dome built", "Telescope installed", "School programme"]
        let full = try await plan { $0 }, bare = try await plan { _ in nil }, changed = try await plan { $0 == "Building" ? "Construction" : $0 }
        #expect(full.periods == ["1998", "2003", "2006", "2008", "2014"] && bare.periods == full.periods && changed.periods == full.periods)
        #expect(full.texts == ["Founding", "Building", "Growing"] + events)
        #expect(bare.texts == events)
        #expect(changed.texts == ["Founding", "Construction", "Growing"] + events)
    }

    // MARK: - Trees and networks

    /// Fixed letter sizes, so that the placement is the same on every platform.
    nonisolated static func measure(_ id: NodeID, _ label: String) throws -> MeasuredNode {
        try MeasuredNode(id: id, label: label, width: Double(label.count) * 8 + 16, height: 28)
    }

    /// The types with a layout of their own are in `GraphFigureTests`.
    @Test(arguments: specimens("graph-graphics").filter { !GraphFigureTests.types.contains($0) })
    func placesTheCatalogueExample(id: String) async throws {
        let request = try await project(id, "graph-graphics")
        #expect(request.language == .graph)
        #expect(request.style?.ink != nil, "the document style reaches the engine")
        let source = try GraphGraphicsSource(request)
        let scene = try source.scene(measure: Self.measure)
        let rows = try #require(projector.catalog.specimen(id)?.example.data.arrayValue)
        let links = source.layout == .processChain ? rows.reduce(0) { $0 + ($1["after"]?.arrayValue?.count ?? 0) } : rows.count
        #expect(scene.edges.count == (source.layout.isTree ? rows.count - 1 : links))
        #expect(scene.nodes.count == source.nodes.count && (!source.layout.isTree || rows.count == source.nodes.count))
        #expect(!scene.diagnostics.contains { $0.code == .missingRoute || $0.code == .overlap })
        #expect(try source.scene(measure: Self.measure) == scene, "the same drawing every time")
        let svg = SVGExporter(style: source.style(for: request)).svg(scene)
        if let folder = ProcessInfo.processInfo.environment["GRAPH_EVIDENCE"] { try svg.write(toFile: "\(folder)/\(id).svg", atomically: true, encoding: .utf8) }
        for node in source.nodes { #expect(svg.contains(">\(node.label)</text>"), "\(node.label)") }
        let ink = try #require(request.style?.ink)
        #expect(svg.lowercased().contains(String(ink.hex.prefix(7)).lowercased()), "the document's ink")
    }

    /// The fills belong to the parts. The palette is for categories, and a graph has none.
    @Test func nodesAndGroupsTakeTheFillsOfTheirParts() throws {
        func style(_ given: DiagramStyle, _ appearance: DiagramAppearance = .light) throws -> GraphStyle {
            let request = DiagramRequest(language: .graph, source: Samples.raw["graph"]!, appearance: appearance, style: given)
            return try GraphGraphicsSource(request).style(for: request)
        }
        var given = Self.ownStyle
        given.fills = [.pattern(DiagramPattern("stripes.diagonal")), .plain]
        #expect(try style(given).nodePattern == nil && style(given).groupPattern == nil)

        var node = DiagramPartStyle(fill: DiagramColor(hex: "#FFE0B2")), group = DiagramPartStyle(ink: DiagramColor(hex: "#004D40"), fill: DiagramColor(hex: "#E0F2F1"), lineWidth: 0)
        node.fillStyle = .pattern(DiagramPattern("stripes.diagonal", size: 12))
        group.fillStyle = .gradient(DiagramGradient(angle: 0, colors: ["#FFFFFF", "#D0ECE8"].compactMap { DiagramColor(hex: $0) }))
        given.parts = [.node: node, .group: group]
        let filled = try style(given)
        if case .tile(let tile)? = filled.nodePattern { #expect(tile.width == 12 && !tile.shapes.isEmpty) } else { Issue.record("no pattern") }
        if case .gradient(let angle, let stops)? = filled.groupPattern { #expect(angle == 0 && stops.count == 2) } else { Issue.record("no gradient") }
        #expect(filled.groupBorderWidth == 0 && filled.groupLabel == GraphColor(hex: 0x004D40) && filled.groupFill == GraphColor(hex: 0xE0F2F1))

        given.parts[.node]?.fillStyle = .pattern(DiagramPattern("no.such-pattern"))
        #expect(try style(given).nodePattern == nil)
        // Without a fill of its own a node has a translucent accent, on the page of the appearance.
        given = DiagramStyle()
        given.parts[.node] = { var part = DiagramPartStyle(); part.fillStyle = .pattern(DiagramPattern("stripes.diagonal")); return part }()
        #expect(try style(given).nodePattern != nil && style(given).nodePattern != style(given, .dark).nodePattern)
    }

    /// A machine and a network can have the same name, and a network has a cloud before its own.
    @Test func aMachineIsJoinedToItsNetworks() throws {
        let source = try graph("""
            {"selector": "graphs/network/network-topology", "data": [{"host": "Office", "network": "Office", "address": ".1"}, {"host": "Office", "network": "Lab"}],
             "context": {"networks": [{"network": "Lab", "address": "10.1.0.0/24"}, {"network": "Office"}, {"network": "Spare"}]}}
            """)
        #expect(source.nodes.map(\.label) == ["Lab", "Office", "Spare", "Office"])
        #expect(source.nodes.map(\.detail) == ["10.1.0.0/24", nil, nil, nil], "the machine is on two networks, so its address stands at the link")
        #expect(source.links.map(\.label) == [".1", ""])
        let scene = try source.scene { try MeasuredNode(id: $0, label: $1, width: 80, height: 30) }
        #expect(scene.nodes.filter { $0.value.symbol == .cloud }.count == 3 && scene.edges.count == 2)
        let widths = scene.nodes.map(\.value.width), plain = try #require(widths.min())
        #expect(zip(scene.nodes, widths).allSatisfy { $1 == ($0.value.symbol == nil ? plain : plain + GraphSymbol.size + GraphSymbol.spacing) })
        #expect(scene.edges.allSatisfy { $0.arrows == .none })
        for (index, node) in scene.nodes.enumerated() { #expect(!scene.nodes[..<index].contains { $0.frame.intersects(node.frame) }) }
    }

    /// A step stands behind all those it waits for, wherever its row is.
    @Test func aStepStandsBehindThoseItWaitsFor() throws {
        func scene(_ parameters: String) throws -> GraphScene {
            try graph("""
                {"selector": "graphs/workflow/process-chain", "parameters": {\(parameters)},
                 "data": [{"step": "Ship", "after": ["Pack", "Pay"]}, {"step": "Order", "owner": "Shop"}, {"step": "Pay", "after": ["Order"]},
                          {"step": "Pick", "after": ["Order"]}, {"step": "Pack", "after": ["Pick"]}]}
                """).scene { try MeasuredNode(id: $0, label: $1, width: 60, height: 20) }
        }
        let down = try scene(""), right = try scene(#""direction": "right", "showOwner": false"#)
        func center(_ scene: GraphScene, _ id: String) -> GraphPoint { scene.nodes.first { $0.id.rawValue == id }!.frame.center }
        for (first, then) in [("Order", "Pay"), ("Order", "Pick"), ("Pick", "Pack"), ("Pack", "Ship"), ("Pay", "Ship")] {
            #expect(center(down, first).y < center(down, then).y && center(right, first).x < center(right, then).x, "\(first) \(then)")
        }
        #expect(down.edges.count == 5 && down.edges.allSatisfy { $0.arrows == .forward })
        #expect(down.nodes.map(\.value.label).contains("Order\nShop") && right.nodes.map(\.value.label).contains("Order"))
        #expect(down.nodes.map(\.value.detailLines).reduce(0, +) == 1 && right.nodes.allSatisfy { $0.value.detailLines == 0 })
    }

    /// The size of a text of 12 points, about.
    nonisolated static func size(_ text: String) -> MeasuredLabel { MeasuredLabel(text, width: Double(max(1, text.count)) * 7, height: 15) }

    /// The address of a machine on one network stands in its box, and its link has no label.
    @Test func theOnlyAddressStandsInTheBox() throws {
        let source = try graph(#"{"selector": "graphs/network/network-topology", "data": [{"host": "Printer", "network": "Lab", "address": ".7"}]}"#)
        #expect(source.nodes.last?.detail == ".7" && source.links.map(\.label) == [""])
    }

    /// A long name breaks into lines, also in a tree, and a larger font gets wider lines.
    @Test(arguments: [#"{"selector": "trees/tree/tidy-tree", "data": [{"node": "Preparation of the summer festival"}, {"node": "Food", "parent": "Preparation of the summer festival"}]}"#,
                      #"{"selector": "graphs/workflow/process-chain", "data": [{"step": "Preparation of the summer festival"}]}"#])
    func aLongNameBreaksIntoLines(source: String) throws {
        func label(_ scale: Double) throws -> MeasuredNode {
            let text = { (text: String) in MeasuredLabel(text, width: Self.size(text).width * scale, height: 15 * scale) }
            let scene = try graph(source).scene(measure: Self.measure, measureText: text)
            return try #require(scene.nodes.first { $0.value.label.hasPrefix("Preparation") }).value
        }
        let small = try label(1), large = try label(2)
        #expect(small.label.contains("\n") && small.width <= 174 && large.label == small.label)
    }

    /// Without a given direction a chain that is too wide for a page runs the other way. A given one stays.
    @Test func aWideProcessTurnsOnlyWhenItMay() throws {
        func scene(_ parameters: String) throws -> GraphScene {
            let rows = (1...9).map { #"{"step": "Task \#($0)", "after": ["Start"]}"# }.joined(separator: ", ")
            return try graph(#"{"selector": "graphs/workflow/process-chain", "parameters": {\#(parameters)}, "data": [{"step": "Start"}, \#(rows)]}"#)
                .scene(measure: Self.measure, measureText: Self.size)
        }
        let free = try scene(""), down = try scene(#""direction": "down""#)
        #expect(down.width > 616 && free.width < down.width && free.height > free.width)
    }

    /// The quiet names of groups and links stay readable, and a group has no border.
    @Test(arguments: [DiagramAppearance.light, .dark]) func quietNamesStayReadable(appearance: DiagramAppearance) throws {
        let request = DiagramRequest(language: .graph, source: Samples.raw["graph"]!, appearance: appearance)
        let style = try GraphGraphicsSource(request).style(for: request)
        func light(_ color: GraphColor) -> Double {
            func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 * linear(color.blue)
        }
        func contrast(_ a: GraphColor, _ b: GraphColor) -> Double { (max(light(a), light(b)) + 0.05) / (min(light(a), light(b)) + 0.05) }
        #expect(style.groupBorderWidth == 0 && style.groupLabel != style.nodeLabel)
        #expect(contrast(style.groupLabel, style.groupFill) >= 4.5 && contrast(style.edgeLabel, style.groupFill) >= 4.5)
    }

    /// Lanes follow the order of the steps, and the outline of a step shows its role.
    @Test func aProcessStaysInItsLanes() throws {
        func source(_ parameters: String) throws -> GraphGraphicsSource {
            try graph("""
                {"selector": "graphs/workflow/swimlane-process", "parameters": {\(parameters)},
                 "data": [{"source": "a", "target": "b"}, {"source": "b", "target": "c", "label": "no"}, {"source": "b", "target": "d", "label": "yes"}, {"source": "c", "target": "a"}],
                 "context": {"nodes": [{"node": "a", "lane": "Guest", "label": "Ask"}, {"node": "b", "lane": "Host", "kind": "decision"},
                                       {"node": "c", "lane": "Guest", "kind": "data"}, {"node": "d", "lane": "Host", "kind": "end"}]}}
                """)
        }
        for (parameters, right) in [("", true), (#""direction": "down""#, false)] {
            let scene = try source(parameters).scene(measure: Self.measure)
            #expect(scene.nodes.map(\.value.label) == ["Ask", "b", "c", "d"] && scene.nodes.map(\.value.shape) == [.box, .diamond, .parallelogram, .capsule])
            #expect(scene.edges.count == 4 && scene.edges.allSatisfy { $0.arrows == .forward } && scene.diagnostics.isEmpty)
            let guest = try #require(scene.groups.first { $0.id.rawValue == "Guest" }?.frame), host = try #require(scene.groups.first { $0.id.rawValue == "Host" }?.frame)
            #expect(right ? guest.maxY <= host.y : guest.maxX <= host.x)
            for (node, lane) in zip(scene.nodes, [guest, host, guest, host]) {
                #expect(node.frame.x >= lane.x && node.frame.maxX <= lane.maxX && node.frame.y >= lane.y && node.frame.maxY <= lane.maxY)
            }
        }
    }

    /// The outline of a step shows its role, and only the way back runs against the direction.
    @Test func aControlFlowShowsTheRoleOfItsSteps() throws {
        func source(_ rest: String) throws -> GraphGraphicsSource {
            try graph("""
                {"selector": "graphs/workflow/control-flow", \(rest)
                 "data": [{"source": "a", "target": "b"}, {"source": "b", "target": "c", "label": "yes"}, {"source": "b", "target": "d", "label": "no"}, {"source": "d", "target": "b"}]}
                """)
        }
        let nodes = #""context": {"nodes": [{"node": "a", "kind": "start", "label": "Order"}, {"node": "b", "kind": "decision"}, {"node": "c", "kind": "end"}, {"node": "d", "kind": "data"}]},"#
        for (parameters, right) in [("", false), (#""parameters": {"direction": "right"},"#, true)] {
            let scene = try source(nodes + parameters).scene(measure: Self.measure)
            #expect(scene.nodes.map(\.value.label) == ["Order", "b", "c", "d"] && scene.nodes.map(\.value.shape) == [.capsule, .diamond, .capsule, .parallelogram])
            #expect(scene.edges.compactMap(\.label?.text) == ["yes", "no"] && scene.diagnostics.isEmpty)
            let frames = scene.nodes.map(\.frame)
            for (from, to) in [(0, 1), (1, 2), (1, 3)] {
                #expect(right ? frames[from].maxX <= frames[to].x : frames[from].maxY <= frames[to].y)
            }
        }
        // Without a list every step is an ordinary one.
        let plain = try source("").scene(measure: Self.measure)
        #expect(plain.nodes.map(\.value.label) == ["a", "b", "c", "d"] && plain.nodes.allSatisfy { $0.value.shape == .box })
    }

    /// The same tree as parents and as paths, in every layout.
    @Test(arguments: [GraphGraphicsSource.Layout.indentedTree, .tidyTree, .radialTree, .mindmap, .workBreakdown])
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
        (#"{"selector": "graphs/network/force-network", "data": []}"#, "/data"),
        (#"{"selector": "graphs/network/force-network", "data": [{"source": "a"}]}"#, "'target'"),
        (#"{"selector": "graphs/network/force-network", "data": [{"source": "a", "target": "b"}], "context": {"center": "a"}}"#, "'center'"),
        (#"{"selector": "graphs/network/radial-network", "data": [{"source": "a", "target": "b"}]}"#, "'center'"),
        (#"{"selector": "graphs/network/radial-network", "data": [{"source": "a", "target": "b"}, {"source": "c", "target": "d"}], "context": {"center": "a"}}"#, "'c' has no way"),
        (#"{"selector": "graphs/network/clustered-network", "data": [{"source": "a", "target": "b"}], "context": {"nodes": [{"node": "a", "group": "g"}]}}"#, "'b' is not a node"),
        (#"{"selector": "graphs/network/clustered-network", "data": [{"source": "a", "target": "a"}], "context": {"nodes": [{"node": "a", "group": "g"}]}, "parameters": {"direction": "right"}}"#, "direction"),
        (#"{"selector": "graphs/network/rank-constrained-network", "data": [{"source": "a", "target": "b"}], "context": {"levels": ["1"], "nodes": [{"node": "a", "level": "1"}, {"node": "b", "level": "2"}]}}"#, "level of 'b'"),
        (#"{"selector": "graphs/network/rank-constrained-network", "data": [{"source": "a", "target": "a"}], "context": {"levels": ["1", "2"], "nodes": [{"node": "a", "level": "1"}]}}"#, "'2' has no node"),
        (#"{"selector": "graphs/network/directed-network", "data": [{"source": "a", "target": "a"}]}"#, "two different"),
        (#"{"selector": "graphs/network/network-topology", "data": []}"#, "/data"),
        (#"{"selector": "graphs/network/network-topology", "data": [{"host": "a", "network": "N"}, {"host": "a", "network": "N"}]}"#, "twice"),
        (#"{"selector": "graphs/network/network-topology", "data": [{"host": "a", "network": "N", "address": "1"}, {"host": "b", "network": "N", "address": "1"}]}"#, "/data/1/address"),
        (#"{"selector": "graphs/network/network-topology", "data": [{"host": "a", "network": "N"}], "context": {"networks": [{"network": "M"}]}}"#, "'N' is not one of networks"),
        (#"{"selector": "graphs/network/network-topology", "data": [{"host": "a", "network": "N", "kind": "x"}]}"#, "'kind'"),
        (#"{"selector": "graphs/workflow/process-chain", "data": [{"step": "a"}, {"step": "a"}]}"#, "twice"),
        (#"{"selector": "graphs/workflow/process-chain", "data": [{"step": "a", "after": ["b"]}]}"#, "'b' is not a step"),
        (#"{"selector": "graphs/workflow/process-chain", "data": [{"step": "z"}, {"step": "a", "after": ["b"]}, {"step": "b", "after": ["a"]}]}"#, "waits for itself"),
        (#"{"selector": "graphs/workflow/process-chain", "data": [{"step": "a"}], "parameters": {"direction": "left"}}"#, "/parameters/direction"),
        (#"{"selector": "graphs/workflow/process-chain", "data": [{"step": "a"}], "context": {"unit": "h"}}"#, "'unit'"),
        (#"{"selector": "graphs/workflow/control-flow", "data": []}"#, "/data"),
        (#"{"selector": "graphs/workflow/control-flow", "data": [{"source": "a", "target": "b"}], "context": {"nodes": [{"node": "a"}]}}"#, "/data/0/target"),
        (#"{"selector": "graphs/workflow/control-flow", "data": [{"source": "a", "target": "b"}, {"source": "a", "target": "b"}]}"#, "/data/1"),
        (#"{"selector": "graphs/workflow/control-flow", "data": [{"source": "a", "target": "a"}], "context": {"nodes": [{"node": "a", "lane": "L"}]}}"#, "/context/nodes/0/lane"),
        (#"{"selector": "graphs/workflow/control-flow", "data": [{"source": "a", "target": "b"}], "parameters": {"direction": "up"}}"#, "/parameters/direction"),
        (#"{"selector": "graphs/workflow/swimlane-process", "data": [{"source": "a", "target": "b"}]}"#, "'context'"),
        (#"{"selector": "graphs/workflow/swimlane-process", "data": [{"source": "a", "target": "a"}], "context": {"nodes": [{"node": "a"}]}}"#, "'lane'"),
        (#"{"selector": "graphs/workflow/swimlane-process", "data": [], "context": {"nodes": []}}"#, "/data"),
        (#"{"selector": "graphs/workflow/swimlane-process", "data": [{"source": "a", "target": "b"}], "context": {"nodes": [{"node": "a", "lane": "L"}]}}"#, "/data/0/target"),
        (#"{"selector": "graphs/workflow/swimlane-process", "data": [{"source": "a", "target": "a"}], "context": {"nodes": [{"node": "a", "lane": "L"}, {"node": "a", "lane": "M"}]}}"#, "twice"),
        (#"{"selector": "graphs/workflow/swimlane-process", "data": [{"source": "a", "target": "a"}, {"source": "a", "target": "a"}], "context": {"nodes": [{"node": "a", "lane": "L"}]}}"#, "/data/1"),
        (#"{"selector": "graphs/workflow/swimlane-process", "data": [{"source": "a", "target": "a"}], "context": {"nodes": [{"node": "a", "lane": ""}]}}"#, "/context/nodes/0/lane"),
        (#"{"selector": "graphs/workflow/swimlane-process", "data": [{"source": "a", "target": "a"}], "context": {"nodes": [{"node": "a", "lane": "L", "kind": "loop"}]}}"#, "/context/nodes/0/kind"),
        (#"{"selector": "graphs/workflow/swimlane-process", "data": [{"source": "a", "target": "a"}], "context": {"nodes": [{"node": "a", "lane": "L"}]}, "parameters": {"direction": "up"}}"#, "/parameters/direction"),
        (#"{"selector": "graphs/network/prepared-directed-network", "data": [{"source": "a", "target": "b", "x1": 0, "y1": 0, "x2": 1}]}"#, "y2"),
        (#"{"selector": "graphs/network/prepared-directed-network", "data": [{"source": "a", "target": "b", "x1": 0, "y1": 0, "x2": 1, "y2": 1}, {"source": "a", "target": "c", "x1": 5, "y1": 0, "x2": 2, "y2": 2}]}"#, "two positions"),
        (#"{"selector": "graphs/network/prepared-directed-network", "data": [{"source": "a", "target": "b", "x1": 0, "y1": 0, "x2": 0, "y2": 0}]}"#, "overlap"),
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
    func reportsWhatIsWrongWithAGraph(source: String, message: String) throws {
        let found = parseError { try graph(source).scene(measure: Self.measure) }
        #expect(found?.contains(message) == true, "\(found ?? "accepted")")
    }

    @Test func keepsGivenPositions() throws {
        // A square with y up, and three links between the same two corners.
        let source = try graph("""
            {"selector": "graphs/network/prepared-directed-network", "context": {"layout": "given"}, "parameters": {"width": 400, "height": 300},
             "data": [{"source": "low", "target": "top", "x1": 0, "y1": 0, "x2": 10, "y2": 10}, {"source": "low", "target": "top", "x1": 0, "y1": 0, "x2": 10, "y2": 10},
                      {"source": "top", "target": "low", "x1": 10, "y1": 10, "x2": 0, "y2": 0}, {"source": "low", "target": "mid", "x1": 0, "y1": 0, "x2": 5, "y2": 0}]}
            """)
        let scene = try source.scene(measure: Self.measure)
        let place = Dictionary(uniqueKeysWithValues: scene.nodes.map { ($0.id, $0.frame.center) })
        let low = try #require(place["low"]), top = try #require(place["top"]), mid = try #require(place["mid"])
        #expect(top.y < low.y && mid.y == low.y && abs(mid.x - (low.x + top.x) / 2) < 1e-9)
        #expect(abs(scene.width - 384) < 1e-9 && abs(scene.height - 284) < 1e-9, "the size with the margin of the style")
        #expect(scene.edges.count == 4 && Set(scene.edges.map(\.id)).count == 4)
        let parallel = scene.edges.prefix(3).flatMap(\.sections)
        let ends: [GraphPoint] = parallel.map(\.start) + parallel.map(\.end)
        #expect(Set(ends).count == 6, "side by side")
        #expect(scene.edges.allSatisfy { $0.arrows == .forward })
        let again = try source.scene { try Self.measure($0, $1) }
        #expect(again == scene)
    }

    /// A thing stands behind all those that lead to it; only a link that closes a circle runs back.
    @Test func aDirectedNetworkRunsFromLeftToRight() throws {
        let source = try graph("""
            {"selector": "graphs/network/directed-network", "context": {}, "parameters": {"nodeRadius": 40},
             "data": [{"source": "a", "target": "b"}, {"source": "b", "target": "c"}, {"source": "a", "target": "c"}, {"source": "c", "target": "a"}, {"source": "d", "target": "c"}]}
            """)
        let scene = try source.scene(measure: Self.measure)
        let frame = Dictionary(uniqueKeysWithValues: scene.nodes.map { ($0.id.rawValue, $0.frame) })
        let a = try #require(frame["a"]), b = try #require(frame["b"]), c = try #require(frame["c"]), d = try #require(frame["d"])
        #expect(a.maxX < b.x && b.maxX < c.x && d.center.x == a.center.x)
        #expect(scene.edges.count == 5 && scene.edges.allSatisfy { $0.arrows == .forward })
        #expect(scene.nodes.allSatisfy { $0.frame.width >= 80 && $0.frame.height >= 80 })
    }

    @Test func aChartTakesAnEarlierKey() throws {
        let source = #"{"selector": "keyed-measures/bar/pictorial-magnitude-bar", "data": [{"category": "A", "value": 3}], "context": {"unit": "cups"}}"#
        #expect(try chart(source).plan.selector == "keyed-measures/unit/isotype-unit")
    }

    @Test func aNetworkKeepsLoopsGroupsAndTheDirectionOfItsLinks() throws {
        func rows(_ context: String) -> String {
            #"{"selector": "graphs/network/clustered-network", "data": [{"source": "a", "target": "b", "label": "über 北京 🚀"}, {"source": "b", "target": "a"}, {"source": "c", "target": "c"}], "context": {"nodes": [{"node": "c"}, {"node": "a", "group": "G"}, {"node": "b", "group": "G", "label": "Bé"}]\#(context)}}"#
        }
        let scene = try graph(rows("")).scene(measure: Self.measure)
        #expect(scene.nodes.map(\.id) == ["c", "a", "b"], "the declared order")
        #expect(scene.edges.map(\.arrows) == [.none, .none, .none] && scene.edges.allSatisfy { !$0.sections.isEmpty })
        #expect(scene.edges[0].label?.text == "über 北京 🚀")
        let group = try #require(scene.groups.first)
        for node in scene.nodes { #expect(group.frame.contains(node.frame.center) == (node.value.group == "G")) }
        #expect(try graph(rows(#", "directed": true"#)).scene(measure: Self.measure).edges.allSatisfy { $0.arrows == .forward })
    }

    @Test(arguments: ["down", "right"])
    func writesTheLevels(direction: String) throws {
        func scene(_ show: Bool) throws -> GraphScene {
            try graph(#"{"selector": "graphs/network/rank-constrained-network", "data": [{"source": "a", "target": "c"}, {"source": "b", "target": "c"}], "context": {"levels": ["A rather long name", "2"], "nodes": [{"node": "a", "level": "A rather long name"}, {"node": "b", "level": "A rather long name"}, {"node": "c", "level": "2"}]}, "parameters": {"direction": "\#(direction)", "showLevels": \#(show)}}"#)
                .scene(measure: Self.measure)
        }
        #expect(try scene(false).groups.isEmpty)
        let bands = try scene(true).groups, nodes = try scene(true).nodes
        #expect(bands.map { $0.label?.text } == ["A rather long name", "2"])
        #expect(!bands[0].frame.intersects(bands[1].frame))
        for band in bands {
            let name = try #require(band.label?.frame)
            #expect(band.frame.contains(name.center) && !nodes.contains { $0.frame.intersects(name) })
            for node in nodes { #expect(band.frame.contains(node.frame.center) == (node.value.group == band.id)) }
        }
    }

    // MARK: - Drawing

    /// On every platform, in the size that the engine draws.
    @Test(arguments: specimens("chart-graphics"))
    func laysTheCatalogueExampleOut(id: String) async throws {
        let request = try await project(id, "chart-graphics")
        let scene = try ChartGraphicsSource(request).scene(size: request.chartSize)
        let size = request.chartSize ?? ChartGraphicsSource.defaultSize
        #expect(scene.size == .init(width: size.width, height: size.height) && scene.elements.contains { $0.role == "mark" })
        #expect(scene.svg().hasPrefix("<svg"))
    }

    @Test func theDocumentStylePlacesValuesAndGrid() throws {
        func texts(_ values: DiagramValuePlacement?, _ grid: DiagramGridDensity?) throws -> [String] {
            var style = Self.ownStyle
            (style.values, style.grid) = (values, grid)
            let scene = try ChartGraphicsSource(DiagramRequest(language: .swiftCharts, source: Samples.raw["swift-charts"]!, style: style)).scene()
            return scene.nodes.compactMap { if case .text(let text) = $0 { text.string } else { nil } }
        }
        #expect(try texts(.outsideEnd, .hidden).contains("18") && !texts(.outsideEnd, .hidden).contains("5"))
        #expect(try texts(.hidden, .normal).contains("5") && !texts(.hidden, .normal).contains("18"))
    }

    @Test func aChartHasTextsForThePointer() throws {
        let source = Samples.raw["swift-charts"]!.dropLast() + #", "interaction": {"hints": [{"at": {"category": "North"}, "text": "New shop"}]}}"#
        let hints = try chart(String(source)).scene().elements.compactMap(\.hint)
        #expect(hints.contains("New shop"))
    }

    /// A family that the catalogue doesn't have leaves the fonts of the profile. Characters that no font has still take their room.
    @Test func everyFontAndCharacterFindsAPlace() throws {
        let source = Samples.raw["swift-charts"]!.replacingOccurrences(of: "North", with: "北🙂")
        let scene = try ChartGraphicsSource(DiagramRequest(language: .swiftCharts, source: source, style: DiagramStyle(fontFamily: "No Such Font"))).scene()
        #expect(Set(scene.resources.fonts.values.map(\.family)) == ["Inter"])
        let name = scene.nodes.lazy.compactMap { if case .text(let text) = $0, text.string == "北🙂" { text } else { nil } }.first
        #expect(try #require(name).width > 1.5 * #require(name).size)
    }

    #if canImport(VectorKit)
    @Test(arguments: specimens("chart-graphics"), ["editorial", "midnight"])
    func drawsTheCatalogueExample(id: String, theme: String) async throws {
        let request = try await project(id, "chart-graphics", theme: theme)
        let artwork = try await DiagramRuntime.standard().render(request)
        let size = request.chartSize ?? ChartGraphicsDiagramEngine.defaultSize
        let page = try #require(PDFDocument(data: artwork.pdf)?.page(at: 0)).bounds(for: .mediaBox)
        #expect(artwork.width == size.width && artwork.height == size.height)
        #expect(abs(page.width - size.width) < 1 && abs(page.height - size.height) < 1, "the page has the declared size")
        #expect(artwork.svg?.contains("data-element") == true && artwork.scene?.size == .init(width: size.width, height: size.height))
        Evidence.record("native \(id) \(theme)", artwork)
    }

    /// The package draws the fonts itself; what they lack, such as Chinese and emoji, comes from the system.
    @Test func aPDFHasTheCharactersThatOnlyTheSystemHas() async throws {
        let source = Samples.raw["swift-charts"]!.replacingOccurrences(of: "North", with: "北京")
        let artwork = try await DiagramRegistry.standard().render(DiagramRequest(language: .swiftCharts, source: source))
        let document = try #require(PDFDocument(data: artwork.pdf))
        #expect(document.string?.contains("北京") == true && document.string?.contains("South") == true)
        Evidence.record("native system characters", artwork)
    }

    /// The bars have the colour of the style, and the paper has its background.
    @Test func aChartIsDrawnInTheDocumentStyle() async throws {
        let request = DiagramRequest(language: .swiftCharts, source: Samples.raw["swift-charts"]!, style: Self.ownStyle)
        let artwork = try await DiagramRegistry.standard().render(request)
        Evidence.record("native own style", artwork)
        let page = try #require(PDFDocument(data: artwork.pdf)?.page(at: 0))
        let (width, height) = (Int(artwork.width), Int(artwork.height))
        let sRGB = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 4 * width,
                                             space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        page.draw(with: .mediaBox, to: context)
        let bytes = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        func share(_ color: [Int]) -> Double {
            let hits = (0..<width * height).count { pixel in (0..<3).allSatisfy { abs(Int(bytes[4 * pixel + $0]) - color[$0]) <= 3 } }
            return Double(hits) / Double(width * height)
        }
        #expect(share([0xC2, 0x18, 0x5B]) > 0.05)
        #expect(share([0xFF, 0xF4, 0xD6]) > 0.2)
    }

    /// The chart is never drawn without a table that was asked for. The error names a size, and in that size the table is there.
    @Test(arguments: ["columns", "names"])
    func aTableWithoutRoomIsAnErrorThatNamesASize(marks: String) async throws {
        let names = marks == "columns" ? (1...30).map { "Tag \($0)" } : ["Donaudampfschifffahrtsgesellschaft", "Mecklenburg-Vorpommern", "Nord", "Süd", "West", "Ost"]
        let data = names.enumerated().map { #"{"category": "\#($1)", "value": \#(1000 + $0)}"# }.joined(separator: ", ")
        let order = names.map { "\"\($0)\"" }.joined(separator: ", ")
        let source = """
        {"selector": "keyed-measures/bar/vertical-category-column", "data": [\(data)], "context": {"unit": "h", "categoryOrder": [\(order)]},
         "dataTable": {"total": false, "columns": []}}
        """
        let engine = ChartGraphicsDiagramEngine()
        var request = DiagramRequest(language: .swiftCharts, source: source, chartSize: DiagramSize(width: 300, height: 200))
        let error = await #expect(throws: DiagramError.self) { try await engine.render(request) }
        guard case .invalidOptions(let message)? = error else { Issue.record("\(String(describing: error))"); return }
        #expect(message.contains("300 × 200"))
        let fits = try #require(message.firstMatch(of: /fits (\d+) × (\d+)/), "\(message)")
        request.chartSize = DiagramSize(width: try #require(Double(fits.1)), height: try #require(Double(fits.2)))
        let artwork = try await engine.render(request)
        #expect(artwork.width > 300)
        let text = try #require(PDFDocument(data: artwork.pdf)?.string).filter { !$0.isWhitespace }
        #expect(text.contains(marks == "names" ? "Nord" : "Tag30"))

        // Without a chosen size the chart takes that room itself.
        request.chartSize = nil
        let own = try await engine.render(request)
        #expect(own.width >= 640 && own.height >= 400)
        #expect(marks == "names" || own.width > 640)
    }

    /// No document names a size, so every table is drawn, also where the size of the type would be too small.
    @Test func everyTypeThatTakesATableHasASizeForIt() async throws {
        let engine = ChartGraphicsDiagramEngine()
        for specimen in projector.catalog.specimens where specimen.parameters.accepts.contains("dataTable") {
            var document = try DiagramDocument(example: specimen, style: ["theme": "editorial"])
            document.presentation["dataTable"] = .boolean(true)
            let request = try await projector.project(document, engine: "chart-graphics").request
            await #expect(throws: Never.self, "\(specimen.id)") { try await engine.render(request) }
        }
    }

    @Test func aChartHasALargestSize() async throws {
        let request = DiagramRequest(language: .swiftCharts, source: Samples.raw["swift-charts"]!, chartSize: DiagramSize(width: 1e6, height: 400))
        do {
            _ = try await DiagramRegistry.standard().render(request)
            Issue.record("drew a page of a million points")
        } catch DiagramError.invalidOptions {}
    }

    @Test(arguments: specimens("graph-graphics").filter { !GraphFigureTests.types.contains($0) })
    func drawsTheCatalogueGraph(id: String) async throws {
        let request = try await project(id, "graph-graphics")
        let artwork = try await DiagramRuntime.standard().render(request)
        let page = try #require(PDFDocument(data: artwork.pdf)?.page(at: 0))
        for node in try GraphGraphicsSource(request).nodes {
            #expect(page.string?.contains(node.label) == true && artwork.svg?.contains(node.label) == true, "\(node.label)")
        }
        Evidence.record("native \(id)", artwork)
    }

    @Test(arguments: [GraphGraphicsSource.Layout.indentedTree, .tidyTree, .radialTree, .mindmap, .workBreakdown], [DiagramAppearance.light, .dark])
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
