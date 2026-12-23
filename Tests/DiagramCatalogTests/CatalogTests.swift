// SPDX-License-Identifier: Apache-2.0
import Diagrams
import Testing
@testable import DiagramCatalog

private let bundled = Result { try Catalog.bundled() }

@Suite struct CatalogTests {
    let catalog: Catalog

    init() throws {
        catalog = try bundled.get()
    }

    /// X06 plus the Typography W1 overlay (catalog/typography-w1): one model,
    /// two families, two profiles, one engine and two specimens.
    @Test func censusMatchesX06SummaryAndOverlays() {
        #expect(catalog.semanticModels.count == 12 + 1)
        #expect(catalog.models.count - catalog.semanticModels.count == 3, "accounting lanes")

        let semanticFamilies = catalog.semanticModels.flatMap(\.families)
        #expect(semanticFamilies.count == 130 + 2, "scoped family placements")
        #expect(Set(semanticFamilies.map(\.id)).count == 122 + 2, "distinct family IDs")

        let semanticProfiles = semanticFamilies.flatMap(\.profiles)
        #expect(semanticProfiles.count == 294 + 2)
        #expect(Set(semanticProfiles.map(\.id)).count == 292 + 2)
        #expect(catalog.selectors.count == 307 + 2, "296 semantic + 13 auxiliary placements")

        #expect(catalog.engines.count == 10 + 1)
        #expect(catalog.specimens.count == 143 + 2)
    }

    @Test func typographySpecimensAreTheirProfiles() throws {
        let engine = try #require(catalog.engines.first { $0.id == "typography-graphics" })
        #expect(engine.language == DiagramLanguage(id: "typography"))
        #expect(catalog.engine(for: DiagramLanguage(id: "typography")!)?.id == "typography-graphics")
        for (selector, data) in [("type-design/glyph-geometry/typography.geometry.glyph-anatomy", "glyph"),
                                 ("type-design/glyph-repertoire/typography.repertoire.glyph-grid", "scalars")] {
            let selector = try #require(ProfileSelector(selector))
            let profile = try #require(catalog.profile(selector))
            #expect(profile.engines == ["typography-graphics"])
            let specimen = try #require(catalog.specimens(for: selector).first)
            #expect(specimen.id == selector.profile && specimen.input.contextSchema == nil)
            #expect(specimen.example.data[data] != nil && specimen.example.data["font"]?["sha256"] != nil)
            #expect(specimen.parameters.schema["properties"]?["style"] == nil)
        }
    }

    /// catalog/input-roles classifies every field and parameter.
    @Test func everyFieldAndParameterHasAMeaning() throws {
        for specimen in catalog.specimens {
            let schema = specimen.input.dataSchema
            let record = schema["items"] ?? schema
            let shapes = record["oneOf"]?.arrayValue ?? record["anyOf"]?.arrayValue ?? [record]
            let fields = Set(shapes.flatMap { ($0["properties"]?.objectValue ?? [:]).keys })
            #expect(Set(specimen.input.roles.map(\.name)) == fields, "\(specimen.id)")
            let context = specimen.input.contextSchema?["properties"]?.objectValue ?? [:]
            for role in specimen.input.roles {
                for member in [role.unit, role.order].compactMap({ $0 }) {
                    #expect(context[member] != nil, "\(specimen.id).\(role.name)")
                }
            }
            let settings = specimen.parameters.schema["anyOf"]?.arrayValue ?? [specimen.parameters.schema]
            let parameters = Set(settings.flatMap { ($0["properties"]?.objectValue ?? [:]).keys })
            #expect(Set(specimen.parameters.options).union(specimen.parameters.presentation.values) == parameters, "\(specimen.id)")
            #expect(Set(specimen.parameters.options).isDisjoint(with: specimen.parameters.presentation.values), "\(specimen.id)")
        }
        let grouped = try #require(catalog.specimen("grouped-column"))
        #expect(grouped.role("value") == DataRole(name: "value", kind: .measure, scale: .quantitative, required: true, unit: "unit", order: nil))
        #expect(grouped.role("segment")?.order == "segmentOrder")
        #expect(catalog.specimen("sample-frequency-histogram")?.parameters.options == ["thresholds"])
    }

    @Test func selectorsAreUniqueAndRoundTrip() {
        let selectors = catalog.selectors
        #expect(Set(selectors).count == selectors.count)
        for selector in selectors {
            #expect(ProfileSelector(selector.description) == selector)
        }
        #expect(ProfileSelector("bar/vertical-category-column") == nil)
        #expect(ProfileSelector("a//b") == nil)
    }

