import CompositionDiagrams
import Diagrams
import Foundation
import Testing
@testable import DiagramGallery

@Suite("Catalogue")
struct CatalogueTests {
    @Test func everyAvailableEngineHasExamples() {
        let catalogue = Catalogue.load()
        for engine in GalleryEngine.available {
            #expect(!catalogue.examples(of: engine).isEmpty, "\(engine.title) has no examples")
        }
    }

    /// Home shows the banner of the README. A new one in Docs/Identity has to be copied into the app.
    @Test(arguments: ["light", "dark"]) func theBannerIsThatOfTheReadme(name: String) throws {
        let repository = URL(filePath: #filePath).appending(path: "../../../../..").standardizedFileURL
        let original = try Data(contentsOf: repository.appending(path: "Docs/Identity/compact/\(name).svg"))
        #expect(try Data(contentsOf: #require(Banner.url(name))) == original)
    }

    @Test func manifestsNameOnlyExistingFiles() throws {
        let root = try #require(Catalogue.examplesFolder)
        for engine in GalleryEngine.allCases {
            let folder = root.appending(path: engine.rawValue)
            for (manifest, listKey) in [("catalog.json", "types"), ("sections.json", "sections")] {
                guard let data = try? Data(contentsOf: folder.appending(path: manifest)) else { continue }
                let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
                let groups = try #require(json[listKey] as? [[String: Any]], "\(engine)/\(manifest) has no \(listKey)")
                for group in groups {
                    for entry in group["examples"] as? [[String: Any]] ?? [] {
                        let file = try #require(entry["file"] as? String)
                        #expect(FileManager.default.fileExists(atPath: folder.appending(path: file).path), "\(engine)/\(file) is missing")
                    }
                }
            }
        }
    }

    @Test func catalogueTypesHaveEveryTierOnce() {
        let catalogue = Catalogue.load()
        for engine in GalleryEngine.available {
            for section in catalogue.sections(of: engine) where section.examples.contains(where: { $0.tier != nil }) {
                #expect(section.examples.compactMap(\.tier) == ExampleTier.allCases, "\(engine.title) · \(section.title)")
            }
        }
    }

    @Test func filesChooseTheirEngine() {
        #expect(GalleryEngine.detect(fileName: "a.mmd", source: "") == .mermaid)
        #expect(GalleryEngine.detect(fileName: "a.typ", source: "") == nil)
        #expect(GalleryEngine.detect(fileName: "a.tex", source: "") == nil)
        #expect(GalleryEngine.detect(fileName: "chart.vl.json", source: "{}") == .vegalite)
        #expect(GalleryEngine.detect(fileName: "a.json", source: #"{"mark": "bar"}"#) == .vegalite)
        #expect(GalleryEngine.detect(fileName: "a.json", source: #"{"series": []}"#) == .echarts)
        #expect(GalleryEngine.detect(fileName: "a.json", source: #"{"type": "interval", "encode": {}}"#) == .antv)
        #expect(GalleryEngine.detect(fileName: "a.json", source: #"{"marks": [{"mark": "dot"}]}"#) == .plot)
        #expect(GalleryEngine.detect(fileName: "bars.plot.json", source: "{}") == .plot)
        #expect(GalleryEngine.detect(fileName: "a.json", source: #"{"schemaVersion": 1, "profile": "composition.scalar-card"}"#) == .composition)
        #expect(GalleryEngine.detect(fileName: "december.temporal.json", source: "{}") == .temporal)
        #expect(GalleryEngine.detect(fileName: "a.json", source: #"{"profile": "calendar.month-grid", "period": "2026-12"}"#) == .temporal)
        #expect(GalleryEngine.detect(fileName: "swatches.color.json", source: "{}") == .color)
        #expect(GalleryEngine.detect(fileName: "a.json", source: #"{"context": {}, "request": {"profile": "color-palette"}}"#) == .color)
        #expect(GalleryEngine.detect(fileName: "g.typography.json", source: "{}") == .typography)
        #expect(GalleryEngine.detect(fileName: "a.json", source: #"{"profile": "typography.repertoire.glyph-grid", "data": {"font": {"ref": "sans.source", "sha256": "0"}}}"#) == .typography)
        #expect(GalleryEngine.detect(fileName: "kenya.map.json", source: "{}") == .map)
        #expect(GalleryEngine.detect(fileName: "a.json", source: #"{"schemaVersion": 1, "preset": {"id": "S02", "version": 1}}"#) == .map)
        #expect(GalleryEngine.detect(fileName: "bars.chart.json", source: "{}") == .charts)
        #expect(GalleryEngine.detect(fileName: "a.json", source: #"{"selector": "keyed-measures/bar/grouped-column", "data": []}"#) == .charts)
        #expect(GalleryEngine.detect(fileName: "team.graph.json", source: "{}") == .trees)
        #expect(GalleryEngine.detect(fileName: "a.json", source: #"{"selector": "trees/tree/tidy-tree", "data": []}"#) == .trees)
        #expect(GalleryEngine.detect(fileName: "a.txt", source: "") == nil)
    }

    @Test func everyEngineMapsToItsLanguage() {
        for engine in GalleryEngine.allCases {
            #expect(GalleryEngine(language: engine.diagramLanguage) == engine)
        }
    }

    @Test func errorLinesBecomeEditorRanges() {
        let range = SourceEditor.range(of: DrawingFailure("bad", line: 2, column: 3), in: "abc\ndefgh\n")
        #expect(range == NSRange(location: 6, length: 3))
    }
}

/// The originals of Swift-Composition-Graphics, with the pictures that the gallery hands over.
@Suite("Composition")
@MainActor struct CompositionExampleTests {
    let examples = Catalogue.load().examples(of: .composition)

