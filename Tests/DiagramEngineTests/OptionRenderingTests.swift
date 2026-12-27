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

/// An option is in the file that comes out, or the document is refused before anything is drawn.
///
/// Each document is drawn twice, with the option and without it. Documents are read as text, so an option that this
/// version has no field for is a refusal like any other. Set `OPTION_DRAWINGS` to a folder to keep the files.
@MainActor
@Suite(.serialized)
struct OptionRenderingTests {
    /// What tells the drawing with the option from the one without.
    enum Sign: Sendable {
        /// Words that only the drawing with the option has.
        case text([String])
        /// Words that both have, while the page itself differs.
        case picture(keeps: [String])
    }

    struct Case: Sendable, CustomTestStringConvertible {
        var option: String
        var engine: String
        var plain: String, given: String
        var sign: Sign
        var testDescription: String { "\(option) on \(engine)" }
    }

    /// Sales by region and channel: 20, 5, 8 and 6, together 39.
    nonisolated static func sales(_ presentation: String = "", additive: String = "", annotations: String = "") -> String {
        """
        {"version": 1, "source": {"columns": {"region": {"kind": "dimension", "order": ["Nord", "Süd"]}, "channel": {"kind": "dimension", "order": ["A", "B"]}, "revenue": {"kind": "measure", "unit": "EUR"}},
          "rows": [{"region": "Nord", "channel": "A", "revenue": 20}, {"region": "Nord", "channel": "B", "revenue": 5}, {"region": "Süd", "channel": "A", "revenue": 8}, {"region": "Süd", "channel": "B", "revenue": 6}]},
         "projection": {"type": "keyed-measures/bar/grouped-column", "roles": {"category": "region", "segment": "channel", "value": "revenue"}\(additive)},
         \(annotations)"presentation": {"width": 640, "height": 360\(presentation)}, "style": {"theme": "editorial"}}
        """
    }

    nonisolated static func table(_ column: String) -> String {
        """
        {"version": 1, "source": {"context": {"columns": [{"name": "Ort", "type": "text"}, {"name": "Eignung", "type": "number"\(column)}]},
          "rows": [{"cells": ["Nord", 1]}, {"cells": ["Süd", 3]}]},
         "projection": {"type": "indexed-grids/indexed-table/typed-data-table"}, "style": {"theme": "editorial"}}
        """
    }

    nonisolated static func argument(_ type: String, _ role: String, member: String = "", context: String = "", options: String = "") -> String {
        """
        {"version": 1, "source": {"context": {\(context)}, "rows": [{"\(role)": "Menü"\(member)}, {"\(role)": "Lage"}, {"\(role)": "Team"}]},
         "projection": {"type": "role-structured/argument/\(type)"\(options)}, "style": {"theme": "editorial"}}
        """
    }

    nonisolated static func flow(node: String = "", context: String = "") -> String {
        """
        {"version": 1, "source": {"context": {"nodes": [{"node": "Eingang"\(node)}, {"node": "Versand"}]\(context)}, "rows": [{"source": "Eingang", "target": "Versand"}]},
         "projection": {"type": "graphs/workflow/control-flow"}, "style": {"theme": "editorial"}}
        """
    }

    nonisolated static let arrow = #""annotations": [{"kind": "change", "from": {"region": "Nord", "channel": "A"}, "to": {"region": "Süd", "channel": "A"}, "show": "percent"}], "#
    nonisolated static let line = #""annotations": [{"kind": "valueLine", "at": 15, "label": "Ziel"}], "#

