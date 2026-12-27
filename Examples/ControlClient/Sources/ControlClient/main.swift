// SPDX-License-Identifier: Apache-2.0
import CartographyMap
import ChartGraphicsCore
import DiagramCatalog
import DiagramProjection
import Foundation
import MapDiagrams

/// ControlClient <fixtures.json> [--allow-omitted] [--svg=<folder>]
///
/// Projects each control group with public API and looks at what the packages that draw make of it: the open question
/// and the refusal of additivity, the place of each vertex of an outline, and the sections of a timeline. It prints one
/// line for each case and exits with 1 if one is wrong. With `--allow-omitted`, a field that the projection
/// names as left out may be missing from the drawing, as in versions before it was drawn. `--svg` keeps the drawings of the maps.
typealias JSON = DiagramCatalog.JSONValue

struct Fixtures: Decodable {
    struct Fixture: Decodable { var id: String, type: String, set: [String: JSON], remove: [String]?, basis: String? }
    struct Control: Decodable {
        struct Member: Decodable { var fixture: String, role: String }
        var id: String, type: String, input: String, cases: [Member]
    }
    var fixtures: [Fixture], controls: [Control]
}

struct Failure: Error, CustomStringConvertible { var description: String }

/// The parts of a document that the control groups change, by the names of `ProjectionInput`.
func input(_ specimen: Specimen, _ fixture: Fixtures.Fixture?) throws -> ProjectionInput {
    var rows = specimen.example.data.arrayValue ?? [], context = specimen.example.context?.objectValue ?? [:], additive: Bool?
    func place(_ pointer: String, _ value: JSON?) throws {
        let steps = pointer.split(separator: "/").map(String.init)
        switch (steps.first, steps.count) {
        case ("projection", 2) where steps[1] == "additive": additive = value == .bool(true)
        case ("source", 2) where steps[1] == "rows": rows = value?.arrayValue ?? []
        case ("source", 3) where steps[1] == "context": context[steps[2]] = value
        case ("source", 4) where steps[1] == "rows":
            guard let index = Int(steps[2]), rows.indices.contains(index), var row = rows[index].objectValue else { fallthrough }
            row[steps[3]] = value
            rows[index] = .object(row)
        // `ProjectionInput` has the unit and the orders only in the context.
        case ("source", 4) where steps[1] == "columns": break
        default: throw Failure(description: "\(pointer) is no place of these documents")
        }
    }
    for (pointer, value) in (fixture?.set ?? [:]).sorted(by: { $0.key < $1.key }) { try place(pointer, value) }
    for pointer in fixture?.remove ?? [] { try place(pointer, nil) }
    return ProjectionInput(selector: specimen.selector, data: .array(rows), context: context.isEmpty ? nil : .object(context),
                           parameters: specimen.example.parameters, theme: ["theme": "editorial"], qualifications: DataQualifications(additive: additive))
}

