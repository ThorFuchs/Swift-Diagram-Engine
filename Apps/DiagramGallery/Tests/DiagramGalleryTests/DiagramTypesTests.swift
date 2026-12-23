import DiagramCatalog
import DiagramProjection
import JSON
import Testing
@testable import DiagramGallery

/// The gallery's second entrance: from the classification to the examples.
@Suite("Diagram types")
@MainActor struct DiagramTypesTests {
    let model = GalleryModel()

    @Test func everyExampleIsUnderItsType() throws {
        let catalog = try #require(model.projections.catalog)
        let listed = model.types.all.flatMap(\.examples).map(\.id)
        #expect(Set(listed).count == listed.count)
        // Techniques and sources that are out of scope, such as a sampler of
        // node shapes, are not diagram types; they are under their engine only.
        let models = Set(catalog.semanticModels.map(\.id))
        let without = catalog.examples.filter { example in !(example.type.map { models.contains($0.model) } ?? false) }.map(\.path)
        #expect(!without.isEmpty && without.count < 60)
        #expect(Set(listed).union(without) == Set(model.catalogue.allExamples.map(\.id)))
    }

    @Test func examplesNameTheirCatalogueEngine() {
        for engine in GalleryEngine.available {
            let id = model.catalogue.examples(of: engine).first?.catalogueEngine
            #expect(id.flatMap(model.projections.galleryEngine) == engine, "\(engine.title)")
        }
    }

    @Test func typesWithoutARecipeSayWhatIsMissing() {
        for type in model.types.all {
            #expect(model.types.gaps(of: type).isEmpty == (type.status == .document), "\(type.id)")
        }
    }

    @Test func everySourceReadsBackAsShown() throws {
        for type in model.types.all {
            guard let specimen = type.specimen else { continue }
            let document = try #require(model.projections.document(of: specimen, theme: "editorial"), "\(type.id)")
            #expect(try document.replacingSource(with: document.sourceText) == document, "\(type.id)")
            #expect(model.projections.findings(in: document).problems.isEmpty, "\(type.id)")
        }
    }

    @Test func parametersBecomeControls() throws {
        let specimen = try #require(model.projections.catalog?.specimen("grouped-column"))
        let controls = ParameterControl.presentation(of: specimen)
        #expect(controls.map(\.name).prefix(2) == ["width", "height"])
        #expect(controls.first?.kind == .number(integer: true))
        #expect(controls.first { $0.name == "legend" }?.kind == .toggle)
        #expect(ParameterControl.json(0.1, integer: false)?.description == "0.1")
        #expect(ParameterControl.json(640, integer: true)?.description == "640")
    }

    @Test func editsStayWithTheirType() throws {
        let showcase = model.projections
        let specimen = try #require(showcase.catalog?.specimen("grouped-column"))
        var document = try #require(showcase.document(of: specimen, theme: "editorial"))
        document.presentation["legend"] = .boolean(false)
        showcase.setDocument(document, of: specimen)
        #expect(showcase.isEdited(specimen))
        #expect(showcase.document(of: specimen, theme: "midnight")?.presentation["legend"] == .boolean(false))
        showcase.reset(specimen)
        #expect(!showcase.isEdited(specimen))
    }

    /// The switch keeps what is shown: an example is found under its type
    /// and the way back leads to its engine.
    @Test func theEntrancesLeadToTheSameExample() throws {
        let example = try #require(model.catalogue.allExamples.first { model.type(of: $0) != nil })
        model.show(example)
        #expect(model.entrance == .engines)
        model.enter(.types)
        let family = try #require(model.selection)
        #expect(model.entrance == .types)
        #expect(model.typeSelection(in: family) == .example(example.id))
        model.enter(.engines)
        #expect(model.selection == .engine(example.engine))
        #expect(model.selectedExample[example.engine] == example.id)
    }
}
