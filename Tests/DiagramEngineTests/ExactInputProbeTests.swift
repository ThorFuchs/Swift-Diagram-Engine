// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramProjection
import Diagrams
import Foundation
import JSON
import Testing

/// Probes of the exact-input contract of ADR 0001 against the projection
/// path as migrated. Tests marked *gap* pin the loss in the `JSONValue` path,
/// which the exact path (``ExactProjectionInput``) reports by field.
@Suite struct ExactInputProbeTests {
    static let identifier = "9007199254740993"
    static let decimal = "0.10000000000000000001"
    static let payload = #"{"id": 9007199254740993, "value": 0.10000000000000000001}"#

    /// Swift-JSON keeps both numbers exactly, with their spelling, and
    /// refuses an inexact conversion to Double.
    @Test func swiftJSONKeepsExactNumbers() throws {
        let object = try #require(try JSON.parse(Self.payload).objectValue)
        let id = try #require(object["id"]?.numberValue)
        let value = try #require(object["value"]?.numberValue)
        #expect(id.originalLexeme == Self.identifier)
        #expect(value.originalLexeme == Self.decimal)
        #expect(try id.integer(as: Int64.self) == 9_007_199_254_740_993)
        #expect(throws: (any Error).self) { try id.doubleValue(policy: .exact) }
        #expect(throws: (any Error).self) { try value.doubleValue(policy: .exact) }
    }

    /// Gap: the catalogue's `JSONValue` (Swift-DesignTokens) stores numbers
    /// as Double, so both values change before validation.
    @Test func gapCatalogValuesRoundToDouble() throws {
        let value = try JSONValue(json: Self.payload)
        #expect(value["id"] == .number(9_007_199_254_740_992))
        #expect(value["value"] == .number(0.1))
    }

