// SPDX-License-Identifier: Apache-2.0
// The engines are linked on Apple platforms only (see Package.swift).
#if canImport(Darwin)
import DiagramCatalog
import DiagramEngines
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
import PDFKit
import Testing

private let projectorResult = Result { try Projector.bundled() }

/// Every bundled recipe beyond grouped-column (see ``ProjectedDataPathTests``),
/// projected from its specimen's catalogue example and drawn through the
/// standard runtime: requested outer size, PDF, a label and the first palette
/// colour.
@MainActor
@Suite(.serialized)
struct RecipeRenderingTests {
    /// The recipes drawn here.
    nonisolated static let specimens: Set<String> = [
        "stacked-absolute-column", "vertical-category-column", "horizontal-ranked-bar", "numeric-multiseries-line",
        "zero-baseline-area", "radial-part-to-whole", "categorical-heatmap", "prebinned-frequency",
    ]

    /// A label that each engine draws as text, read from the example, because
    /// the catalogue may change its words. Nil where there is none to look for.
    nonisolated static func label(of specimen: Specimen) -> String? {
        let row = specimen.example.data.arrayValue?.first
        return switch specimen.id {
        case "categorical-heatmap": nil
        case "prebinned-frequency": "count"
        case "zero-baseline-area": specimen.example.context?["xUnit"]?.stringValue
        case "numeric-multiseries-line": row?["series"]?.stringValue
        default: row?["category"]?.stringValue
        }
    }

    nonisolated static var cases: [(String, String)] {
        let book = (try? RecipeBook.bundled())?.recipes ?? []
        return book.filter { specimens.contains($0.specimen) }.map { ($0.specimen, $0.engine) }
    }

    @Test(arguments: cases, ["editorial", "midnight"])
    func rendersTheCatalogueExample(recipe: (String, String), theme: String) async throws {
        let (id, engine) = recipe
        let projector = try projectorResult.get()
        let specimen = try #require(projector.catalog.specimen(id))
        let input = ProjectionInput(selector: specimen.selector, data: specimen.example.data, context: specimen.example.context,
                                    parameters: specimen.example.parameters, theme: ["theme": theme])
        let projection = try await projector.project(input, engine: engine)
        let runtime = DiagramRuntime.standard()
        guard case .available = runtime.availability(of: projection.request.language) else {
            #expect(DiagramPlatform.current == .visionOS && engine == "plot", "only Plot is left out, on visionOS")
            return
        }
        let artwork = try await runtime.render(projection.request)
        #expect(artwork.width == 640 && artwork.height == 360, "\(id) \(engine) \(theme): requested outer size")
        #expect(artwork.pdf.starts(with: Data("%PDF".utf8)))
        let svg = try #require(artwork.svg)
        if id != "categorical-heatmap" {
            let label = try #require(Self.label(of: specimen))
            #expect(svg.contains(label), "\(id) \(engine) \(theme): \(label) drawn")
            #expect(svg.uppercased().contains(projection.style.palette[0]), "\(id) \(engine) \(theme): token colour drawn")
        }
        Evidence.record("recipe \(id) \(engine) \(theme)", artwork)
    }

    nonisolated static var nativeCases: [String] {
        let book = (try? RecipeBook.bundled())?.recipes ?? []
        return book.filter { ["color-graphics", "temporal-graphics"].contains($0.engine) }.map(\.specimen)
    }

    nonisolated static var graphCases: [String] {
        let book = (try? RecipeBook.bundled())?.recipes ?? []
        return book.filter { ["mermaid", "plantuml", "graphviz"].contains($0.engine) }.map { "\($0.specimen) \($0.engine)" }
    }

    /// Order and structure, laid out by Mermaid, PlantUML and Graphviz.
    @Test(arguments: graphCases, ["editorial", "midnight"])
    func rendersGraphs(name: String, theme: String) async throws {
        let parts = name.split(separator: " ").map(String.init)
        let projector = try projectorResult.get()
        let specimen = try #require(projector.catalog.specimen(parts[0]))
        let projection = try await projector.project(DiagramDocument(example: specimen, style: ["theme": theme]), engine: parts[1])
        let artwork = try await DiagramRuntime.standard().render(projection.request)
        #expect(artwork.pdf.starts(with: Data("%PDF".utf8)) && artwork.width > 40 && artwork.height > 40)
        Evidence.record("recipe \(name) \(theme)", artwork)
    }

