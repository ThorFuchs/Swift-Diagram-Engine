// SPDX-License-Identifier: Apache-2.0
// The engines are linked on Apple platforms only (see Package.swift).
#if canImport(Darwin)
import CoreGraphics
import CompositionDiagrams
import Diagrams
import DiagramEngines
import DiagramProjection
import Foundation
import Testing
#if os(macOS)
import AppKit
import PDFKit
#endif

/// Draws a small diagram with every linked engine. WebKit and the
/// JavaScriptCore engines run one at a time.
@MainActor
@Suite(.serialized)
struct StandardEnginesTests {
    static let samples: [DiagramLanguage: String] = [
        .mermaid: """
            flowchart LR
                A[Write] --> B{Leave block?}
                B -->|yes| C[Render]
            """,
        .vegaLite: """
            {"data": {"values": [{"a": "A", "b": 28}, {"a": "B", "b": 55}]},
             "mark": "bar",
             "encoding": {"x": {"field": "a", "type": "nominal"}, "y": {"field": "b", "type": "quantitative"}}}
            """,
        .echarts: """
            {"xAxis": {"data": ["Mon", "Tue", "Wed"]}, "yAxis": {}, "series": [{"type": "bar", "data": [5, 20, 36]}]}
            """,
        .g2: """
            {"type": "interval", "data": [{"genre": "Sports", "sold": 275}, {"genre": "Strategy", "sold": 115}],
             "encode": {"x": "genre", "y": "sold"}}
            """,
        .graphviz: "digraph G { source -> parse -> render }",
        .plantUML: """
            @startuml
            Reader -> App : Open
            @enduml
            """,
        .observablePlot: """
            {"marks": [{"mark": "barY", "data": [{"a": "A", "b": 28}, {"a": "B", "b": 55}], "options": {"x": "a", "y": "b"}}]}
            """,
        .widget: #"<Card size="sm"><Title value="Quarterly review" size="sm"/><Badge label="Confirmed" color="success"/></Card>"#,
        .composition: """
            {"schemaVersion": 1, "profile": "composition.scalar-card", "input": {"title": "Employees", "value": 1280},
             "parameters": {}, "frame": {"width": 320, "height": 200, "unit": "pt", "padding": 12}}
            """,
        DiagramLanguage(id: "temporal")!: """
            {"profile": "calendar.month-grid", "period": "2026-12", "locale": "en_GB", "highlight": {"days": ["2026-12-24"]}}
            """,
        DiagramLanguage(id: "map")!: #"{"schemaVersion": 1, "preset": {"id": "S09", "version": 1}, "subject": {"kind": "features", "refs": [{"kind": "admin0", "namespace": "iso3166-1:alpha3", "value": "KEN"}]}, "frame": {"width": 480, "height": 480}}"#,
        DiagramLanguage(id: "color")!: ##"{"context":{"swatches":[{"id":"ocean","name":"Ocean Blue","color":{"space":"srgb","components":[0.12156862745098039,0.3215686274509804,0.5294117647058824]},"source":{"kind":"author","encoding":"hex-srgb","text":"#1F5287"}},{"id":"sage","name":"Sage","color":{"space":"srgb","components":[0.6392156862745098,0.6980392156862745,0.6039215686274509]},"source":{"kind":"author","encoding":"hex-srgb","text":"#A3B29A"}},{"id":"terra","name":"Terracotta","color":{"space":"srgb","components":[0.7568627450980392,0.4823529411764706,0.3764705882352941]},"source":{"kind":"author","encoding":"hex-srgb","text":"#C17B60"}},{"id":"gold","name":"Golden","color":{"space":"srgb","components":[0.8509803921568627,0.6745098039215687,0.32941176470588235]},"source":{"kind":"author","encoding":"hex-srgb","text":"#D9AC54"}}]},"request":{"schemaVersion":1,"profile":"color-vision-preview","input":{"kind":"visionPreview","swatches":["ocean","terra","sage","gold"],"model":{"id":"machado-oliveira-fernandes-2009","revision":"reference-paper-2009","workingSpace":"srgb","outputPolicy":"qualified-preview-only"},"modes":[{"kind":"original"},{"kind":"protan","severity":1},{"kind":"deutan","severity":1},{"kind":"tritan","severity":1}]},"frame":{"width":780,"height":560,"unit":"pt","padding":24},"parameters":{"layout":"rows","labelFields":["name","mode"],"showMode":true}}}"##,
        DiagramLanguage(id: "typography")!: #"{"profile": "typography.geometry.glyph-anatomy", "data": {"font": {"ref": "sans.source", "sha256": "08df266400933d3178d081a45f94a08814c3e55b4b7dd2e0ff69cb1329f13ab6", "faceIndex": 0}, "glyph": "U+0067"}, "properties": {"emSize": 320, "showCodepoints": true}}"#,
        DiagramLanguage(id: "swift-charts")!: #"{"selector": "keyed-measures/bar/vertical-category-column", "data": [{"category": "North", "value": 12}, {"category": "South", "value": 18}], "context": {"unit": "items", "categoryOrder": ["North", "South"]}}"#,
        DiagramLanguage(id: "graph")!: #"{"selector": "trees/mindmap/mindmap", "data": [{"node": "Garden"}, {"node": "Plants", "parent": "Garden"}, {"node": "Tools", "parent": "Garden"}]}"#,
        .diagram: """
            {"version": 1,
             "source": {"columns": {"region": {"order": ["North", "South"]}, "sales": {"unit": "items"}},
                        "rows": [{"region": "North", "sales": 125}, {"region": "South", "sales": 80}]},
             "projection": {"type": "keyed-measures/bar/vertical-category-column", "roles": {"category": "region", "value": "sales"}}}
            """,
    ]