    @Test func bareProfileIDsCanBeAmbiguous() {
        #expect(Set(catalog.selectors(forProfileID: "point-interval-estimate").map(\.description))
            == ["keyed-measures/dot/point-interval-estimate", "sample-populations/estimate-interval/point-interval-estimate"])
        #expect(catalog.selectors(forProfileID: "directional-frequency-rose").count == 2)
    }

    @Test func everySpecimenResolvesToItsProfileAndModel() {
        for specimen in catalog.specimens {
            #expect(catalog.profile(specimen.selector) != nil, "\(specimen.id) → \(specimen.selector)")
            #expect(specimen.selector.model == specimen.binding.primaryModel, "\(specimen.id)")
            #expect(specimen.selector.profile == specimen.id)
        }
    }

    @Test func everyEngineReferenceIsInScope() throws {
        let engines = Set(catalog.engines.map(\.id))
        for selector in catalog.selectors {
            let profile = try #require(catalog.profile(selector))
            for engine in profile.engines {
                #expect(engines.contains(engine), "\(selector) names unknown engine \(engine)")
            }
        }
        #expect(!catalog.selectors(realizableBy: "graphviz").isEmpty)
        #expect(!catalog.selectors(realizableBy: "temporal-graphics").isEmpty)
    }

    @Test func everyRenderableLanguageHasACatalogueEngine() throws {
        for language in DiagramLanguage.known {
            let engine = try #require(catalog.engine(for: language), "\(language)")
            #expect(engine.language == language)
        }
        // Observable Plot's language comes from Swift-Plot, so DiagramLanguage.known doesn't list it.
        let plot = try #require(DiagramLanguage(id: "observable-plot"))
        #expect(catalog.engine(for: plot)?.id == "plot")
        // Likewise the typography language comes from Swift-Typography-Graphics.
        #expect(catalog.engines.compactMap(\.language).count == DiagramLanguage.known.count + 2)
        #expect(catalog.engines.first { $0.id == "temporal-graphics" }?.language == nil)
    }

    @Test func everyExampleSatisfiesItsSchemas() {
        for specimen in catalog.specimens {
            let violations = catalog.validate(
                data: specimen.example.data,
                context: specimen.example.context,
                parameters: specimen.example.parameters,
                for: specimen
            )
            #expect(violations == [], "\(specimen.id)")
        }
    }

    @Test func invalidPayloadsAreRejected() throws {
        let specimen = try #require(catalog.specimen("sampled-contours"))
        #expect(specimen.selector.description == "fields/contour/sampled-contours")

        let missing = catalog.validate(data: try JSONValue(json: #"[{"x": 0, "y": 0}]"#), for: specimen)
        #expect(missing.contains(SchemaViolation(path: "data[0]", message: "missing required property value")), "\(missing)")

        let wrongType = catalog.validate(data: try JSONValue(json: #"[{"x": "a", "y": 0, "value": 1}]"#), for: specimen)
        #expect(wrongType.contains { $0.path == "data[0].x" }, "\(wrongType)")

        let extra = catalog.validate(data: try JSONValue(json: #"[{"x": 0, "y": 0, "value": 1, "z": 2}]"#), for: specimen)
        #expect(extra.contains(SchemaViolation(path: "data[0].z", message: "property not allowed")), "\(extra)")

        let empty = catalog.validate(data: .array([]), for: specimen)
        #expect(empty.contains { $0.path == "data" }, "\(empty)")

        let badParameter = catalog.validate(
            data: specimen.example.data,
            context: specimen.example.context,
            parameters: try JSONValue(json: #"{"width": 0, "thresholdCount": 0}"#),
            for: specimen
        )
        #expect(Set(badParameter.map(\.path)) == ["parameters.width", "parameters.thresholdCount"])

        let noContext = catalog.validate(data: specimen.example.data, for: specimen)
        #expect(noContext.contains(SchemaViolation(path: "context", message: "missing required property xUnit")))
    }

    @Test func validatorKeywords() throws {
        let schema = try JSONValue(json: #"""
        {"type": "array", "prefixItems": [{"const": "a"}, {"type": "integer"}], "maxItems": 2, "uniqueItems": true,
         "items": {"enum": ["x"]}}
        """#)
        #expect(SchemaValidator.validate(try JSONValue(json: #"["a", 2]"#), against: schema) == [])
        #expect(SchemaValidator.validate(try JSONValue(json: #"["a", 2.5]"#), against: schema).map(\.path) == ["$[1]"])
        #expect(SchemaValidator.validate(try JSONValue(json: #"["b", 1, "x"]"#), against: schema).count == 2)

        let oneOf = try JSONValue(json: #"{"oneOf": [{"type": "string"}, {"type": "number", "exclusiveMaximum": 3}]}"#)
        #expect(SchemaValidator.validate(.number(2), against: oneOf) == [])
        #expect(SchemaValidator.validate(.number(3), against: oneOf).count == 1)

        let anyOf = try JSONValue(json: #"{"anyOf": [{"type": "string", "pattern": "^U\\+[0-9A-F]{4}$", "maxLength": 6}, {"type": "integer"}]}"#)
        #expect(SchemaValidator.validate(.string("U+0041"), against: anyOf) == [])
        #expect(SchemaValidator.validate(.number(7), against: anyOf) == [])
        #expect(SchemaValidator.validate(.string("U+041"), against: anyOf).count == 1)
        #expect(SchemaValidator.validate(.string("xU+0041"), against: anyOf).count == 1, "anchored by the pattern itself")
        let unanchored = try JSONValue(json: #"{"type": "string", "pattern": "[0-9]", "maxLength": 3}"#)
        #expect(SchemaValidator.validate(.string("a1"), against: unanchored) == [], "a match anywhere, as in ECMA-262")
        #expect(SchemaValidator.validate(.string("abcd"), against: unanchored).count == 2)
    }

    @Test func styleComesFromDesignTokens() throws {
        let theme = try DTCGResolver.candidate().resolve(context: ["theme": "midnight"])
        let roles = try StyleBindings.candidate()
        #expect(roles.categoricalPalette(in: theme).count == 3)
    }
}
