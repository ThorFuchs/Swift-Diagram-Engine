// SPDX-License-Identifier: Apache-2.0
import Foundation
import Testing
@testable import DiagramCatalog

/// What the schema can't say about the bins of a histogram.
@Suite struct HistogramRulesTests {
    let catalog: Catalog

    init() throws {
        catalog = try Catalog.bundled()
    }

    func check(_ edges: [(Double, Double)]) throws -> SemanticCheck {
        let specimen = try #require(catalog.specimen("prebinned-frequency"))
        let rows = edges.map { JSONValue.object(["lower": .number($0.0), "upper": .number($0.1), "count": .number(1)]) }
        return catalog.checkSemantics(data: .array(rows), context: specimen.example.context, for: specimen)
    }

    @Test func theExampleFollowsTheRules() throws {
        let specimen = try #require(catalog.specimen("prebinned-frequency"))
        #expect(catalog.checkSemantics(data: specimen.example.data, context: specimen.example.context, for: specimen)
            == SemanticCheck(coverage: .checked, diagnostics: []))
    }

    @Test(arguments: [
        ([(0, 1)], [], []),
        ([(-20, -10), (-10, 0), (0, 10)], [], []),
        ([(1, 1)], [.contradiction], ["data[0]"]),
        ([(0, 1), (2, 1), (2, 3)], [.contradiction], ["data[1]"]),
        ([(10, 20), (0, 10)], [.outOfOrder], ["data[1].lower"]),
        ([(0, 10), (5, 15)], [.outOfOrder], ["data[1].lower"]),
        ([(0, 10), (20, 30)], [.incompleteRange], ["data[1].lower"]),
        ([(0, 10), (10, 30), (30, 40)], [.contradiction], ["data[1]"]),
    ] as [([(Double, Double)], [SemanticDiagnostic.Kind], [String])])
    func binsAreOrderedContiguousAndEquallyWide(edges: [(Double, Double)], kinds: [SemanticDiagnostic.Kind],
                                                paths: [String]) throws {
        let found = try check(edges)
        #expect(found.coverage == .checked)
        #expect(found.violations.map(\.kind) == kinds)
        #expect(found.violations.map(\.path) == paths)
        #expect(found.violations.allSatisfy { !$0.message.isEmpty && !$0.suggestion.isEmpty })
    }

    /// Edges of decimal bins are rounded: 0.1 + 0.2 isn't 0.3.
    @Test func roundedEdgesAreEqual() throws {
        func edges(_ count: Int, from start: Double) -> [(Double, Double)] {
            (0..<count).map { index in
                let lower: Double = start + Double(index) * 0.1
                return (lower, lower + 0.1)
            }
        }
        let computed = edges(200, from: 0)
        let rounded = (1..<200).filter { computed[$0].0 != computed[$0 - 1].1 }
        #expect(!rounded.isEmpty, "some edges differ in their last digit")
        #expect(try check(computed).diagnostics.isEmpty)
        #expect(try check(edges(20, from: 1e9)).diagnostics.isEmpty)
        #expect(try check([(0, 0.1), (0.1001, 0.2001)]).violations.map(\.kind) == [.incompleteRange])
    }
}