    static let broken: [DiagramLanguage: String] = [
        .mermaid: "flowchart LR\n  A --> -->",
        .vegaLite: "{\"mark\": ",
        .echarts: "{\"series\": [",
        .g2: "{\"type\": ",
        .graphviz: "digraph G { a -> }",
        .plantUML: "@startuml\nthis is not plantuml ->\n@enduml",
        .observablePlot: "{\"marks\": [{\"mark\": \"nope\"}]}",
        .widget: "<Card><Text value=\"open\"></Card>",
        .composition: "{\"schemaVersion\": 1, \"profile\": \"composition.nope\"}",
        DiagramLanguage(id: "temporal")!: "{\"profile\": \"calendar.month-grid\", \"period\": \"2026-12\", \"colour\": \"red\"}",
        DiagramLanguage(id: "map")!: "{\"schemaVersion\": 1, \"preset\": {\"id\": \"S99\", \"version\": 1}}",
        DiagramLanguage(id: "color")!: "{\"context\": {\"swatches\": []}, \"request\": {\"schemaVersion\": 1}}",
        DiagramLanguage(id: "typography")!: "{\"profile\": ",
        DiagramLanguage(id: "swift-charts")!: "{\"selector\": \"keyed-measures/bar/nope\", \"data\": [], \"context\": {}}",
        DiagramLanguage(id: "graph")!: "{\"selector\": \"trees/mindmap/mindmap\", \"data\": []}",
        .diagram: "{\"version\": 1, \"source\": ",
    ]

    let registry = DiagramRegistry.standard()

    @Test func registersTheLinkedEngines() {
        let languages = registry.languages
        #expect(languages.first == .mermaid)
        #expect(languages.contains(.vegaLite))
        #expect(languages.contains(.echarts))
        #if os(macOS) || os(iOS)
        #expect(languages.contains(.g2))
        #expect(languages.contains(.graphviz))
        #expect(languages.contains(.plantUML))
        #expect(registry.language(forFence: "dot") == .graphviz)
        #expect(registry.language(forFence: "plantuml") == .plantUML)
        #expect(registry.language(forFileName: "flow.puml") == .plantUML)
        #expect(languages.contains(.observablePlot))
        #expect(registry.language(forFence: "observable-plot") == .observablePlot)
        #expect(registry.language(forFileName: "sales.plot.json") == .observablePlot)
        #endif
        #expect(registry.language(forFence: "mermaid") == .mermaid)
        #expect(registry.language(forFence: "widget") == .widget)
        #expect(registry.language(forFileName: "card.widget") == .widget)
        #expect(registry.language(forFileName: "kpi.composition.json") == .composition)
        #expect(registry.language(forFence: "vega-lite") == .vegaLite)
        #expect(registry.language(forFence: "echarts") == .echarts)
        #expect(registry.language(forFileName: "chart.vl.json") == .vegaLite)
        #expect(registry.language(forFileName: "flow.mmd") == .mermaid)
        #expect(registry.language(forFence: "diagram") == .diagram)
        #expect(registry.language(forFileName: "sales.diagram.json") == .diagram)
        #expect(registry.language(forFileName: "data.json") == nil)
        for descriptor in registry.descriptors {
            #expect(!descriptor.engineVersion.isEmpty)
            #expect(!descriptor.upstreamVersion.isEmpty)
            #expect(descriptor.maximumSourceLength > 0)
        }
    }