    /// The colour and calendar types, drawn by their native engines.
    @Test(arguments: nativeCases, ["editorial", "midnight"])
    func rendersColoursAndCalendars(id: String, theme: String) async throws {
        let projector = try projectorResult.get()
        let specimen = try #require(projector.catalog.specimen(id))
        let engine = specimen.implementation.engine
        let projection = try await projector.project(DiagramDocument(example: specimen, style: ["theme": theme]), engine: engine)
        let runtime = DiagramRuntime.standard()
        guard case .available = runtime.availability(of: projection.request.language) else {
            #expect(DiagramPlatform.current == .visionOS, "\(engine) draws on macOS and iOS")
            return
        }
        let artwork = try await runtime.render(projection.request)
        #expect(artwork.pdf.starts(with: Data("%PDF".utf8)) && artwork.svg != nil)
        if let size = projection.request.chartSize {
            // A colour sheet is only as high as its content.
            #expect(artwork.width == size.width && artwork.height > 0 && artwork.height <= size.height, "\(id): requested width")
        }
        Evidence.record("recipe \(id) \(engine) \(theme)", artwork)
    }

    nonisolated static var mapCases: [String] {
        let catalog = try? Catalog.bundled()
        let book = (try? RecipeBook.bundled())?.recipes ?? []
        return book.filter { recipe in
            catalog?.specimen(recipe.specimen).map { $0.group == "geography" && $0.parameters.schema["properties"]?["extent"] != nil } ?? false
        }.map { "\($0.specimen) \($0.engine)" }
    }

    /// Maps at their requested size, around the data and for the whole world.
    @Test(arguments: mapCases, ["editorial", "midnight"])
    func rendersMaps(name: String, theme: String) async throws {
        let parts = name.split(separator: " ").map(String.init)
        let projector = try projectorResult.get()
        let specimen = try #require(projector.catalog.specimen(parts[0]))
        let runtime = DiagramRuntime.standard()
        for extent in ["data", "world"] {
            let input = ProjectionInput(selector: specimen.selector, data: specimen.example.data, context: specimen.example.context,
                                        parameters: .object(["extent": .string(extent)]), theme: ["theme": theme])
            let projection = try await projector.project(input, engine: parts[1])
            guard case .available = runtime.availability(of: projection.request.language) else {
                #expect(DiagramPlatform.current == .visionOS, "\(parts[1]) draws on macOS and iOS")
                return
            }
            let artwork = try await runtime.render(projection.request)
            #expect(artwork.pdf.starts(with: Data("%PDF".utf8)) && artwork.svg != nil)
            #expect(artwork.width == 640 && artwork.height == 440, "\(name): requested outer size")
            Evidence.record("recipe \(name) \(extent) \(theme)", artwork)
        }
    }

    nonisolated static let sampleCases = [
        "beeswarm", "bivariate-density-contours", "delaunay-neighborhood", "image-beeswarm", "image-scatter",
        "folded-horizon-series", "grouped-hexbin", "hexbin-count", "hexbin-size",
        "hypothetical-outcome-swarm", "planar-voronoi", "regression-interval-scatter", "sampled-contours",
        "stem-and-leaf", "stratified-regression", "weighted-density-contours", "streamgraph",
        "raincloud-distribution", "scatterplot-matrix", "frequency-sequence-logo", "prepared-parallel-sets",
        "upset-intersections", "prepared-sankey",
    ]

    /// Observations, samples, sets and flows, at their requested size.
    @Test(arguments: sampleCases, ["editorial", "midnight"])
    func rendersSamples(id: String, theme: String) async throws {
        let engine = id == "prepared-sankey" ? "echarts" : "plot"
        let projector = try projectorResult.get()
        let specimen = try #require(projector.catalog.specimen(id))
        let projection = try await projector.project(DiagramDocument(example: specimen, style: ["theme": theme]), engine: engine)
        let runtime = DiagramRuntime.standard()
        guard case .available = runtime.availability(of: projection.request.language) else {
            #expect(DiagramPlatform.current == .visionOS, "\(engine) draws on macOS and iOS")
            return
        }
        let artwork = try await runtime.render(projection.request)
        #expect(artwork.pdf.starts(with: Data("%PDF".utf8)) && artwork.svg != nil)
        #expect(artwork.width == 640 && artwork.height == 360, "\(id): requested outer size")
        Evidence.record("recipe \(id) \(engine) \(theme)", artwork)
    }

