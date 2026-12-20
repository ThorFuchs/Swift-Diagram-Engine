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

/// Draws every bundled example through the engine's runtime, as the gallery does.
@Suite("Rendering", .serialized)
@MainActor struct RenderingTests {
    @Test(arguments: Catalogue.load().allExamples)
    func exampleDraws(_ example: GalleryExample) async throws {
        let drawing = try await GalleryRenderer.draw(example.engine, source: example.source, dark: false, hints: example.hints)
        #expect(!drawing.pdf.isEmpty)
        #expect(drawing.size.width > 0 && drawing.size.height > 0)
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

    @Test func everyProjectionDraws() async throws {
        let showcase = ProjectionShowcase()
        let entries = showcase.entries
        #expect(!entries.isEmpty)
        for entry in entries {
            for engine in entry.engines {
                for theme in showcase.themes {
                    let projection = try await showcase.project(entry, data: entry.data, engine: engine, theme: theme)
                    let drawing = try await GalleryRenderer.draw(projection.request)
                    #expect(!drawing.pdf.isEmpty, "\(entry.specimen) on \(engine), \(theme)")
                }
            }
        }
    }

    @Test func invalidPayloadsDoNotProject() async {
        let showcase = ProjectionShowcase()
        guard let entry = showcase.entries.first, let engine = entry.engines.first else { return }
        do {
            _ = try await showcase.project(entry, data: "{\"nope\": true}", engine: engine, theme: showcase.theme)
            Issue.record("A payload outside the schema projected")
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