    @Test func everyOriginalIsInTheGallery() {
        let sections = Catalogue.load().sections(of: .composition)
        #expect(sections.count == 29)
        #expect(sections.allSatisfy { $0.examples.compactMap(\.tier) == ExampleTier.allCases })
        #expect(examples.count == 87)
        #expect(CompositionAssets.options.assets.ids == ["sample-graphic", "sample-image"])
    }

    /// No placeholder, no approximation and no text that does not fit, in light and dark.
    @Test(arguments: [DiagramAppearance.light, .dark])
    func everyOriginalDrawsCompletely(_ appearance: DiagramAppearance) throws {
        for example in examples {
            let request = DiagramRequest(language: GalleryEngine.composition.diagramLanguage, source: example.source, appearance: appearance)
            let drawing = try CompositionDiagramEngine.drawing(for: request, options: CompositionAssets.options)
            let diagnostics = drawing.diagnostics.filter { $0.code != .archivedControl }
            #expect(drawing.limitations.isEmpty && diagnostics.isEmpty, "\(example.id): \(diagnostics)")
        }
    }

    @Test(arguments: Catalogue.load().examples(of: .composition))
    func originalDrawsDark(_ example: GalleryExample) async throws {
        let drawing = try await GalleryRenderer.draw(.composition, source: example.source, dark: true, hints: example.hints)
        #expect(!drawing.pdf.isEmpty)
    }

    /// The runtime keys its cache by engine version, which holds a fingerprint of the pictures and one of the engines
    /// that draw the diagrams inside a document.
    @Test func theRuntimeDrawsWithThePictures() throws {
        let descriptor = try #require(GalleryRenderer.runtime.registry.descriptor(for: GalleryEngine.composition.diagramLanguage))
        #expect(CompositionAssets.options.engineVersion.contains("+assets."))
        #expect(descriptor.engineVersion.hasPrefix(CompositionAssets.options.engineVersion + "+engines."))
    }

    @Test func aPictureNobodyHandedOverIsAnError() async throws {
        let example = try #require(examples.first { $0.source.contains("\"sample-image\"") })
        let source = example.source.replacingOccurrences(of: "\"sample-image\"", with: "\"unknown-image\"")
        await #expect(throws: DrawingFailure.self) { try await GalleryRenderer.draw(.composition, source: source, dark: false) }
    }
}

/// Draws every bundled example through the engine's runtime, as the gallery does.
@Suite("Rendering", .serialized)
@MainActor struct RenderingTests {
    @Test(arguments: Catalogue.load().allExamples)
    func exampleDraws(_ example: GalleryExample) async throws {
        let drawing = try await GalleryRenderer.draw(example.engine, source: example.source, dark: false, hints: example.hints)
        #expect(!drawing.pdf.isEmpty)
        #expect(drawing.size.width > 0 && drawing.size.height > 0)
        // CI builds the overview images from these drawings.
        if let folder = ProcessInfo.processInfo.environment[Overview.drawingsVariable] {
            try Overview.keep(drawing, of: example, in: URL(filePath: folder, directoryHint: .isDirectory))
        }
    }

    @Test(arguments: Catalogue.load().allExamples.filter { $0.darkSafe && $0.engine.drawsDark && $0.tier == .showcase })
    func darkSafeShowcasesDrawDark(_ example: GalleryExample) async throws {
        let drawing = try await GalleryRenderer.draw(example.engine, source: example.source, dark: true, hints: example.hints)
        #expect(!drawing.pdf.isEmpty)
    }

