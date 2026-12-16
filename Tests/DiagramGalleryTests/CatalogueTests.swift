import Foundation
import Testing
@testable import DiagramGallery

@Suite("Catalogue")
struct CatalogueTests {
    @Test func everyAvailableEngineHasExamples() {
        let catalogue = Catalogue.load()
        for engine in DiagramEngine.available {
            #expect(!catalogue.examples(of: engine).isEmpty, "\(engine.title) has no examples")
        }
    }

    @Test func manifestsNameOnlyExistingFiles() throws {
        let root = try #require(Catalogue.examplesFolder)
        for engine in DiagramEngine.allCases {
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
        for engine in DiagramEngine.available {
            for section in catalogue.sections(of: engine) where section.examples.contains(where: { $0.tier != nil }) {
                #expect(section.examples.compactMap(\.tier) == ExampleTier.allCases, "\(engine.title) · \(section.title)")
            }
        }
    }

    @Test func filesChooseTheirEngine() {
        #expect(DiagramEngine.detect(fileName: "a.mmd", source: "") == .mermaid)
        #expect(DiagramEngine.detect(fileName: "a.typ", source: "") == nil)
        #expect(DiagramEngine.detect(fileName: "a.tex", source: "") == .katex)
        #expect(DiagramEngine.detect(fileName: "chart.vl.json", source: "{}") == .vegalite)
        #expect(DiagramEngine.detect(fileName: "a.json", source: #"{"mark": "bar"}"#) == .vegalite)
        #expect(DiagramEngine.detect(fileName: "a.json", source: #"{"series": []}"#) == .echarts)
        #expect(DiagramEngine.detect(fileName: "a.json", source: #"{"type": "interval", "encode": {}}"#) == .antv)
        #expect(DiagramEngine.detect(fileName: "a.txt", source: "") == nil)
    }

    @Test func utf8OffsetsBecomeLinesAndColumns() {
        let source = "= Title\nä #oops\n"
        let offset = Array("= Title\nä ".utf8).count
        let (line, column) = DiagramRenderer.lineAndColumn(utf8Offset: offset, in: source)
        #expect(line == 2)
        #expect(column == 3)
    }

    @Test func errorLinesBecomeEditorRanges() {
        let range = SourceEditor.range(of: DrawingFailure("bad", line: 2, column: 3), in: "abc\ndefgh\n")
        #expect(range == NSRange(location: 6, length: 3))
    }

    @Test func graphvizLayoutIsReadFromTheSource() {
        #expect(DiagramRenderer.graphvizLayoutName("graph G {\n  layout=neato\n  a -- b\n}") == "neato")
        #expect(DiagramRenderer.graphvizLayoutName("digraph { a -> b }") == nil)
    }
}

/// Draws every bundled example with its engine, as the gallery does.
@Suite("Rendering", .serialized)
@MainActor struct RenderingTests {
    @Test(arguments: Catalogue.load().allExamples)
    func exampleDraws(_ example: GalleryExample) async throws {
        let drawing = try await DiagramRenderer.draw(example.engine, source: example.source, dark: false, hints: example.hints)
        #expect(!drawing.pdf.isEmpty)
        #expect(drawing.size.width > 0 && drawing.size.height > 0)
    }

    @Test(arguments: Catalogue.load().allExamples.filter { $0.darkSafe && $0.engine.drawsDark && $0.tier == .showcase })
    func darkSafeShowcasesDrawDark(_ example: GalleryExample) async throws {
        let drawing = try await DiagramRenderer.draw(example.engine, source: example.source, dark: true, hints: example.hints)
        #expect(!drawing.pdf.isEmpty)
    }

    @Test(arguments: DiagramEngine.available)
    func starterDrawsInBothAppearances(_ engine: DiagramEngine) async throws {
        for dark in [false, true] {
            let drawing = try await DiagramRenderer.draw(engine, source: engine.starter, dark: dark)
            #expect(!drawing.pdf.isEmpty)
            #expect(Export.png(drawing.pdf, scale: 2) != nil)
        }
    }

    @Test func brokenSourcesNameTheirProblem() async {
        do {
            _ = try await DiagramRenderer.draw(.mermaid, source: "flowchart LR\n  A --> \n  ][", dark: false)
            Issue.record("A broken flowchart drew")
        } catch {
            #expect(!error.message.isEmpty)
        }
        do {
            _ = try await DiagramRenderer.draw(.vegalite, source: "{\"mark\": \"bar\",\n  \"data\": {\"values\": [}", dark: false)
            Issue.record("Broken JSON drew")
        } catch {
            #expect(!error.message.isEmpty)
        }
    }
}