    @Test(arguments: [DiagramAppearance.light, .dark])
    func rendersEveryLinkedLanguage(appearance: DiagramAppearance) async throws {
        for language in registry.languages {
            let source = try #require(Self.samples[language], "no sample for \(language)")
            let request = DiagramRequest(language: language, source: source, appearance: appearance)
            let artwork = try await registry.render(request)
            #expect(artwork.language == language)
            #expect(artwork.width > 0 && artwork.height > 0, "\(language)")
            #expect(artwork.pdf.starts(with: Data("%PDF".utf8)), "\(language)")
            #expect(artwork.engineVersion == registry.descriptor(for: language)?.engineVersion, "\(language)")
            if case .success(let cached)? = registry.cached(request) {
                #expect(cached == artwork, "\(language)")
            }
        }
    }

    @Test func reportsParseErrors() async throws {
        for language in registry.languages {
            let source = try #require(Self.broken[language])
            do {
                _ = try await registry.render(DiagramRequest(language: language, source: source))
                Issue.record("\(language) accepted a broken source")
            } catch let error as DiagramError {
                guard case .parse(let diagnostic) = error else {
                    Issue.record("\(language): expected a parse error, got \(error)")
                    continue
                }
                #expect(!diagnostic.message.isEmpty, "\(language)")
            }
        }
    }