    /// The `JSONValue` entry point still rounds silently; callers that need
    /// exact data use ``ExactProjectionInput`` (below).
    @Test func gapProjectionDropsDigitsSilently() async throws {
        let projector = try Projector.bundled()
        let selector = try #require(ProfileSelector("keyed-measures/bar/grouped-column"))
        let specimen = try #require(projector.catalog.specimens(for: selector).first)
        for exact in [Self.identifier, Self.decimal] {
            let data = try JSONValue(json: #"[{"category": "North", "segment": "Direct", "value": \#(exact)}]"#)
            let context = try JSONValue(json: #"{"unit": "count", "categoryOrder": ["North"], "segmentOrder": ["Direct"]}"#)
            let input = ProjectionInput(selector: selector, data: data, context: context,
                                        parameters: specimen.example.parameters)
            let source = try await projector.project(input, engine: "vega-lite").request.source
            #expect(!source.contains(exact), "gap closed for \(exact): flip this probe")
        }
    }

    /// The exact entry point names each field instead of rounding it.
    @Test func exactProjectionReportsTheFieldPath() async throws {
        let projector = try Projector.bundled()
        let selector = try #require(ProfileSelector("keyed-measures/bar/grouped-column"))
        let context = #"{"unit": "count", "categoryOrder": ["North"], "segmentOrder": ["Direct"]}"#
        for exact in [Self.identifier, Self.decimal] {
            let input = try ExactProjectionInput(
                selector: selector, data: #"[{"category": "North", "segment": "Direct", "value": \#(exact)}]"#,
                context: context)
            do {
                _ = try await projector.project(input, engine: "vega-lite")
                Issue.record("\(exact) projected without a report")
            } catch let error as ExactPayloadError {
                #expect(error.issues.count == 1)
                guard case .roundedNumber(let path, let original, _) = error.issues.first else { continue }
                #expect(path == "data[0].value")
                #expect(original == exact)
            }
        }
        // A policy that permits rounding of data values projects the nearest value.
        let permitted = try ExactProjectionInput(
            selector: selector, data: #"[{"category": "North", "segment": "Direct", "value": \#(Self.decimal)}]"#,
            context: context, precision: PrecisionPolicy(roundingAllowed: ["data["]))
        let source = try await projector.project(permitted, engine: "vega-lite").request.source
        #expect(source.contains("0.1") && !source.contains(Self.decimal))
        // Exactly representable numbers pass under the exact policy.
        let plain = try ExactProjectionInput(
            selector: selector, data: #"[{"category": "North", "segment": "Direct", "value": 0.5}]"#, context: context)
        _ = try await projector.project(plain, engine: "vega-lite")
    }

    /// Canonically equivalent keys are reported, not merged.
    @Test func exactLoweringReportsEquivalentKeys() throws {
        let text = "{\"caf\u{E9}\": 1, \"cafe\u{301}\": 2}"
        let (_, issues) = ExactPayload.lower(try JSON.parse(text), at: "context")
        #expect(issues.count == 1)
        guard case .equivalentKeys(let path, let keys) = issues.first else { Issue.record("\(issues)"); return }
        #expect(path == "context.caf\u{E9}" || path == "context.cafe\u{301}")
        #expect(keys.count == 2 && Set(keys.map { Array($0.utf8) }).count == 2)
    }

    /// Identifiers sent as schema-typed strings survive the whole path
    /// today: the route ADR 0001 prescribes for identifiers.
    @Test func stringIdentifiersSurviveProjection() async throws {
        let projector = try Projector.bundled()
        let selector = try #require(ProfileSelector("keyed-measures/bar/grouped-column"))
        let specimen = try #require(projector.catalog.specimens(for: selector).first)
        let data = try JSONValue(json: #"[{"category": "9007199254740993", "segment": "Direct", "value": 1}]"#)
        let context = try JSONValue(json: #"{"unit": "count", "categoryOrder": ["9007199254740993"], "segmentOrder": ["Direct"]}"#)
        let input = ProjectionInput(selector: selector, data: data, context: context, parameters: specimen.example.parameters)
        let source = try await projector.project(input, engine: "vega-lite").request.source
        #expect(source.contains("\"\(Self.identifier)\""))
    }

    /// Gap: keys that differ in UTF-8 but are canonically equivalent
    /// (precomposed and decomposed é) collapse in `JSONValue`, a Swift
    /// dictionary; Swift-JSON keeps both members.
    @Test func gapCanonicallyEquivalentKeysCollapse() throws {
        let text = "{\"caf\u{E9}\": 1, \"cafe\u{301}\": 2}"
        let exact = try #require(try JSON.parse(text).objectValue)
        #expect(exact.count == 2)
        let catalog = try JSONValue(json: text)
        #expect(catalog.objectValue?.count == 1)
    }

    /// Missing, null and empty string are three different violations, each
    /// with its field path.
    @Test func missingNullAndEmptyAreDistinct() throws {
        let catalog = try Catalog.bundled()
        let selector = try #require(ProfileSelector("keyed-measures/bar/grouped-column"))
        let specimen = try #require(catalog.specimens(for: selector).first)
        func violations(_ item: String) throws -> [SchemaViolation] {
            catalog.validate(data: try JSONValue(json: "[\(item)]"), context: specimen.example.context,
                             parameters: specimen.example.parameters, for: specimen)
        }
        let missing = try violations(#"{"category": "North", "segment": "Direct"}"#)
        let null = try violations(#"{"category": "North", "segment": "Direct", "value": null}"#)
        let empty = try violations(#"{"category": "", "segment": "Direct", "value": 1}"#)
        #expect(missing.count == 1 && null.count == 1 && empty.count == 1, "\(missing) \(null) \(empty)")
        #expect(Set([missing.first?.message, null.first?.message, empty.first?.message]).count == 3)
        #expect(null.first?.path == "data[0].value")
        #expect(empty.first?.path == "data[0].category")
        Evidence.note("violations: missing=\(missing) null=\(null) empty=\(empty)")
    }
}
