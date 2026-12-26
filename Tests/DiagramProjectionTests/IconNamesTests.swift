// SPDX-License-Identifier: Apache-2.0
import CompositionLayout
import DiagramCatalog
import JSON
import Testing
@testable import DiagramProjection

private let projectorResult = Result { try Projector.bundled() }

struct IconNamesTests {
    /// The list and the renderer have to agree, or a report is missing or wrong.
    /// After a change of the renderer's icons, run `tools/build_icon_names.py`.
    @Test func theListAgreesWithTheRenderer() throws {
        let icons = try IconNames.bundled()
        #expect(icons.names.count > 200 && !icons.prefixes.isEmpty)
        for name in icons.names { #expect(IconCatalog.icon(named: name).isKnown, "\(name)") }
        for prefix in icons.prefixes { #expect(IconCatalog.icon(named: prefix + "zzz").isKnown, "\(prefix)") }
        for name in ["leaf", "gear-wheel", "", "lucide:", "Users", " users ", "lucide:users", "LUCIDE:leaf", "file-music", "Größe"] {
            #expect(icons.contains(name) == IconCatalog.icon(named: name).isKnown, "\(name)")
        }
    }

    @Test(arguments: [
        ("equal-points", #"[{"point": "A", "icon": "users"}, {"point": "B", "icon": "leaf"}, {"point": "C"}]"#, "{}"),
        ("argument-steps", #"[{"step": "A", "icon": "calendar"}, {"step": "B", "icon": "leaf"}]"#, "{}"),
    ])
    func anUnknownIconIsReported(id: String, data: String, context: String) async throws {
        let projection = try await project(id, data: data, context: context)
        #expect(projection.openQuestions.map(\.kind) == [.unknownIcon])
        let question = try #require(projection.openQuestions.first)
        #expect(question.path == "data[1].icon" && question.message.contains("'leaf'"))
        #expect(question.severity == .missingInformation)
    }

    /// The hub's example with one icon exchanged.
    @Test func anUnknownIconOfASpokeIsReported() async throws {
        let specimen = try #require(try projectorResult.get().catalog.specimens.first { $0.id == "hub-and-spokes" })
        var rows = try #require(specimen.example.data.arrayValue)
        #expect(try IconNames.bundled().unknown(in: .array(rows)).isEmpty)
        var last = try #require(rows.last?.objectValue)
        last["icon"] = .string("leaf")
        rows[rows.count - 1] = .object(last)
        let input = ProjectionInput(selector: specimen.selector, data: .array(rows), context: specimen.example.context)
        let projection = try await projectorResult.get().project(input, engine: "composition-graphics")
        #expect(projection.openQuestions.map(\.path) == ["data[\(rows.count - 1)].icon"])
    }

    private func project(_ id: String, data: String, context: String) async throws -> Projection {
        let projector = try projectorResult.get()
        let specimen = try #require(projector.catalog.specimens.first { $0.id == id })
        let input = ProjectionInput(selector: specimen.selector, data: try JSONValue(json: data), context: try JSONValue(json: context))
        return try await projector.project(input, engine: "composition-graphics")
    }
}