    @Test func rejectsTooLongSources() async throws {
        let descriptor = try #require(registry.descriptor(for: .mermaid))
        let source = "flowchart LR\n" + String(repeating: "A-->B\n", count: descriptor.maximumSourceLength / 6 + 1)
        await #expect(throws: DiagramError.tooLong(limit: descriptor.maximumSourceLength)) {
            try await registry.render(DiagramRequest(language: .mermaid, source: source))
        }
    }

    @Test func chartSizeReachesTheChartEngines() async throws {
        let source = try #require(Self.samples[.echarts])
        let small = try await registry.render(DiagramRequest(language: .echarts, source: source,
                                                             chartSize: DiagramSize(width: 300, height: 200)))
        #expect(abs(small.width - 300) < 1 && abs(small.height - 200) < 1)
    }

    @Test func pngHasTheArtworkSize() async throws {
        let artwork = try await registry.render(DiagramRequest(language: .vegaLite, source: Self.samples[.vegaLite]!))
        let png = try artwork.png(scale: 2)
        let provider = try #require(CGDataProvider(data: png as CFData))
        let image = try #require(CGImage(pngDataProviderSource: provider, decode: nil, shouldInterpolate: false,
                                         intent: .defaultIntent))
        #expect(image.width == Int((artwork.width * 2).rounded(.up)))
        #expect(throws: DiagramError.self) { try artwork.png(scale: 0) }
    }

    @Test func artworkIsCodable() async throws {
        let artwork = try await registry.render(DiagramRequest(language: .echarts, source: Self.samples[.echarts]!))
        let decoded = try JSONDecoder().decode(DiagramArtwork.self, from: JSONEncoder().encode(artwork))
        #expect(decoded == artwork)
    }
    static let documentStyle = DiagramStyle(
        fontFamily: "Georgia", fontSize: 13, ink: DiagramColor(hex: "#1D2B3A"),
        lineColor: DiagramColor(hex: "#7A8794"), accent: DiagramColor(hex: "#0B6E75"),
        palette: ["#0B6E75", "#D55E00", "#009E73", "#CC79A7"].compactMap(DiagramColor.init(hex:)))

    /// The engines of Swift-Diagrams' own adapters take on the document
    /// style: the drawing changes, and the ink shows up in the SVG.
    @Test func diagramsTakeOnTheDocumentStyle() async throws {
        let styled: [DiagramLanguage] = [.mermaid, .vegaLite, .echarts, .g2, .graphviz, .plantUML]
        for language in styled where registry.languages.contains(language) {
            let source = try #require(Self.samples[language])
            let plain = try await registry.render(DiagramRequest(language: language, source: source))
            let request = DiagramRequest(language: language, source: source, style: Self.documentStyle)
            let artwork = try await registry.render(request)
            #expect(artwork.svg != plain.svg, "\(language) ignored the style")
            guard let svg = artwork.svg?.lowercased() else {
                #expect(artwork.pdf != plain.pdf, "\(language) ignored the style")
                continue
            }
            let ink = ["#1d2b3a", "rgb(29,43,58)", "rgb(29, 43, 58)", "rgba(29,43,58,"]
            let line = ["#7a8794", "rgb(122,135,148)", "rgb(122, 135, 148)", "rgba(122,135,148,"]
            let accent = ["#0b6e75", "rgb(11,110,117)", "rgb(11, 110, 117)", "rgba(11,110,117,"]
            #expect((ink + line + accent).contains { svg.contains($0) }, "\(language) shows none of the style colors")
        }
    }

    /// The boxes behind Mermaid's edge labels have the theme's background, never a colour Mermaid derives (#27).
    @Test func mermaidEdgeLabelsMatchTheThemesBackground() async throws {
        let projector = try Projector.bundled()
        for theme in ["editorial", "midnight"] {
            let plain = DiagramRequest(language: .mermaid, source: Self.samples[.mermaid]!)
            let request = try projector.themedRequest(plain, theme: ["theme": theme])
            let background = try #require(request.style?.background)
            let svg = try #require(try await registry.render(request).svg).lowercased().replacing(" ", with: "")
            let boxes = svg.matches(of: /\.edgelabel\{background-color:([^;}]+)/).map { String($0.output.1) }
            #expect(!boxes.isEmpty, "\(theme): Mermaid styles the boxes")
            let expected = [background.opaqueHex.lowercased(), "rgb(\(background.red),\(background.green),\(background.blue))"]
            #expect(boxes.allSatisfy(expected.contains), "\(theme): \(boxes)")
        }
    }

    @Test func invalidStylesAreRejected() async throws {
        let request = DiagramRequest(language: .mermaid, source: Self.samples[.mermaid]!,
                                     style: DiagramStyle(fontFamily: "Evil\"; font"))
        await #expect(throws: DiagramError.self) { _ = try await registry.render(request) }
    }

    /// A composition and a calendar draw rounded in the rounded profile. In the classic one a calendar
    /// keeps its own theme of that name, and a composition takes the colours of the theme.
    #if os(macOS) || os(iOS)
    @Test func compositionsAndCalendarsFollowTheProfile() async throws {
        let registry = DiagramRegistry.standard(), projector = try Projector.bundled()
        for language in [DiagramLanguage.composition, DiagramLanguage(id: "temporal")!] {
            let raw = DiagramRequest(language: language, source: try #require(Self.samples[language]))
            func svg(_ request: DiagramRequest) async throws -> String { try #require(try await registry.render(request).svg) }
            func themed(_ theme: String, _ profile: String) throws -> DiagramRequest {
                try projector.themedRequest(raw, theme: ["theme": theme, "profile": profile])
            }
            let plain = try await svg(raw)
            let classic = try await svg(themed("editorial", "diagram-v1"))
            let rounded = try await svg(themed("editorial", "diagram-rounded-v1"))
            let midnight = try await svg(themed("midnight", "diagram-rounded-v1"))
            #expect((classic == plain) == (language != .composition), "\(language.id)")
            #expect(rounded != classic && midnight != rounded, "\(language.id)")
            if language == .composition { #expect(rounded.contains("Inter") && !classic.contains("Inter")) }
        }
    }

    /// Maps, widgets, calendars and graphs draw in the colours of any style, not only in those of the package.
    @Test func nativeEnginesTakeAStyleOfYourOwn() async throws {
        var style = DiagramStyle(ink: DiagramColor(hex: "#3B0A45"), background: DiagramColor(hex: "#FFF4D6"),
                                 palette: ["#C2185B", "#00796B"].compactMap(DiagramColor.init(hex:)))
        style.fills = [.pattern(DiagramPattern("stripes.diagonal")), .plain]
        for language in [DiagramLanguage.widget, .composition] + ["temporal", "map", "graph"].compactMap(DiagramLanguage.init(id:)) {
            let request = DiagramRequest(language: language, source: try #require(Self.samples[language]), style: style)
            let svg = try #require(try await registry.render(request).svg).lowercased()
            #expect(svg.contains("#fff4d6"), "\(language.id): the background")
            // The sample map has no names. What it has is its country, in the first colour.
            #expect(svg.contains(language.id == "map" ? "#c2185b" : "#3b0a45"), "\(language.id): the ink")
        }
    }

    /// Every engine with a notebook look gets it from the style, alone and in a theme, and draws it every time.
    @Test func scriptEnginesDrawTheNotebookLook() async throws {
        let projector = try Projector.bundled()
        for language in [DiagramLanguage.mermaid, .plantUML, .vegaLite, .echarts, .g2, DiagramLanguage(id: "observable-plot")!] {
            let raw = DiagramRequest(language: language, source: try #require(Self.samples[language]))
            var alone = raw
            alone.style = DiagramStyle()
            alone.style?.look = .notebook
            let requests = [("alone", raw, alone),
                            ("in a theme", try projector.themedRequest(raw, theme: ["theme": "editorial"]),
                             try projector.themedRequest(raw, theme: ["theme": "editorial", "look": "notebook"]))]
            for (name, normal, notebook) in requests {
                let exact = try await registry.render(normal), drawn = try await registry.render(notebook)
                let exactSVG = try #require(exact.svg), svg = try #require(drawn.svg)
                #expect(svg != exactSVG && svg.contains("Noteworthy") && !exactSVG.contains("Noteworthy"), "\(language.id) \(name)")
                // rough.js writes curves with round ends in place of exact shapes.
                #expect(svg.contains("stroke-linecap"), "\(language.id) \(name)")
                #expect(drawn.pdf.starts(with: Data("%PDF".utf8)) && drawn.pdf != exact.pdf, "\(language.id) \(name)")
                // The second time, the drawing may come from a cache, which must not mix the looks.
                #expect(try await registry.render(notebook).svg == svg, "\(language.id) \(name)")
                #expect(try await registry.render(normal).svg == exactSVG, "\(language.id) \(name)")
                #if os(macOS)
                let fonts = try fontNames(in: drawn.pdf)
                #expect(fonts.contains { $0.contains("Noteworthy") }, "\(language.id) \(name): \(fonts)")
                #endif
            }
        }
    }

    /// Vega-Lite rounds bars by clipping them, which would cut off the drawn outline.
    @Test func drawnBarsAreNotClipped() async throws {
        let projector = try Projector.bundled(), language = DiagramLanguage.vegaLite
        let raw = DiagramRequest(language: language, source: try #require(Self.samples[language]))
        func isClipped(_ theme: [String: String]) async throws -> Bool {
            let svg = try await registry.render(try projector.themedRequest(raw, theme: theme)).svg
            return try #require(svg).contains("clip-path=")
        }
        #expect(try await isClipped(["theme": "editorial"]))
        #expect(try await !isClipped(["theme": "editorial", "look": "notebook"]))
    }

    #if os(macOS)
    /// The notebook look of Observable Plot is set by hand, in the PDF as well.
    @Test func filledPlotsKeepTheHandwriting() async throws {
        let plot = DiagramLanguage(id: "observable-plot")!
        var style = DiagramStyle(palette: ["#C2185B", "#00796B"].compactMap(DiagramColor.init(hex:)))
        style.look = .notebook
        style.fills = [.pattern(DiagramPattern("stripes.diagonal"))]
        let artwork = try await registry.render(DiagramRequest(language: plot, source: try #require(Self.samples[plot]), style: style))
        let fonts = try fontNames(in: artwork.pdf)
        #expect(fonts.contains { $0.contains("Noteworthy") }, "\(fonts)")
    }

    /// A family that VectorKit doesn't load by itself reaches the PDF, with and without fills.
    @Test func aFontOfTheStyleReachesThePDF() async throws {
        for language in [DiagramLanguage.echarts, .vegaLite, .graphviz, DiagramLanguage(id: "observable-plot")!] {
            var style = DiagramStyle(fontFamily: "Avenir Next", palette: ["#C2185B", "#00796B"].compactMap(DiagramColor.init(hex:)))
            // Plot takes the font of a style only together with fills; a source can name it at any time.
            // Avenir Next has no arrow, which Plot puts into the label of an axis.
            let isPlot = language.id == "observable-plot"
            let source = isPlot ? #"{"style": {"fontFamily": "Avenir Next"}, "y": {"label": null}, "marks": [{"mark": "barY", "data": [{"a": "A", "b": 28}], "options": {"x": "a", "y": "b"}}]}"#
                : try #require(Self.samples[language])
            for fills in [[], [DiagramFill.pattern(DiagramPattern("stripes.diagonal"))]] {
                style.fills = fills
                let request = DiagramRequest(language: language, source: source, style: style)
                // The second time, the drawing may come from a cache.
                for _ in 1...2 {
                    let fonts = try fontNames(in: try await registry.render(request).pdf)
                    #expect(!fonts.isEmpty && fonts.allSatisfy { $0.contains("Avenir") }, "\(language.id), \(fills.count) fills: \(fonts)")
                }
            }
        }
    }

    private func fontNames(in pdf: Data) throws -> Set<String> {
        let text = try #require(PDFDocument(data: pdf)?.page(at: 0)?.attributedString)
        var fonts: Set<String> = []
        text.enumerateAttribute(.font, in: NSRange(location: 0, length: text.length)) { value, _, _ in
            if let font = value as? NSFont { fonts.insert(font.fontName) }
        }
        return fonts
    }
    #endif

    /// The engines that know plain colours only get gradients and patterns in their SVG, and the PDF is drawn from it.
    @Test func scriptEnginesDrawGradientsAndPatterns() async throws {
        let sources: [DiagramLanguage: String] = [
            .echarts: #"{"xAxis": {"type": "category"}, "yAxis": {}, "series": [{"type": "bar", "data": [3, 5]}, {"type": "bar", "data": [4, 2]}]}"#,
            .vegaLite: #"{"data": {"values": [{"a": "x", "v": 3}, {"a": "y", "v": 5}]}, "mark": "bar", "encoding": {"x": {"field": "a"}, "y": {"field": "v", "type": "quantitative"}, "color": {"field": "a"}}}"#,
            .g2: #"{"type": "interval", "data": [{"a": "x", "v": 3}, {"a": "y", "v": 5}], "encode": {"x": "a", "y": "v", "color": "a"}}"#,
            DiagramLanguage(id: "observable-plot")!: #"{"data": {"rows": [{"a": "x", "v": 3}, {"a": "y", "v": 5}]}, "marks": [{"mark": "barY", "data": "rows", "options": {"x": "a", "y": "v", "fill": "a"}}]}"#,
            .graphviz: "digraph { subgraph cluster_a { a } a -> b }",
            .plantUML: "@startuml\npackage P {\n[a]\n}\n[a] --> [b]\n@enduml",
        ]
        func color(_ hex: String) throws -> DiagramColor { try #require(DiagramColor(hex: hex)) }
        let gradient = try DiagramFill.gradient(DiagramGradient(colors: [color("#FFFFFF"), color("#9CD0FF")]))
        let pattern = try DiagramFill.pattern(DiagramPattern("stripes.diagonal", background: color("#FFFFFF")))
        var style = try DiagramStyle(ink: color("#1C1C1E"), background: color("#FFFFFF"), palette: [color("#C2185B"), color("#00796B")])
        style.fills = [gradient, pattern]
        style.parts[.node] = try DiagramPartStyle(fill: color("#CFE8FF"))
        style.parts[.node]?.fillStyle = gradient
        style.parts[.group] = try DiagramPartStyle(fill: color("#F2F2F7"))
        style.parts[.group]?.fillStyle = pattern
        for (language, source) in sources {
            let plain = try await registry.render(DiagramRequest(language: language, source: source))
            #expect(plain.svg?.contains("-area-") == false, "\(language.id): no style, no fills")
            let artwork = try await registry.render(DiagramRequest(language: language, source: source, style: style))
            let svg = try #require(artwork.svg)
            for index in 1...2 { #expect(svg.contains("-area-\(index))"), "\(language.id): fill \(index)") }
            #expect(svg.contains("<linearGradient") && svg.contains("<pattern"), "\(language.id)")
            #expect(artwork.pdf.starts(with: Data("%PDF".utf8)) && artwork.width > 0, "\(language.id)")
        }
    }
    #endif
}
#endif