    @Test(arguments: GalleryEngine.available)
    func starterDrawsInBothAppearances(_ engine: GalleryEngine) async throws {
        for dark in [false, true] {
            let drawing = try await GalleryRenderer.draw(engine, source: engine.starter, dark: dark)
            #expect(!drawing.pdf.isEmpty)
            #expect(Export.png(drawing.pdf, scale: 2) != nil)
        }
    }

    @Test(arguments: GalleryEngine.allCases)
    func everyEngineIsLinkedOnTheMac(_ engine: GalleryEngine) {
        #expect(engine.isAvailable, "\(engine.package) is not in the engine's standard registry")
    }

    /// These need snapshots of a font, or faces, that an app hands over. The gallery has none.
    static let preparedFaces: Set<String> = [
        "typography.comparison.superfamily", "typography.geometry.kerning-pairs", "typography.repertoire.emoji-atlas",
        "typography.shaping.diacritics", "typography.shaping.feature-proof", "typography.shaping.ligatures",
        "typography.shaping.numeral-styles", "typography.variation.axis-matrix", "typography.variation.axis-strip",
        "typography.variation.named-instances",
    ]

    /// A tile shows our own renderer when there is one.
    @Test func ourOwnRenderersComeFirst() throws {
        let types = DiagramTypes(catalog: ProjectionShowcase().catalog, examples: []).all
        for id in ["keyed-measures/bar/horizontal-ranked-bar", "keyed-measures/bar/stacked-absolute-column"] {
            let engines = try #require(types.first { $0.id == id }).recipeEngines
            #expect(engines.first == "chart-graphics" && engines.contains("plot"), "\(id): \(engines)")
        }
    }

    /// Every type with a recipe draws its document on every engine, in every theme.
    @Test func everyDocumentDraws() async throws {
        let showcase = ProjectionShowcase()
        let types = DiagramTypes(catalog: showcase.catalog, examples: []).all.filter { $0.status == .document }
        #expect(!types.isEmpty)
        for type in types {
            let specimen = try #require(type.specimen)
            for theme in showcase.themes {
                let document = try #require(showcase.document(of: specimen, theme: theme))
                #expect(document.style == ["theme": theme])
                for engine in type.recipeEngines {
                    #expect(showcase.galleryEngine(engine) != nil, "The catalogue engine \(engine) has no gallery engine")
                    let projection = try await showcase.project(document, engine: engine)
                    // One type that doesn't draw mustn't hide the ones after it.
                    do {
                        let drawing = try await GalleryRenderer.draw(projection.request)
                        #expect(!drawing.pdf.isEmpty, "\(type.id) on \(engine), \(theme)")
                        #expect(!Self.preparedFaces.contains(specimen.id), "\(type.id) draws without fonts from an app")
                    } catch {
                        #expect(Self.preparedFaces.contains(specimen.id), "\(type.id) on \(engine), \(theme): \(error)")
                    }
                }
            }
        }
    }

    @Test func everyThemeResolvesIntoADocumentStyle() {
        let showcase = ProjectionShowcase()
        #expect(!showcase.themes.isEmpty)
        #expect(showcase.looks.map(\.theme) == showcase.themes)
        for look in showcase.looks {
            #expect(!look.style.isEmpty, "\(look.theme) resolves to an empty style")
            #expect((try? look.style.validate()) != nil, "\(look.theme) is not a valid document style")
        }
    }

    /// Every engine draws its starter under every theme, as far as the
    /// theme reaches it.
    @Test(arguments: GalleryEngine.available)
    func starterDrawsInEveryTheme(_ engine: GalleryEngine) async throws {
        let showcase = ProjectionShowcase()
        for look in showcase.looks {
            let key = DrawingKey(engine: engine, source: engine.starter, darkAppearance: false, look: look)
            #expect((key.look != nil) == engine.takesThemes)
            let request = GalleryRenderer.request(engine, source: key.source, dark: key.dark, look: key.look)
            // The rounded look also writes the shape of the marks into the sources of these three.
            let isWritten = engine.themeReach == .source || [.vegalite, .echarts, .antv].contains(engine)
            #expect((request.source != engine.starter) == isWritten, "\(engine.title)")
            let drawing = try await GalleryRenderer.draw(request)
            #expect(!drawing.pdf.isEmpty, "\(engine.title), \(look.theme)")
        }
    }