    /// Every recipe without a test of its own above: charts, networks, tables,
    /// reference maps, cards and boards.
    nonisolated static var otherCases: [String] {
        let book = (try? RecipeBook.bundled())?.recipes ?? []
        let tested = Set(cases.map { "\($0.0) \($0.1)" } + graphCases + mapCases)
        let specimens = Set(nativeCases + sampleCases + assessments + ["grouped-column"])
        return book.filter { $0.engine != "typography-graphics" && !specimens.contains($0.specimen) }
            .map { "\($0.specimen) \($0.engine)" }.filter { !tested.contains($0) }
    }

    @Test(arguments: otherCases, ["editorial", "midnight"])
    func rendersEveryOtherType(name: String, theme: String) async throws {
        let parts = name.split(separator: " ").map(String.init)
        let projector = try projectorResult.get()
        let specimen = try #require(projector.catalog.specimen(parts[0]))
        let projection = try await projector.project(DiagramDocument(example: specimen, style: ["theme": theme]), engine: parts[1])
        let runtime = DiagramRuntime.standard()
        guard case .available = runtime.availability(of: projection.request.language) else {
            #expect(DiagramPlatform.current == .visionOS, "\(parts[1]) draws on macOS and iOS")
            return
        }
        // The app hands these pictures over; the standard registry has none.
        guard !["composition.figure-card", "composition.figure-grid"].contains(specimen.id) else {
            await #expect(throws: (any Error).self) { try await runtime.render(projection.request) }
            return
        }
        let artwork = try await runtime.render(projection.request)
        #expect(artwork.pdf.starts(with: Data("%PDF".utf8)) && artwork.width > 40 && artwork.height > 40, "\(name)")
        Evidence.record("recipe \(name) \(theme)", artwork)
    }

    /// The bundled faces draw characters and plain words. The other types need
    /// snapshots or faces that the app hands over; the standard registry has none.
    nonisolated static let preparedFaces: Set<String> = [
        "typography.comparison.superfamily", "typography.geometry.kerning-pairs", "typography.repertoire.emoji-atlas",
        "typography.shaping.diacritics", "typography.shaping.feature-proof", "typography.shaping.ligatures", "typography.shaping.numeral-styles",
        "typography.variation.axis-matrix", "typography.variation.axis-strip", "typography.variation.named-instances",
    ]
    nonisolated static var typefaceCases: [String] {
        ((try? RecipeBook.bundled())?.recipes ?? []).filter { $0.engine == "typography-graphics" }.map(\.specimen)
    }

    @Test(arguments: typefaceCases)
    func rendersEveryTypeOfTheBundledFaces(id: String) async throws {
        let projector = try projectorResult.get()
        let specimen = try #require(projector.catalog.specimen(id))
        let projection = try await projector.project(DiagramDocument(example: specimen), engine: "typography-graphics")
        let runtime = DiagramRuntime.standard()
        guard case .available = runtime.availability(of: projection.request.language) else {
            #expect(DiagramPlatform.current == .visionOS, "\(id) draws on macOS and iOS")
            return
        }
        guard !Self.preparedFaces.contains(id) else {
            await #expect(throws: (any Error).self) { try await runtime.render(projection.request) }
            return
        }
        let artwork = try await runtime.render(projection.request)
        #expect(artwork.pdf.starts(with: Data("%PDF".utf8)) && artwork.width > 40 && artwork.height > 40, "\(id)")
        Evidence.record("recipe \(id)", artwork)
    }

    nonisolated static let assessments = ["criteria-rating-matrix", "process-cycle", "responsibility-assignment-matrix", "sensitivity-tornado"]

