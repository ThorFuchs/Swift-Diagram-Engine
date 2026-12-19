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

    @Test func censusMatchesX06Summary() {
        #expect(catalog.semanticModels.count == 12)
        #expect(catalog.models.count - catalog.semanticModels.count == 3, "accounting lanes")

        let semanticFamilies = catalog.semanticModels.flatMap(\.families)
        #expect(semanticFamilies.count == 130, "scoped family placements")
        #expect(Set(semanticFamilies.map(\.id)).count == 122, "distinct family IDs")

        let semanticProfiles = semanticFamilies.flatMap(\.profiles)
        #expect(semanticProfiles.count == 294)
        #expect(Set(semanticProfiles.map(\.id)).count == 292)
        #expect(catalog.selectors.count == 307, "294 semantic + 13 auxiliary placements")

        #expect(catalog.engines.count == 10)
        #expect(catalog.specimens.count == 143)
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
        #expect(catalog.engines.compactMap(\.language).count == DiagramLanguage.known.count + 1)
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
    }

    @Test func styleComesFromDesignTokens() throws {
        let theme = try DTCGResolver.candidate().resolve(context: ["theme": "midnight"])
        let roles = try StyleBindings.candidate()
        #expect(roles.categoricalPalette(in: theme).count == 3)
    }
}
