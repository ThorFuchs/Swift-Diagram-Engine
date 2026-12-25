// SPDX-License-Identifier: Apache-2.0
import Diagrams
import Testing
@testable import DiagramCatalog

/// Read once: every case of a test has a suite value of its own.
let bundled = Result { try Catalog.bundled() }

@Suite struct CatalogTests {
    let catalog: Catalog

    init() throws {
        catalog = try bundled.get()
    }

    /// X06 plus the Typography W1 overlay (catalog/typography-w1): one model,
    /// two families, two profiles, one engine and two specimens. The portfolio
    /// overlay adds composition (11 families, 29 profiles), 23 typography
    /// profiles in four new families, three engines, and four profiles (two of
    /// them in new families) beside those of X06.
    @Test func censusMatchesX06SummaryAndOverlays() {
        #expect(catalog.semanticModels.count == 12 + 1 + 1)
        #expect(catalog.models.count - catalog.semanticModels.count == 3, "accounting lanes")

        let semanticFamilies = catalog.semanticModels.flatMap(\.families)
        #expect(semanticFamilies.count == 130 + 2 + 15 + 2, "scoped family placements")
        #expect(Set(semanticFamilies.map(\.id)).count == 122 + 2 + 15 + 2, "distinct family IDs")

        let semanticProfiles = semanticFamilies.flatMap(\.profiles)
        #expect(semanticProfiles.count == 294 + 2 + 52 + 4)
        #expect(Set(semanticProfiles.map(\.id)).count == 292 + 2 + 52 + 4)
        #expect(catalog.selectors.count == 307 + 2 + 52 + 4, "352 semantic + 13 auxiliary placements")

        #expect(catalog.engines.count == 10 + 1 + 3)
        #expect(catalog.specimens.count == 143 + 2 + 25 + 43 + 28 + 22 + 10 + 29 + 23 + 23 + 4)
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

    /// Lookups use an index. It has to follow a changed list of specimens.
    @Test func lookupsFindWhatTheListHolds() throws {
        func check(_ catalog: Catalog) {
            for specimen in self.catalog.specimens {
                #expect(catalog.specimen(specimen.id)?.selector == catalog.specimens.first { $0.id == specimen.id }?.selector)
                #expect(catalog.specimens(for: specimen.selector).map(\.id)
                    == catalog.specimens.filter { $0.selector == specimen.selector }.map(\.id))
            }
        }
        check(catalog)
        var changed = catalog
        changed.specimens.removeFirst()
        changed.specimens.append(changed.specimens[3])
        check(changed)
    }

    /// The build derives realizations; these are the promises they make.
    @Test func realizationsAndExamplesMatchTheCatalogue() throws {
        let selectors = Set(catalog.selectors)
        let engines = Set(catalog.engines.map(\.id))
        #expect(catalog.realizations.allSatisfy { selectors.contains($0.type) && engines.contains($0.engine) })
        #expect(Set(catalog.realizations.map { "\($0.type) \($0.engine)" }).count == catalog.realizations.count)
        for entry in catalog.realizations {
            #expect(catalog.examples(of: entry.type).filter { $0.engine == entry.engine }.count == entry.examples, "\(entry)")
            if entry.route == .recipe { #expect(!catalog.specimens(for: entry.type).isEmpty, "\(entry)") }
        }
        #expect(catalog.examples.count >= 1222 && Set(catalog.examples.map(\.path)).count == catalog.examples.count)
        #expect(catalog.examples.allSatisfy { ($0.type == nil) != ($0.note == nil) })
        let grouped = try #require(ProfileSelector("keyed-measures/bar/grouped-column"))
        #expect(catalog.realizations(of: grouped).filter { $0.route == .recipe }.map(\.engine) == ["plot", "vega-lite", "echarts", "chart-graphics"])
        #expect(catalog.profile(grouped)?.name == "Grouped column")
    }

    /// Strict JSON Schema readers reject a schema with an empty description.
    @Test func descriptionsAreTexts() {
        func check(_ schema: JSONValue, in specimen: Specimen, areNames: Bool = false) {
            for (key, value) in schema.objectValue ?? [:] {
                if key == "description", !areNames { #expect(value.stringValue != nil, "\(specimen.id)") }
                check(value, in: specimen, areNames: key == "properties" && !areNames)
            }
            for item in schema.arrayValue ?? [] { check(item, in: specimen) }
        }
        for specimen in catalog.specimens {
            check(specimen.input.dataSchema, in: specimen)
            if let context = specimen.input.contextSchema { check(context, in: specimen) }
            check(specimen.parameters.schema, in: specimen)
        }
    }

    /// Swift-Diagram-Catalog can add types that this package doesn't know yet, but none may lose its contract.
    /// Swift-Diagram-Catalog names the types; this package's file holds no copy.
    @Test func namesComeFromSwiftDiagramCatalog() throws {
        let facts = try Catalog.decode(JSONValue.self, resource: "taxonomy")
        for model in facts["models"]?.arrayValue ?? [] where model["classification"]?.stringValue == "semantic-model" {
            for part in [model] + (model["families"]?.arrayValue ?? []).flatMap({ [$0] + ($0["profiles"]?.arrayValue ?? []) }) {
                #expect(part["name"] == nil && part["purpose"] == nil && part["relations"] == nil && part["selectionBoundary"] == nil, "\(part["id"]?.stringValue ?? "?")")
            }
        }
        let bars = try #require(catalog.model("keyed-measures"))
        #expect(bars.name == "Values & Keyed Measures" && bars.relations != nil && bars.selectionBoundary != nil)
        #expect(catalog.models.allSatisfy { !$0.name.isEmpty && $0.families.allSatisfy { !$0.name.isEmpty && $0.profiles.allSatisfy { !$0.purpose.isEmpty } } })
        #expect(throws: CatalogError.self, "a model that nobody names") { try Taxonomy.joined(facts, names: []) }
    }

    @Test func aTypeWithoutAContractIsNamed() {
        #expect(throws: CatalogError.self) { try Catalog.specimens(contracts: [:]) }
    }

    /// The contracts classify every field and parameter.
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
            // The second placement of a profile id has a specimen id of its own.
            let own = ["direction-bin-rose": "directional-frequency-rose", "group-interval-estimate": "point-interval-estimate"]
            #expect(specimen.selector.profile == (own[specimen.id] ?? specimen.id))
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
        #expect(catalog.engines.compactMap(\.language).count == DiagramLanguage.known.count + 8)
        #expect(catalog.engines.allSatisfy { $0.language != nil })
        #expect(catalog.engine(for: DiagramLanguage(id: "temporal")!)?.id == "temporal-graphics")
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

    /// A client that asks for the required columns gets columns that the rows have.
    @Test func requiredRolesAreColumnsOfTheRows() throws {
        for specimen in catalog.specimens where specimen.input.dataSchema["type"]?.stringValue == "array" {
            guard let item = specimen.input.dataSchema["items"] else { continue }
            let shapes = [item] + (item["oneOf"]?.arrayValue ?? []) + (item["anyOf"]?.arrayValue ?? [])
            let columns = Set(shapes.flatMap { $0["properties"]?.objectValue.map { Array($0.keys) } ?? [] })
            #expect(Set(specimen.binding.requiredRoles).subtracting(columns).isEmpty, "\(specimen.id)")
        }
    }
}