    /// Ratings, responsibilities, cycles and sensitivities, at their requested size.
    @Test(arguments: assessments, ["editorial", "midnight"])
    func rendersAssessments(id: String, theme: String) async throws {
        let engine = id == "sensitivity-tornado" ? "vega-lite" : "echarts"
        let projector = try projectorResult.get()
        let specimen = try #require(projector.catalog.specimen(id))
        let projection = try await projector.project(DiagramDocument(example: specimen, style: ["theme": theme]), engine: engine)
        let runtime = DiagramRuntime.standard()
        guard case .available = runtime.availability(of: projection.request.language) else {
            Issue.record("\(engine) draws on every Apple platform")
            return
        }
        let artwork = try await runtime.render(projection.request)
        let svg = try #require(artwork.svg)
        #expect(artwork.pdf.starts(with: Data("%PDF".utf8)))
        #expect(artwork.width == 640 && artwork.height == 360, "\(id): requested outer size")
        let words = ["criteria-rating-matrix": ["Travel time", "Coach", "mostly"], "process-cycle": ["Condensation", "rivers reach the sea"],
                     "responsibility-assignment-matrix": ["Press office", "Invite speakers", "Accountable"], "sensitivity-tornado": ["Unit cost", "45 EUR", "High assumption"]]
        for word in words[id] ?? [] { #expect(svg.contains(word), "\(id): \(word)") }
        Evidence.record("recipe \(id) \(engine) \(theme)", artwork)
    }

    /// Every arrangement of the graphics that show what a statement rests on.
    @Test(arguments: [("strategy-house", [nil, "layers", "rows"]), ("equal-points", [nil, "columns", "grid", "rows"]), ("argument-steps", ["phases", "stairs", "pyramid", "rows"])]
        as [(String, [String?])])
    func rendersArguments(id: String, arrangements: [String?]) async throws {
        let projector = try projectorResult.get()
        let specimen = try #require(projector.catalog.specimen(id))
        let runtime = DiagramRuntime.standard()
        for arrangement in arrangements {
            let input = ProjectionInput(selector: specimen.selector, data: specimen.example.data, context: specimen.example.context,
                                        parameters: arrangement.map { .object(["arrangement": .string($0)]) }, theme: ["theme": "editorial"])
            let projection = try await projector.project(input, engine: "composition-graphics")
            guard case .available = runtime.availability(of: projection.request.language) else {
                Issue.record("Composition Graphics draws on every Apple platform")
                return
            }
            let artwork = try await runtime.render(projection.request)
            #expect(artwork.pdf.starts(with: Data("%PDF".utf8)))
            // As high as its text, not as its frame.
            #expect(artwork.width == 640 && artwork.height > 100 && artwork.height < 600, "\(id) \(arrangement ?? "")")
            Evidence.record("recipe \(id) \(arrangement ?? "standard")", artwork)
        }
    }

    /// The graphics that show points in words. Swift-Composition-Graphics reports a field that a form does not know.
    @Test(arguments: ["level-pyramid", "core-rings", "four-fields", "grouped-points", "pros-and-cons", "hub-and-spokes", "described-cycle",
                      "people-cards", "described-milestones", "quotes", "organization-chart", "nested-blocks",
                      "statement-matrix", "shifts", "lane-roadmap", "portfolio-map", "linked-statements", "reasons-and-conclusion", "choice-grid",
                      "driver-tree", "question-tree", "steps-and-support"])
    func rendersOutlines(id: String) async throws {
        let projector = try projectorResult.get()
        let specimen = try #require(projector.catalog.specimen(id))
        let input = ProjectionInput(selector: specimen.selector, data: specimen.example.data, context: specimen.example.context,
                                    parameters: specimen.example.parameters, theme: ["theme": "editorial"])
        let projection = try await projector.project(input, engine: "composition-graphics")
        let runtime = DiagramRuntime.standard()
        guard case .available = runtime.availability(of: projection.request.language) else {
            Issue.record("Composition Graphics draws on every Apple platform")
            return
        }
        let artwork = try await runtime.render(projection.request)
        #expect(artwork.pdf.starts(with: Data("%PDF".utf8)))
        #expect(artwork.width == 680 && artwork.height > 100 && artwork.height < 800, "\(id)")
        Evidence.record("recipe \(id)", artwork)
    }

    /// A message with a chart, a graph and a composition, each drawn by the engine of its type.
    @Test func rendersAMessageWithDiagrams() async throws {
        let projector = try projectorResult.get(), runtime = DiagramRuntime.standard()
        let specimen = try #require(projector.catalog.specimen("composition.message-figure"))
        let example = try await projector.project(DiagramDocument(example: specimen), engine: "composition-graphics")
        let one = try await runtime.render(example.request)
        #expect(one.width == 680 && one.height > 200 && one.height < 700 && one.svg?.contains("Saturday carries the week") == true)
        #expect(one.engineVersion == runtime.registry.descriptor(for: example.request.language)?.engineVersion)
        Evidence.record("recipe message-figure", one)

        func diagram(_ id: String) throws -> JSONValue {
            let own = try #require(projector.catalog.specimen(id))
            return .object(["part": .string("diagram"), "text": .string(own.name), "title": .string(own.name), "diagram": .object([
                "type": .string(own.selector.description), "data": own.example.data, "context": own.example.context ?? .object([:]), "parameters": own.example.parameters ?? .object([:])])])
        }
        let several = ProjectionInput(selector: specimen.selector, data: .array(try ["shifts", "tidy-tree", "xy-scatter"].map(diagram)),
                                      context: .object(["message": .string("Three engines")]), theme: ["theme": "midnight"])
        let request = try await projector.project(several, engine: "composition-graphics").request
        let three = try await runtime.render(request)
        #expect(three.width == 680 && three.height > 150)
        Evidence.record("recipe message-figure three engines", three)
    }

    /// A label that starts left of the drawing loses its first letters in the
    /// PDF, though the SVG still holds its text.
    @Test(arguments: [
        (["München", "Hamburg", "Mecklenburg-Vorpommern"], 640.0),
        (["北海道札幌市中央区", "东京", "München"], 640),
        (["北海道札幌市中央区", "東京"], 320),
        (["Wie zufrieden sind Sie mit der Beratung im Laden?", "Ja"], 720),
    ] as [([String], Double)])
    func plotDrawsLongRowLabelsInFull(labels: [String], width: Double) async throws {
        let projector = try projectorResult.get()
        let heatmap = try #require(projector.catalog.specimen("categorical-heatmap"))
        let bar = try #require(projector.catalog.specimen("horizontal-ranked-bar"))
        let inputs = [
            ProjectionInput(selector: heatmap.selector,
                            data: .array(labels.map { .object(["row": .string($0), "column": .string("Q"), "value": .number(4)]) }),
                            context: heatmap.example.context, parameters: .object(["width": .number(width)]), theme: ["theme": "editorial"]),
            ProjectionInput(selector: bar.selector,
                            data: .array(labels.map { .object(["category": .string($0), "value": .number(4)]) }),
                            context: .object(["unit": .string("h"), "categoryOrder": .array(labels.map(JSONValue.string))]),
                            parameters: .object(["width": .number(width)]), theme: ["theme": "editorial"]),
        ]
        let runtime = DiagramRuntime.standard()
        for input in inputs {
            let projection = try await projector.project(input, engine: "plot")
            guard case .available = runtime.availability(of: projection.request.language) else { return }
            let artwork = try await runtime.render(projection.request)
            let text = PDFDocument(data: artwork.pdf)?.page(at: 0)?.string ?? ""
            for label in labels { #expect(text.contains(label), "\(input.selector): \(label) is cut off") }
        }
    }

    /// Five equal parts take the same area each in the PDF as Core Graphics draws it. A part that is named in the
    /// legend but painted over has next to none.
    @Test(arguments: ["vega-lite", "echarts", "chart-graphics"])
    func everyPartOfARingIsDrawn(engine: String) async throws {
        let projector = try projectorResult.get()
        let specimen = try #require(projector.catalog.specimen("radial-part-to-whole"))
        let data = ["Berlin", "Hamburg", "München", "Kiel", "Bremen"].map { name in
            JSONValue.object(["category": .string(name), "value": .number(20)])
        }
        let input = ProjectionInput(selector: specimen.selector, data: .array(data), context: specimen.example.context,
                                    parameters: specimen.example.parameters, theme: ["theme": "editorial"])
        let projection = try await projector.project(input, engine: engine)
        let artwork = try await DiagramRuntime.standard().render(projection.request)
        Evidence.record("ring of five \(engine)", artwork)

        let page = try #require(PDFDocument(data: artwork.pdf)?.page(at: 0))
        let (width, height) = (Int(artwork.width), Int(artwork.height))
        let sRGB = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 4 * width,
                                             space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        page.draw(with: .mediaBox, to: context)
        let bytes = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        // A pixel belongs to a colour when it is that colour, moved towards white by at most a third, or
        // anywhere in the gradient of native charts, whose light end is that of `Color.gradient` in SwiftUI.
        let isNative = engine == "chart-graphics"
        let palette = try projection.style.palette.prefix(5).map { hex -> [Double] in
            let color = try #require(DiagramColor(hex: hex))
            return [color.red, color.green, color.blue].map(Double.init)
        }
        var areas = Array(repeating: 0, count: palette.count)
        for pixel in 0..<width * height {
            let channels = (0..<3).map { Double(bytes[4 * pixel + $0]) }
            for (index, color) in palette.enumerated() {
                let light = color.map { isNative ? min(255, 0.875 * $0 + 51) : 255 }
                let low = color.indices.min { color[$0] < color[$1] }!
                let share = (channels[low] - color[low]) / (light[low] - color[low])
                if (-0.02...(isNative ? 1.05 : 0.34)).contains(share), (0..<3).allSatisfy({ abs(color[$0] + (light[$0] - color[$0]) * share - channels[$0]) <= 6 }) {
                    areas[index] += 1
                    break
                }
            }
        }
        let largest = try #require(areas.max()), smallest = try #require(areas.min())
        #expect(largest > width * height / 50 && Double(smallest) > 0.85 * Double(largest), "\(engine): \(areas)")
    }
}
#endif
