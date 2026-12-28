// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Diagrams
import Foundation
import Liquid
import Testing
@testable import DiagramProjection

/// A cancelled projection throws `CancellationError`, never a template error
/// that carries the cancellation as text.
@Suite struct ProjectionCancellationTests {
    /// Cancellation that reaches the recipe's render keeps its type.
    @Test func cancelledRenderStaysCancelled() async throws {
        let template = try LiquidTemplate("{{ name }}")
        let context = LiquidObject([.init("name", .string("North"))])
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await Projector.render(template, context: context)
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    /// A render that fails for its own reason still names the template.
    @Test func brokenRecipeIsATemplateError() async throws {
        let template = try LiquidTemplate("{{ name | no_such_filter }}")
        await #expect {
            try await Projector.render(template, context: LiquidObject([]))
        } throws: { error in
            guard case ProjectionError.template = error else { return false }
            return true
        }
    }

    /// A whole projection cancelled before it starts ends cancelled.
    @Test func cancelledProjectionStaysCancelled() async throws {
        let task = Task {
            let projector = try Projector.bundled()
            let selector = try #require(ProfileSelector("keyed-measures/bar/grouped-column"))
            let specimen = try #require(projector.catalog.specimens(for: selector).first)
            let input = ProjectionInput(
                selector: selector,
                data: .array([.object(["category": .string("North"), "segment": .string("Direct"), "value": .number(1)])]),
                context: .object(["unit": .string("count"), "categoryOrder": .array([.string("North")]),
                                  "segmentOrder": .array([.string("Direct")])]),
                parameters: specimen.example.parameters)
            withUnsafeCurrentTask { $0?.cancel() }
            _ = try await projector.project(input, engine: "vega-lite")
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}