    nonisolated static var cases: [Case] {
        let additive = #", "additive": true"#
        var cases: [Case] = []
        for engine in ["chart-graphics", "vega-lite", "echarts", "plot"] {
            cases.append(Case(option: "annotations: change", engine: engine, plain: sales(), given: sales(annotations: arrow), sign: .text(["60"])))
            cases.append(Case(option: "annotations: valueLine", engine: engine, plain: sales(), given: sales(annotations: line), sign: .text(["Ziel"])))
            cases.append(Case(option: "presentation.valueBreak", engine: engine, plain: sales(), given: sales(#", "valueBreak": {"from": 9, "to": 18}"#), sign: .picture(keeps: ["Nord", "Süd"])))
            cases.append(Case(option: "presentation.dataTable", engine: engine, plain: sales(additive: additive), given: sales(#", "dataTable": true"#, additive: additive), sign: .picture(keeps: ["20", "5", "8", "6"])))
            cases.append(Case(option: "presentation.dataTable.total", engine: engine, plain: sales(additive: additive), given: sales(#", "dataTable": {"total": true}"#, additive: additive), sign: .text(["25", "14"])))
        }
        for engine in ["composition-graphics", "plot"] {
            cases.append(Case(option: "typed-data-table display", engine: engine, plain: table(""), given: table(#", "display": "filledCircle", "maximum": 4"#), sign: .picture(keeps: ["Nord", "Eignung"])))
        }
        // A name that Swift-Composition-Graphics doesn't have gives a neutral sign, which would differ from no icon too.
        for (type, role) in [("equal-points", "point"), ("argument-steps", "step")] {
            let order = type == "argument-steps" ? #""stepOrder": ["Menü", "Lage", "Team"]"# : ""
            cases.append(Case(option: "\(type) icon", engine: "composition-graphics", plain: argument(type, role, context: order), given: argument(type, role, member: #", "icon": "users""#, context: order), sign: .picture(keeps: ["Menü", "Lage"])))
        }
        cases.append(Case(option: "equal-points figure", engine: "composition-graphics", plain: argument("equal-points", "point"), given: argument("equal-points", "point", member: #", "figure": "42 %""#), sign: .text(["42"])))
        let order = #""stepOrder": ["Menü", "Lage", "Team"]"#
        cases.append(Case(option: "argument-steps currentStep", engine: "composition-graphics", plain: argument("argument-steps", "step", context: order),
                          given: argument("argument-steps", "step", context: order + #", "currentStep": "Lage""#), sign: .picture(keeps: ["Lage"])))
        for engine in ["mermaid", "graphviz", "graph-graphics"] {
            cases.append(Case(option: "control-flow groups", engine: engine, plain: flow(), given: flow(node: #", "group": "Lager""#, context: #", "groups": [{"group": "Lager"}]"#), sign: .text(["Lager"])))
        }
        for id in ["geographic-density-contours", "geographic-hexbin", "geographic-bounding-boxes", "geographic-grid-contours", "geographic-grid-raster", "projected-voronoi-map",
                   "geographic-valued-route", "geographic-vector-arrows", "geographic-point-map", "geographic-route-line", "geographic-spike-map", "proportional-symbol-map"] {
            for engine in ["cartography", "plot"] {
                cases.append(Case(option: "\(id) outlines", engine: engine, plain: example(id) { $0["context"] = Self.without("outlines", $0["context"]) }, given: example(id), sign: .picture(keeps: [])))
            }
        }
        for engine in ["chart-graphics", "mermaid"] {
            let bare = example("ordered-event-timeline") { $0["rows"] = .array(($0["rows"]?.arrayValue ?? []).map { Self.without("section", $0) }) }
            cases.append(Case(option: "ordered-event-timeline section", engine: engine, plain: bare, given: example("ordered-event-timeline"), sign: .text(["Founding", "Growing"])))
        }
        return cases
    }

    nonisolated static func without(_ name: String, _ value: JSONValue?) -> JSONValue {
        var members = value?.objectValue ?? [:]
        members[name] = nil
        return .object(members)
    }

    /// The catalogue's example of a type, with a changed `source`.
    nonisolated static func example(_ id: String, _ change: (inout [String: JSONValue]) -> Void = { _ in }) -> String {
        guard let specimen = try? projectorResult.get().catalog.specimen(id), let text = try? DiagramDocument(example: specimen, style: ["theme": "editorial"]).text(),
              var root = try? JSONValue(json: text).objectValue, var source = root["source"]?.objectValue else { return "" }
        change(&source)
        root["source"] = .object(source)
        return (try? JSONEncoder().encode(JSONValue.object(root))).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }

    private func draw(_ text: String, _ engine: String) async throws -> (artwork: DiagramArtwork, text: String) {
        let request = try await projectorResult.get().project(DiagramDocument(parsing: text), engine: engine).request
        let runtime = DiagramRuntime.standard()
        guard case .available(let descriptor) = runtime.availability(of: request.language) else { throw CancellationError() }
        let artwork = try await runtime.render(request)
        // The engine that was asked for drew it.
        #expect(artwork.language == request.language && artwork.engineVersion == descriptor.engineVersion)
        let page = try #require(PDFDocument(data: artwork.pdf))
        #expect(page.pageCount == 1)
        return (artwork, (page.string ?? "").precomposedStringWithCanonicalMapping)
    }

    /// The page in pixels, which stays the same from run to run where the dates in a PDF don't.
    private func pixels(_ pdf: Data) throws -> Data {
        let page = try #require(PDFDocument(data: pdf)?.page(at: 0))
        return try #require(page.thumbnail(of: CGSize(width: 900, height: 900), for: .mediaBox).tiffRepresentation)
    }

    /// Swift-Cartography names the layers of its SVG, so a border can't be mistaken for a coast. A line has a halo below it.
    @Test func eachRingOfAnOutlineIsALine() async throws {
        func lines(_ text: String) async throws -> Int {
            let svg = try #require(try await draw(text, "cartography").artwork.svg)
            return svg.components(separatedBy: "<g data-layer=\"outlines\">").dropFirst().reduce(0) { $0 + ($1.components(separatedBy: "</g>")[0].components(separatedBy: "<path").count - 1) }
        }
        let ring = "[[-20,64.2],[-20,65.4],[-17,65.4],[-20,64.2]]", hole = "[[-19.6,64.8],[-18.6,65.2],[-19.6,65.2],[-19.6,64.8]]"
        let changed = try JSONValue(json: #"[{"geometry":{"type":"Polygon","coordinates":[\#(ring),\#(hole)]}}]"#)
        #expect(try await lines(Self.example("geographic-point-map") { $0["context"] = Self.without("outlines", $0["context"]) }) == 0)
        #expect(try await lines(Self.example("geographic-point-map")) == 2)
        #expect(try await lines(Self.example("geographic-point-map") { source in
            var context = source["context"]?.objectValue ?? [:]
            context["outlines"] = changed
            source["context"] = .object(context)
        }) == 4)
    }

    private func keep(_ name: String, _ artwork: DiagramArtwork) throws {
        guard let folder = ProcessInfo.processInfo.environment["OPTION_DRAWINGS"] else { return }
        let file = folder + "/" + name.replacing(": ", with: "-").replacing(" ", with: "-").replacing("/", with: "-")
        try artwork.pdf.write(to: URL(filePath: file + ".pdf"))
        if let svg = artwork.svg { try Data(svg.utf8).write(to: URL(filePath: file + ".svg")) }
    }

    @Test(arguments: cases)
    func anOptionIsInTheFileOrRefused(_ item: Case) async throws {
        let plain = try await draw(item.plain, item.engine)
        try keep("\(item.option)-\(item.engine)-without", plain.artwork)
        let given: (artwork: DiagramArtwork, text: String)
        do {
            given = try await draw(item.given, item.engine)
        } catch let error as ProjectionError {
            print("OPTION\t\(item.option)\t\(item.engine)\trefused\t\(error)")
            return
        } catch let error as DiagramDocumentError {
            print("OPTION\t\(item.option)\t\(item.engine)\trefused\t\(error.findings.map(\.description).joined(separator: "; "))")
            return
        }
        // A column that the contract doesn't have at all is named, as any column of the source that the type doesn't read.
        let unused = try projectorResult.get().resolve(DiagramDocument(parsing: item.given)).unused
        guard unused.isEmpty else {
            print("OPTION\t\(item.option)\t\(item.engine)\tnamed as unused\t\(unused.map(\.description).joined(separator: "; "))")
            return
        }
        try keep("\(item.option)-\(item.engine)-with", given.artwork)
        switch item.sign {
        case .text(let words):
            for word in words {
                #expect(given.text.contains(word) && !plain.text.contains(word), "PDF text: \(given.text)")
                if let svg = given.artwork.svg { #expect(svg.contains(word), "SVG") }
            }
        case .picture(let words):
            for word in words { #expect(given.text.contains(word), "PDF text: \(given.text)") }
            #expect(try pixels(given.artwork.pdf) != pixels(plain.artwork.pdf), "the page is the same without the option")
            if let svg = given.artwork.svg { #expect(svg != plain.artwork.svg, "SVG") }
        }
        print("OPTION\t\(item.option)\t\(item.engine)\tdrawn\tpdf\(given.artwork.svg == nil ? "" : "+svg")")
    }
}
#endif
