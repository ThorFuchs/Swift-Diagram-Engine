// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramEngines
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
import JSON

/// Starts from data, not from an example.
///
///     DatasetClient <data.json> <context.json> [--additive yes|no] [--parameters <file>] [--output <dir>]
///
/// Reads the dataset once, asks the engine which of the two keyed-measure
/// views fit it, then projects every view × recipe × theme from the same
/// dataset, checks each source against the data and draws the routes this
/// device can draw. Exit status 1 when no view fits.
@MainActor
func run() async throws -> Int32 {
    var arguments = Array(CommandLine.arguments.dropFirst())
    func option(_ name: String) -> String? {
        guard let index = arguments.firstIndex(of: "--\(name)"), index + 1 < arguments.count else { return nil }
        defer { arguments.removeSubrange(index...(index + 1)) }
        return arguments[index + 1]
    }
    let additive = option("additive").map { $0 == "yes" }
    let parametersPath = option("parameters")
    let output = option("output").map { URL(fileURLWithPath: $0) }
    guard arguments.count == 2 else {
        print("usage: DatasetClient <data.json> <context.json> [--additive yes|no] [--parameters <file>] [--output <dir>]")
        return 2
    }
    func read(_ path: String) throws -> String { try String(contentsOf: URL(fileURLWithPath: path), encoding: .utf8) }

    // 1. One dataset, read exactly.
    let dataset = try Dataset(data: read(arguments[0]), context: read(arguments[1]),
                              qualifications: DataQualifications(additive: additive))
    let parameters = try parametersPath.map { try JSON.parse(read($0)) }

    // 2. Which views fit, what is missing, what this device draws. No renderer starts here.
    let runtime = DiagramRuntime.standard()
    let projector = try Projector.bundled()
    let views = [ProfileSelector("keyed-measures/bar/grouped-column")!,
                 ProfileSelector("keyed-measures/bar/stacked-absolute-column")!]
    let selection = projector.select(dataset, among: views, support: RenderSupport(runtime: runtime))
    for finding in selection.inputFindings { print("input \(finding.path): \(finding.message)") }
    for candidate in selection.candidates {
        print("\(candidate.selector): \(candidate.suitability.rawValue) — \(candidate.purpose)")
        for finding in candidate.violations { print("  violation \(finding.path): \(finding.message) Fix: \(finding.suggestion)") }
        for finding in candidate.missing { print("  missing \(finding.path): \(finding.suggestion)") }
        for route in candidate.routes {
            switch route.rendering {
            case .renderable(let version, let outputs):
                print("  route \(route.engine): draws \(outputs.map(\.rawValue).joined(separator: "+")) with \(version)")
            case .sourceOnly(let reason):
                print("  route \(route.engine): source only (\(reason))")
            }
        }
    }

    // 3. Project every view that doesn't contradict the data; check and draw.
    let usable = selection.candidates.filter { $0.suitability != .unsuitable }
    guard !usable.isEmpty else { return 1 }
    let rows = try JSONValue(json: read(arguments[0]))
    let context = try JSONValue(json: read(arguments[1]))
    var checked = 0, drawn = 0
    for candidate in usable {
        for route in candidate.routes {
            var themed: [String] = []
            for theme in ["editorial", "midnight"] {
                let projection = try await projector.project(dataset, as: candidate.selector, engine: route.engine,
                                                             parameters: parameters, theme: ["theme": theme])
                try verify(projection, rows: rows, context: context, stacked: candidate.specimen.hasPrefix("stacked"))
                themed.append(projection.request.source)
                checked += 1
                let name = "\(candidate.specimen).\(route.engine).\(theme)"
                for question in projection.openQuestions { print("  \(name) open: \(question.message)") }
                guard route.rendering.isRenderable else { continue }
                let artwork = try await runtime.render(projection.request)
                let size = projection.request.chartSize
                guard !artwork.pdf.isEmpty, (artwork.svg != nil) == route.delivers(.svg) else {
                    throw ClientError("\(name): outputs differ from the route")
                }
                print("  \(name): \(artwork.width)x\(artwork.height) pt (asked \(size.map { "\($0.width)x\($0.height)" } ?? "-")), pdf \(artwork.pdf.count) B, svg \(artwork.svg.map { "\($0.utf8.count) B" } ?? "none")")
                if let output {
                    try artwork.pdf.write(to: output.appendingPathComponent("\(name).pdf"))
                    if let svg = artwork.svg { try Data(svg.utf8).write(to: output.appendingPathComponent("\(name).svg")) }
                }
                drawn += 1
            }
            guard themed.count == 2, themed[0] != themed[1] else { throw ClientError("\(route.engine): theme had no effect") }
        }
    }
    let stats = runtime.statistics
    print("\(checked) sources checked, \(drawn) drawn; runtime renders \(stats.renders), cache hits \(stats.cacheHits)")
    return 0
}

/// Checks a source against the dataset: values, declared order, stacking.
func verify(_ projection: Projection, rows: JSONValue, context: JSONValue, stacked: Bool) throws {
    let source = try JSONValue(json: projection.request.source)
    let name = "\(projection.specimen).\(projection.engine)"
    switch projection.engine {
    case "echarts":
        let categories = context["categoryOrder"]?.arrayValue ?? []
        let segments = context["segmentOrder"]?.arrayValue ?? []
        guard source["xAxis"]?["data"] == .array(categories) else { throw ClientError("\(name): category order") }
        let series = source["series"]?.arrayValue ?? []
        guard series.map({ $0["name"] }) == segments.map(Optional.some) else { throw ClientError("\(name): series order") }
        for (segment, item) in zip(segments, series) {
            let expected = categories.map { category in
                rows.arrayValue?.first { $0["category"] == category && $0["segment"] == segment }?["value"] ?? .null
            }
            guard item["data"] == .array(expected) else { throw ClientError("\(name): values of \(segment)") }
            guard (item["stack"] != nil) == stacked else { throw ClientError("\(name): stacking") }
        }
    case "vega-lite":
        guard source["data"]?["values"] == rows else { throw ClientError("\(name): rows changed") }
    case "plot":
        guard source["data"]?["rows"] == rows else { throw ClientError("\(name): rows changed") }
    case "chart-graphics":
        // The engine reads the catalogue's contract itself: payload as given, view by selector.
        guard source["data"] == rows else { throw ClientError("\(name): rows changed") }
        guard source["context"] == context else { throw ClientError("\(name): context changed") }
        guard source["selector"]?.stringValue?.contains("/stacked") == stacked else { throw ClientError("\(name): stacking") }
    default:
        throw ClientError("\(name): no check for this engine")
    }
}

struct ClientError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

do {
    exit(try await run())
} catch ProjectionError.semanticViolations(let found) {
    found.forEach { print("\($0.path): \($0.message) Fix: \($0.suggestion)") }
    exit(1)
} catch {
    print("error: \(error)")
    exit(1)
}