    /// Typography specimens are data: a theme switch keeps the source, so face,
    /// scalars and `emSize` stay as the example says. Only the sheet changes.
    @Test func typographyExamplesKeepTheirSourceInEveryTheme() {
        #expect(GalleryEngine.typography.themeReach == .documentStyle)
        let showcase = ProjectionShowcase()
        let examples = Catalogue.load().examples(of: .typography)
        #expect(examples.count >= 4)
        for example in examples {
            for look in showcase.looks {
                let key = DrawingKey(example: example, source: example.source, darkAppearance: false, look: look)
                let request = GalleryRenderer.request(.typography, source: key.source, dark: key.dark, look: key.look)
                #expect(request.source == example.source && request.style != nil, "\(example.id), \(look.theme)")
            }
        }
    }

    /// Plot and temporal examples draw with the theme written into their source.
    @Test(arguments: Catalogue.load().allExamples.filter { $0.engine.themeReach == .source })
    func sourceThemedExamplesDraw(_ example: GalleryExample) async throws {
        let showcase = ProjectionShowcase()
        for look in showcase.looks {
            let key = DrawingKey(example: example, source: example.source, darkAppearance: false, look: look)
            let drawing = try await GalleryRenderer.draw(example.engine, source: key.source, dark: key.dark,
                                                         hints: key.hints, look: key.look)
            #expect(!drawing.pdf.isEmpty, "\(example.id), \(look.theme)")
        }
    }

    @Test func theClassicLookReachesDocumentsAndSources() throws {
        let showcase = ProjectionShowcase()
        let specimen = try #require(showcase.catalog?.specimens.first)
        let rounded = try #require(showcase.look("editorial"))
        #expect(rounded.roles.markRadius > 0)
        showcase.isClassic = true
        let classic = try #require(showcase.look("editorial"))
        #expect(classic.roles.markRadius == 0 && classic != rounded)
        #expect(showcase.document(of: specimen, theme: "editorial")?.style == ["theme": "editorial", "profile": "diagram-v1"])
        showcase.isClassic = false
        #expect(showcase.document(of: specimen, theme: "editorial")?.style == ["theme": "editorial"])
    }

    @Test func themesDecideTheAppearanceOfStyledDrawings() throws {
        let showcase = ProjectionShowcase()
        let example = try #require(Catalogue.load().examples(of: .mermaid).first)
        for look in showcase.looks {
            let key = DrawingKey(example: example, source: example.source, darkAppearance: !look.isDark, look: look)
            #expect(key.dark == look.isDark)
            #expect(key.paper(darkAppearance: !look.isDark))
        }
        let plain = DrawingKey(example: example, source: example.source, darkAppearance: false)
        #expect(plain.look == nil && !plain.dark)
    }

    @Test(arguments: GalleryEngine.allCases)
    func everyEngineHasACapability(_ engine: GalleryEngine) {
        #expect(GalleryRenderer.runtime.capabilities.contains { $0.language == engine.diagramLanguage },
                "\(engine.package) declares no capability")
    }

    @Test func runtimeCountsTheGallerysRequests() async throws {
        let before = GalleryRenderer.runtime.statistics
        let source = GalleryEngine.mermaid.starter + "\n%% statistics"
        _ = try await GalleryRenderer.draw(.mermaid, source: source, dark: false)
        _ = try await GalleryRenderer.draw(.mermaid, source: source, dark: false)
        let after = GalleryRenderer.runtime.statistics
        #expect(after.renders > before.renders)
        #expect(after.cacheHits > before.cacheHits)
    }

    @Test func surpriseOpensAnExample() {
        let model = GalleryModel()
        #expect(model.surprise() != nil)
    }

    @Test func invalidDocumentsDoNotProject() async throws {
        let showcase = ProjectionShowcase()
        let specimen = try #require(showcase.catalog?.specimen("grouped-column"))
        let document = try #require(showcase.document(of: specimen, theme: "editorial"))
            .replacingSource(with: #"{"rows": [{"nope": true}]}"#)
        #expect(!showcase.findings(in: document).problems.isEmpty)
        do {
            _ = try await showcase.project(document, engine: "vega-lite")
            Issue.record("A document outside the contract projected")
        } catch {
            #expect(!error.message.isEmpty)
        }
    }

    @Test func brokenSourcesNameTheirProblem() async {
        do {
            _ = try await GalleryRenderer.draw(.mermaid, source: "flowchart LR\n  A --> \n  ][", dark: false)
            Issue.record("A broken flowchart drew")
        } catch {
            #expect(!error.message.isEmpty)
        }
        do {
            _ = try await GalleryRenderer.draw(.vegalite, source: "{\"mark\": \"bar\",\n  \"data\": {\"values\": [}", dark: false)
            Issue.record("Broken JSON drew")
        } catch {
            #expect(!error.message.isEmpty)
        }
    }
}