/// Draws the map a second time with a point at each vertex of the outlines, and returns how many of those points lie on
/// a drawn line. Swift-Cartography projects points and lines apart from each other.
func outlines(_ projection: Projection, _ geometries: [JSON]) throws -> (lines: Int, onLine: Int, vertices: Int, rest: String) {
    let map = try MapDiagramEngine.resolve(projection.request)
    let items = map.scene.items.filter { $0.layer == "outlines" }
    let rest = map.scene.items.filter { $0.layer != "outlines" }.map { "\($0.layer) \($0.area.svgPathData()) \($0.outline.svgPathData()) \($0.points)" }.joined(separator: "\n")
    let rings = geometries.flatMap { geometry in
        let parts = geometry["coordinates"]?.arrayValue ?? []
        return geometry["type"]?.stringValue == "MultiPolygon" ? parts.flatMap { $0.arrayValue ?? [] } : parts
    }
    let vertices = rings.flatMap { $0.arrayValue ?? [] }
    // A line has a halo below it, so each ring is there twice.
    let lines = Set(items.compactMap(\.feature)).count
    guard !vertices.isEmpty else { return (lines, 0, 0, rest) }
    var source = try JSON(json: projection.request.source).objectValue ?? [:]
    var inputs = source["inputs"]?.objectValue ?? [:]
    inputs["vertices"] = .array(vertices.enumerated().map { .object(["id": .string("vertex-\($0)"), "geometry": .object(["type": .string("point"), "coordinate": $1])]) })
    source["inputs"] = .object(inputs)
    source["layers"] = .array((source["layers"]?.arrayValue ?? []) + [try JSON(json: #"{"id": "vertices", "source": {"kind": "input", "id": "vertices"}, "portrayal": "point"}"#)])
    var request = projection.request
    request.source = String(decoding: try JSONEncoder().encode(JSON.object(source)), as: UTF8.self)
    let points = try MapDiagramEngine.resolve(request).scene.items.filter { $0.layer == "vertices" }.flatMap(\.points)
    let drawn = items.flatMap { $0.outline.lines.joined() }
    let hits = points.filter { point in drawn.contains { hypot($0.x - point.x, $0.y - point.y) < 0.01 } }
    return (lines, hits.count, points.count, rest)
}

func texts(_ projection: Projection) throws -> [String] {
    let request = try JSONDecoder().decode(ChartRequest.self, from: Data(projection.request.source.utf8))
    return try ChartPlan(request).panels.flatMap { panel in
        panel.layers.flatMap { layer -> [String] in if case .labels(let labels) = layer { labels.map(\.text) } else { [] } }
    }
}

@MainActor func run() async throws -> Int32 {
    let arguments = CommandLine.arguments.dropFirst(), allowsOmitted = arguments.contains("--allow-omitted")
    guard let path = arguments.first(where: { !$0.hasPrefix("--") }) else {
        print("usage: ControlClient <fixtures.json> [--allow-omitted] [--svg=<folder>]")
        return 2
    }
    let folder = arguments.first { $0.hasPrefix("--svg=") }.map { URL(filePath: String($0.dropFirst(6)), directoryHint: .isDirectory) }
    if let folder { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
    let file = try JSONDecoder().decode(Fixtures.self, from: Data(contentsOf: URL(filePath: path)))
    let projector = try Projector.bundled()
    var wrong = 0
    func report(_ control: Fixtures.Control, _ engine: String, _ member: Fixtures.Control.Member, _ found: String, _ isRight: Bool) {
        if !isRight { wrong += 1 }
        print([isRight ? "ok" : "WRONG", control.id, engine, member.role, found].joined(separator: "\t"))
    }
    for control in file.controls {
        guard let specimen = ProfileSelector(control.type).flatMap({ projector.catalog.specimens(for: $0).first }) else { throw Failure(description: "no type \(control.type)") }
        for engine in projector.engines(for: specimen.selector) {
            var rest: Set<String> = []
            for member in control.cases {
                let fixture = file.fixtures.first { $0.type == control.type && $0.id == member.fixture }
                guard fixture != nil || member.fixture == "example" else { throw Failure(description: "\(control.id) has no case \(member.fixture)") }
                let input = try input(specimen, fixture)
                if control.input == "qualifications.additive" {
                    do {
                        let open = try await projector.project(input, engine: engine).openQuestions.map(\.path)
                        let expected = input.qualifications.additive == nil ? [control.input] : []
                        report(control, engine, member, open.isEmpty ? "projected" : "projected, asks for \(open.joined(separator: ", "))", open == expected && input.qualifications.additive != false)
                    } catch ProjectionError.semanticViolations(let found) {
                        let isOnly = found.allSatisfy { $0.path == control.input && $0.kind == .notAdditive }
                        report(control, engine, member, "refused at \(found.map(\.path).joined(separator: ", "))", isOnly && input.qualifications.additive == false)
                    }
                    continue
                }
                let projection = try await projector.project(input, engine: engine)
                let omitted = projection.leftOut.map(\.path), names = omitted.isEmpty ? "" : ", names \(omitted.joined(separator: ", "))"
                if engine == "cartography" {
                    let shapes = input.context?["outlines"]?.arrayValue?.compactMap { $0["geometry"] } ?? []
                    let rings = shapes.reduce(0) { sum, shape in
                        let parts = shape["coordinates"]?.arrayValue ?? []
                        return sum + (shape["type"]?.stringValue == "MultiPolygon" ? parts.reduce(0) { $0 + ($1.arrayValue?.count ?? 0) } : parts.count)
                    }
                    if let folder { try MapDiagramEngine.svg(for: projection.request).write(to: folder.appending(path: "\(specimen.id)-\(member.role).svg"), atomically: true, encoding: .utf8) }
                    let found = try outlines(projection, shapes)
                    rest.insert(found.rest)
                    let isDrawn = found.lines == rings && found.onLine == found.vertices && (rings == 0) == (found.vertices == 0)
                    report(control, engine, member, "\(found.lines) of \(rings) rings, \(found.onLine) of \(found.vertices) visible vertices\(names)",
                           (isDrawn || allowsOmitted && !omitted.isEmpty) && rest.count == 1 && omitted == (rings == 0 ? [] : ["context.outlines"]))
                } else if engine == "chart-graphics" {
                    let sections = input.data.arrayValue?.compactMap { $0["section"]?.stringValue }.reduce(into: [String]()) { if $0.last != $1 { $0.append($1) } } ?? []
                    let events = input.data.arrayValue?.compactMap { $0["event"]?.stringValue } ?? []
                    let found = try texts(projection)
                    report(control, engine, member, found.filter { !events.contains($0) }.joined(separator: ", ") + names, found == sections + events || allowsOmitted && (!omitted.isEmpty || sections.isEmpty && zip(found, events).allSatisfy { $0.hasSuffix($1) }))
                } else {
                    // Compared by their drawings on macOS only.
                    let needles = control.id.hasPrefix("section/") ? Set(input.data.arrayValue?.compactMap { $0["section"]?.stringValue } ?? []) : []
                    report(control, engine, member, "source only\(names)", omitted.isEmpty && needles.allSatisfy(projection.request.source.contains))
                }
            }
        }
    }
    print(wrong == 0 ? "all cases as expected" : "\(wrong) cases are wrong")
    return wrong == 0 ? 0 : 1
}

do { exit(try await run()) } catch {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(1)
}
