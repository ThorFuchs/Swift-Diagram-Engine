// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Diagrams
import Foundation
import Testing
@testable import DiagramProjection

private let shared = Result { try Projector.bundled() }

/// What the bundled recipes leave out of a contract is recorded, and nothing else is left out.
@Suite struct OptionCoverageTests {
    let projector: Projector

    init() throws { projector = try shared.get() }

    /// The same recipes without the check, so that they show what they do with every member.
    private var unchecked: Projector {
        var projector = projector
        projector.recipes = RecipeBook(projector.recipes.recipes.map { var recipe = $0; recipe.isBundled = false; return recipe })
        return projector
    }

    /// An engine without a recipe says so and draws nothing, and so does a type that only a newer catalogue has.
    @Test func aRouteThatIsMissingIsAnError() async throws {
        let engines = Set(projector.recipes.recipes.map(\.engine))
        var unsupported: [String] = []
        for selector in projector.catalog.selectors {
            guard let specimen = projector.catalog.specimens(for: selector).first else {
                unsupported.append(selector.description)
                await #expect(throws: ProjectionError.unknownSelector(selector.description)) {
                    try await projector.project(ProjectionInput(selector: selector, data: .array([])), engine: "chart-graphics")
                }
                continue
            }
            for engine in engines.subtracting(projector.recipes.engines(for: specimen.id)) {
                await #expect(throws: ProjectionError.noRecipe(specimen: specimen.id, engine: engine)) {
                    try await projector.project(ProjectionInput(selector: selector, data: .array([])), engine: engine)
                }
            }
        }
        print("UNSUPPORTED\t\(unsupported.count)\t\(unsupported.sorted().joined(separator: " "))")
    }

    /// Draws every type on every engine with and without each optional member, about 1,800 combinations.
    /// Set `OPTION_EVIDENCE` to a path to keep the table.
    @Test func whatChangesNoDrawingIsRecorded() async throws {
        let probe = OptionProbe(projector: unchecked)
        let routes = projector.catalog.specimens.flatMap { specimen in projector.recipes.engines(for: specimen.id).map { (specimen, $0) } }
        let share = 4
        let found = await withTaskGroup(of: [OptionProbe.Finding].self) { group in
            for start in 0..<share {
                group.addTask {
                    var found: [OptionProbe.Finding] = []
                    for index in stride(from: start, to: routes.count, by: share) { found += await probe.findings(routes[index].0, engine: routes[index].1) }
                    return found
                }
            }
            return await group.reduce(into: []) { $0 += $1 }.sorted { ($0.type, $0.engine, $0.path) < ($1.type, $1.engine, $1.path) }
        }
        #expect(found.count > 1500)
        let index = try OptionIndex.bundled()
        if let path = ProcessInfo.processInfo.environment["OPTION_EVIDENCE"] {
            let lines = found.map { [$0.type, $0.path, $0.engine, $0.outcome.rawValue, $0.note.replacing("\n", with: " ").replacing("\t", with: " ")].joined(separator: "\t") }
            try (["type\toption\tengine\tresult\tnote"] + lines).joined(separator: "\n").appending("\n").write(toFile: path, atomically: true, encoding: .utf8)
        }
        for finding in found where finding.outcome == .undrawn {
            // Two listed values with one drawing: Mermaid's plain box has round corners in the rounded look.
            if finding.note.hasPrefix("same drawing") {
                #expect(finding.type == "graphs/architecture/block-layout" && finding.engine == "mermaid", "\(finding)")
                continue
            }
            // The list says which regions have to be there. It is checked and has nothing to draw.
            if finding.type == "fields/tile-map/tile-grid-map", finding.path == "context/regions" { continue }
            // They belong to the contract of the diagram in the figure, and its own projection checks them.
            if finding.type == "composition/editorial/composition.message-figure", finding.path == "data/*/diagram/parameters" { continue }
            let specimen = try #require(projector.catalog.specimens(for: ProfileSelector(finding.type)!).first)
            let recorded = index.missing(specimen, engine: finding.engine).contains { entry in
                let option = entry.option.split(separator: "=")[0]
                return option == finding.path || finding.path.hasPrefix(option + "/")
            }
            #expect(recorded, "\(finding.type) on \(finding.engine) leaves out \(finding.path): draw it, or record it in left-out-options.json")
        }
        // A recipe that draws a member now has no entry any more. What another package starts to draw is no failure here.
        for entry in index.leftOut where entry.engine != "graph-graphics" && !entry.option.contains("=") {
            let drawn = found.first { entry.covers($0.type) && $0.engine == entry.engine && $0.path == entry.option && $0.outcome == .drawn }
            // A partial entry says that something is missing from what the recipe draws.
            #expect((drawn != nil) == (entry.isPartial == true), "\(entry.type) on \(entry.engine) and \(entry.option): left-out-options.json says something else than the drawing")
        }
    }

    @Test func everyTypeWithARecipeIsRecorded() throws {
        let known = try OptionIndex.bundled().known
        for specimen in projector.catalog.specimens where !projector.recipes.engines(for: specimen.id).isEmpty {
            let recorded = try #require(known.types[specimen.selector.description], "\(specimen.selector): run tools/record_options.py")
            // Swift and the script walk a contract alike. A newer catalogue may have more.
            let members = OptionIndex.members(specimen)
            for (path, values) in recorded { #expect(members[path].map { $0.isSuperset(of: values) } == true, "\(specimen.selector) \(path)") }
        }
    }

    private func input(_ id: String, _ change: (inout [String: JSONValue]) -> Void) throws -> ProjectionInput {
        let specimen = try #require(projector.catalog.specimen(id))
        var parts = ["data": specimen.example.data, "context": specimen.example.context ?? .object([:]), "parameters": specimen.example.parameters ?? .object([:])]
        change(&parts)
        return ProjectionInput(selector: specimen.selector, data: parts["data"]!, context: parts["context"], parameters: parts["parameters"], theme: ["theme": "editorial"])
    }

    private func refused(_ input: ProjectionInput, _ engine: String) async -> [OptionFinding] {
        do { _ = try await projector.project(input, engine: engine) } catch ProjectionError.optionsNotDrawn(let found) { return found } catch { Issue.record(error) }
        return []
    }

    /// Whether a recipe is recorded as leaving an option out. Once it draws the option, the tests below expect it in the source.
    private func isLeftOut(_ option: String, of id: String, on engine: String) throws -> Bool {
        let specimen = try #require(projector.catalog.specimen(id))
        return try OptionIndex.bundled().missing(specimen, engine: engine).contains { $0.option == option }
    }

    @Test(arguments: ["equal-points", "argument-steps"])
    func aPictureIsDrawnOrRefused(id: String) async throws {
        let plain = try input(id) { _ in }
        #expect(try await projector.project(plain, engine: "composition-graphics").leftOut.isEmpty)
        let pictured = try input(id) { $0["data"] = OptionProbe.edit($0["data"]!, ["*", "icon"][...], only: 1) { _ in .string("leaf") } }
        guard try isLeftOut("data/*/icon", of: id, on: "composition-graphics") else {
            #expect(try await projector.project(pictured, engine: "composition-graphics").request.source.contains(#""leaf""#))
            return
        }
        let found = await refused(pictured, "composition-graphics")
        #expect(found.map(\.path) == ["data[1].icon"] && found.first?.option == "data/*/icon" && found.first?.engines == [])
        #expect(try projector.undrawnOptions(pictured, engine: "composition-graphics") == found)
    }

    @Test(arguments: ["composition-graphics", "plot"])
    func circlesInATableAreDrawnOrRefused(engine: String) async throws {
        func table(_ display: String) throws -> ProjectionInput {
            try input("typed-data-table") { parts in
                parts["data"] = .array([.object(["cells": .array([.string("Berlin"), .number(3)])])])
                parts["context"] = .object(["columns": .array([
                    .object(["name": .string("City"), "type": .string("text")]),
                    .object(["name": .string("Fit"), "type": .string("number"), "display": .string(display)]),
                ])])
            }
        }
        #expect(try await projector.project(table("value"), engine: engine).leftOut.isEmpty)
        guard try isLeftOut("context/columns/*/display=filledCircle", of: "typed-data-table", on: engine) else {
            // Observable Plot has no circles, whoever refuses them.
            if engine == "plot" { await #expect(throws: ProjectionError.self) { _ = try await projector.project(table("filledCircle"), engine: engine) } } else {
                #expect(try await projector.project(table("filledCircle"), engine: engine).request.source.contains("filledCircle"))
            }
            return
        }
        #expect(await refused(try table("filledCircle"), engine).map(\.path) == ["context.columns[1].display"])
    }

    /// The payload is right without them, so the drawing goes ahead and says what is missing.
    @Test func whatChangesOnlyTheLookIsNoted() async throws {
        let map = try input("geographic-point-map") { _ in }
        let drawn = try await projector.project(map, engine: "cartography")
        #expect(drawn.leftOut.map(\.path) == ["context.outlines"] && drawn.leftOut.first?.engines == ["plot"])
        #expect(drawn.leftOut.first?.message.hasPrefix("cartography draws only part of this.") == true)
        #expect(try await projector.project(map, engine: "plot").leftOut.isEmpty)
        for engine in ["chart-graphics", "mermaid"] {
            #expect(try await projector.project(input("ordered-event-timeline") { _ in }, engine: engine).leftOut.isEmpty)
        }
        let half = try input("calendar.month-grid") { $0["parameters"] = .object(["width": .number(400)]) }
        let calendar = try await projector.project(half, engine: "temporal-graphics")
        #expect(calendar.leftOut.map(\.path) == ["parameters.width"] && calendar.request.chartSize == nil)
    }

    /// A catalogue of the same major version can add optional members and listed values. A recipe that has never seen them
    /// must not draw as if nothing was there.
    @Test func whatANewerCatalogueAddsIsRefused() async throws {
        var newer = projector
        let place = try #require(newer.catalog.specimens.firstIndex { $0.id == "control-flow" })
        func add(_ name: String, _ schema: String, at path: [String], to root: inout JSONValue) throws {
            let member = try JSONValue(json: schema)
            root = try #require(OptionProbe.edit(root, (path + ["properties", name])[...]) { _ in member })
        }
        let text = #"{"type": "string"}"#
        var context = try #require(newer.catalog.specimens[place].input.contextSchema)
        try add("sites", #"{"type": "array", "items": {"type": "object", "required": ["site"], "properties": {"site": \#(text), "label": \#(text)}}}"#, at: [], to: &context)
        try add("site", text, at: ["properties", "nodes", "items"], to: &context)
        newer.catalog.specimens[place].input.contextSchema = context
        let placed = try input("control-flow") { parts in
            parts["context"] = OptionProbe.edit(parts["context"]!, ["nodes", "*", "site"][...], only: 0) { _ in .string("Office") }
            parts["context"] = OptionProbe.edit(parts["context"]!, ["sites"][...]) { _ in .array([.object(["site": .string("Office"), "label": .string("The office")])]) }
        }
        for engine in ["mermaid", "graphviz", "graph-graphics"] {
            await #expect("\(engine)") {
                _ = try await newer.project(placed, engine: engine)
            } throws: { error in
                guard case ProjectionError.optionsNotDrawn(let found) = error else { return false }
                return found.map(\.path) == ["context.nodes[0].site", "context.sites"] && found.allSatisfy { $0.engines.isEmpty && $0.message.contains("Swift-Diagram-Catalog") }
            }
            #expect(try await newer.project(input("control-flow") { _ in }, engine: engine).leftOut.isEmpty)
            // An empty list says nothing, so nothing gets lost.
            let empty = try input("control-flow") { $0["context"] = OptionProbe.edit($0["context"]!, ["sites"][...]) { _ in .array([]) } }
            #expect(try newer.undrawnOptions(empty, engine: engine).isEmpty)
        }
    }

    @Test func aListedValueOfANewerCatalogueIsRefused() throws {
        var index = try OptionIndex.bundled()
        let specimen = try #require(projector.catalog.specimen("equal-points"))
        let selector = specimen.selector.description
        index.known.types[selector]?["parameters/arrangement"] = ["columns", "grid"]
        #expect(index.missing(specimen, engine: "composition-graphics").map(\.option).contains("parameters/arrangement=rows"))
        #expect(OptionIndex.first("parameters/arrangement=rows", in: .object(["arrangement": .string("rows")])) == "parameters.arrangement")
        #expect(OptionIndex.first("parameters/arrangement=rows", in: .object(["arrangement": .string("grid")])) == nil)
        #expect(OptionIndex.first("data/*/icon", in: .array([.object([:]), .object(["icon": .null])])) == nil)
    }

    /// Nobody but its author knows what a recipe of one's own draws.
    @Test func recipesOfYourOwnAreNotChecked() async throws {
        var own = projector
        own.recipes.add(try Recipe(specimen: "equal-points", engine: "composition-graphics", source: "{{ data | to_json }}"))
        let pictured = try input("equal-points") { $0["data"] = OptionProbe.edit($0["data"]!, ["*", "icon"][...]) { _ in .string("leaf") } }
        #expect(try await own.project(pictured, engine: "composition-graphics").request.source.contains("leaf"))
    }
}
