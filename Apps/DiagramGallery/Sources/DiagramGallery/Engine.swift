import SwiftUI
import UniformTypeIdentifiers
import Diagrams
import DiagramEngines
import DiagramProjection

/// A diagram engine as the gallery presents it.
///
/// Every engine turns text (a diagram language or a JSON specification)
/// into vector artwork through Swift-Diagram-Engine: the gallery draws with
/// the engine's standard registry, the same path every other host takes.
/// ``available`` lists the engines this build links.
public enum GalleryEngine: String, CaseIterable, Identifiable, Hashable, Sendable, Codable {
    case mermaid, plantuml, graphviz, vegalite, echarts, antv, plot, composition, temporal, color, typography, map, charts, trees

    public var id: Self { self }

    /// The engines this build links, in sidebar order.
    public static var available: [GalleryEngine] {
        allCases.filter(\.isAvailable)
    }

    /// The language Swift-Diagram-Engine draws it as.
    public var diagramLanguage: DiagramLanguage {
        switch self {
        case .mermaid: .mermaid
        case .plantuml: .plantUML
        case .graphviz: .graphviz
        case .vegalite: .vegaLite
        case .echarts: .echarts
        case .antv: .g2
        case .plot: DiagramLanguage(id: "observable-plot")!
        case .composition: DiagramLanguage(id: "composition")!
        case .temporal: DiagramLanguage(id: "temporal")!
        case .color: DiagramLanguage(id: "color")!
        case .typography: DiagramLanguage(id: "typography")!
        case .map: DiagramLanguage(id: "map")!
        case .charts: DiagramLanguage(id: "swift-charts")!
        case .trees: DiagramLanguage(id: "graph")!
        }
    }

    /// The engine for a language of Swift-Diagram-Engine, if the gallery shows it.
    public init?(language: DiagramLanguage) {
        guard let engine = Self.allCases.first(where: { $0.diagramLanguage == language }) else { return nil }
        self = engine
    }

    /// Whether the engine's standard registry draws it on this platform.
    public var isAvailable: Bool {
        DiagramRegistry.standardRegistrations.contains { $0.descriptor.language == diagramLanguage }
    }

    /// The engine's name.
    public var title: String {
        switch self {
        case .mermaid: "Mermaid"
        case .plantuml: "PlantUML"
        case .graphviz: "Graphviz"
        case .vegalite: "Vega-Lite"
        case .echarts: "ECharts"
        case .antv: "AntV G2"
        case .plot: "Observable Plot"
        case .composition: "Composition"
        case .temporal: "Temporal"
        case .color: "Colour"
        case .typography: "Typography"
        case .map: "Maps"
        case .charts: "Swift Charts"
        case .trees: "Trees"
        }
    }

    /// What the engine draws, in a few words.
    public var tagline: String {
        switch self {
        case .mermaid: "Flowcharts, sequences, timelines and 30 more diagram types from text."
        case .plantuml: "UML and beyond: sequence, class, activity, mind maps and Gantt charts."
        case .graphviz: "Graphs laid out automatically, from DOT."
        case .vegalite: "Statistical charts, from a JSON grammar of graphics."
        case .echarts: "Rich business charts, from a JSON option object."
        case .antv: "Expressive charts, from a JSON G2 specification."
        case .plot: "Marks, scales and transforms in the style of Observable Plot, from JSON."
        case .composition: "Cards, boards and figures composed natively, from a JSON request."
        case .temporal: "Calendars for a day, a week, a month, a quarter or a year, from a JSON document."
        case .color: "Swatches, palettes, contrast and theme matrices, from a JSON colour request."
        case .typography: "Pangrams, type scales, code charts and glyph anatomy of exact Swift-Fonts faces, from a JSON specimen request."
        case .map: "World, country and regional maps on Natural Earth, from a JSON map request."
        case .charts: "Quantitative charts drawn natively with Swift Charts, from rows in a JSON document."
        case .trees: "Trees and mind maps placed natively, from rows with a parent."
        }
    }

    /// The Swift package that renders it.
    public var package: String {
        switch self {
        case .mermaid: "Swift-Mermaid"
        case .plantuml: "Swift-PlantUML"
        case .graphviz: "Swift-GraphViz"
        case .vegalite: "Swift-Vega-Lite"
        case .echarts: "Swift-ECharts"
        case .antv: "Swift-AntV"
        case .plot: "Swift-Plot"
        case .composition: "Swift-Composition-Graphics"
        case .temporal: "Swift-Temporal-Graphics"
        case .color: "Swift-Color-Graphics"
        case .typography: "Swift-Typography-Graphics"
        case .map: "Swift-Cartography"
        case .charts: "Swift-Chart-Graphics"
        case .trees: "Swift-Graph-Graphics"
        }
    }

    /// An SF Symbol for the sidebar.
    public var symbol: String {
        switch self {
        case .mermaid: "point.3.connected.trianglepath.dotted"
        case .plantuml: "rectangle.connected.to.line.below"
        case .graphviz: "circle.grid.cross"
        case .vegalite: "chart.bar.xaxis"
        case .echarts: "chart.pie"
        case .antv: "chart.line.uptrend.xyaxis"
        case .plot: "chart.dots.scatter"
        case .composition: "rectangle.3.group"
        case .temporal: "calendar"
        case .color: "paintpalette"
        case .typography: "textformat"
        case .map: "map"
        case .charts: "chart.bar"
        case .trees: "list.bullet.indent"
        }
    }

    /// The engine's accent colour.
    public var tint: Color {
        switch self {
        case .mermaid: .pink
        case .plantuml: .orange
        case .graphviz: .green
        case .vegalite: .blue
        case .echarts: .red
        case .antv: .purple
        case .plot: .teal
        case .composition: .indigo
        case .temporal: .brown
        case .color: .mint
        case .typography: .teal
        case .map: .cyan
        case .charts: .blue
        case .trees: .green
        }
    }

    /// The Swift-Highlight grammar for the editor.
    public var language: String {
        switch self {
        case .mermaid: "mermaid"
        case .plantuml: "plantuml"
        case .graphviz: "dot"
        case .vegalite, .echarts, .antv, .plot, .composition, .temporal, .color, .typography, .map, .charts, .trees: "json"
        }
    }

    /// The file name extension of a source file.
    public var fileExtension: String {
        switch self {
        case .mermaid: "mmd"
        case .plantuml: "puml"
        case .graphviz: "dot"
        case .vegalite, .echarts, .antv, .plot, .composition, .temporal, .color, .typography, .map, .charts, .trees: "json"
        }
    }

    /// Whether the engine reads JSON rather than its own language.
    public var readsJSON: Bool { language == "json" }

    /// Whether the engine can draw for dark mode itself. The others are
    /// drawn on a light page.
    public var drawsDark: Bool {
        switch self {
        case .graphviz, .color, .typography, .map: false
        default: true
        }
    }

    /// How far a design-token theme reaches into the engine's drawings, as
    /// Swift-Diagram-Engine applies it (``ThemedSource``).
    public var themeReach: ThemeReach { ThemedSource.reach(of: diagramLanguage) }

    /// Whether a theme changes the engine's drawings at all.
    public var takesThemes: Bool { themeReach != .none }

    /// A source to start from in the playground.
    public var starter: String {
        switch self {
        case .mermaid:
            """
            flowchart LR
                idea([Idea]) --> draft[Draft] --> review{Review}
                review -->|Ship it| done([Published])
                review -->|Again| draft
            """
        case .plantuml:
            """
            @startuml
            actor Reader
            participant App
            Reader -> App : Open a diagram
            App --> Reader : Drawn on the device
            @enduml
            """
        case .graphviz:
            """
            digraph G {
                rankdir=LR
                node [shape=box, style="rounded,filled", fillcolor="#e8f0fe"]
                source -> parse -> layout -> render
                layout -> source [style=dashed, label="edit"]
            }
            """
        case .vegalite:
            """
            {
              "$schema": "https://vega.github.io/schema/vega-lite/v6.json",
              "data": {"values": [{"a": "A", "b": 28}, {"a": "B", "b": 55}, {"a": "C", "b": 43}]},
              "mark": "bar",
              "encoding": {
                "x": {"field": "a", "type": "nominal"},
                "y": {"field": "b", "type": "quantitative"}
              }
            }
            """
        case .echarts:
            """
            {
              "xAxis": {"data": ["Mon", "Tue", "Wed", "Thu", "Fri"]},
              "yAxis": {},
              "series": [{"type": "bar", "data": [5, 20, 36, 10, 10]}]
            }
            """
        case .antv:
            """
            {
              "type": "interval",
              "data": [{"genre": "Sports", "sold": 275}, {"genre": "Strategy", "sold": 115}, {"genre": "Action", "sold": 120}],
              "encode": {"x": "genre", "y": "sold", "color": "genre"}
            }
            """
        case .plot:
            """
            {
              "y": {"grid": true},
              "data": {"sales": [{"month": "Jan", "units": 28}, {"month": "Feb", "units": 55}, {"month": "Mar", "units": 43}]},
              "marks": [
                {"mark": "barY", "data": "sales", "options": {"x": "month", "y": "units", "fill": "month"}},
                {"mark": "ruleY", "data": [0]}
              ]
            }
            """
        case .composition:
            """
            {
              "schemaVersion": 1,
              "profile": "composition.scalar-card",
              "input": {"title": "Employees", "value": 1280},
              "frame": {"width": 320, "height": 200, "unit": "pt", "padding": 12},
              "parameters": {"numberFormat": "integer"},
              "style": {"variant": "plain"}
            }
            """
        case .temporal:
            """
            {
              "profile": "calendar.month-grid",
              "period": "2026-12",
              "locale": "en_GB",
              "highlight": {"days": ["2026-12-24"]}
            }
            """
        case .color:
            """
            {
              "context": {"swatches": [
                {"id": "ocean", "name": "Ocean Blue", "color": {"space": "srgb", "components": [0.122, 0.322, 0.529]}},
                {"id": "terra", "name": "Terracotta", "color": {"space": "srgb", "components": [0.757, 0.482, 0.376]}}
              ]},
              "request": {
                "schemaVersion": 1,
                "profile": "color-palette",
                "input": {"kind": "palette", "swatches": ["ocean", "terra"]},
                "frame": {"width": 480, "height": 240, "unit": "pt", "padding": 24},
                "parameters": {"layout": "strip", "labelFields": ["name", "hex"]}
              }
            }
            """
        case .typography:
            """
            {
              "profile": "typography.geometry.glyph-anatomy",
              "data": {
                "font": {
                  "ref": "sans.source",
                  "sha256": "08df266400933d3178d081a45f94a08814c3e55b4b7dd2e0ff69cb1329f13ab6",
                  "faceIndex": 0
                },
                "glyph": "U+0067"
              },
              "properties": {"emSize": 320, "showCodepoints": true}
            }
            """
        case .map:
            """
            {
              "schemaVersion": 1,
              "preset": {"id": "S09", "version": 1},
              "subject": {"kind": "features", "refs": [{"kind": "admin0", "namespace": "iso3166-1:alpha3", "value": "KEN"}]},
              "frame": {"width": 480, "height": 480}
            }
            """
        case .charts:
            """
            {
              "selector": "keyed-measures/bar/vertical-category-column",
              "data": [
                {"category": "North", "value": 12},
                {"category": "South", "value": 18}
              ],
              "context": {"unit": "hours", "categoryOrder": ["North", "South"]}
            }
            """
        case .trees:
            """
            {
              "selector": "trees/mindmap/mindmap",
              "data": [
                {"node": "Garden"},
                {"node": "Plants", "parent": "Garden"},
                {"node": "Tools", "parent": "Garden"},
                {"node": "Tomatoes", "parent": "Plants"}
              ]
            }
            """
        }
    }

    /// The engine for a file, from its name and, for JSON, its content.
    public static func detect(fileName: String, source: String) -> GalleryEngine? {
        let lower = fileName.lowercased()
        let candidates: [GalleryEngine]
        if lower.hasSuffix(".vl.json") || lower.hasSuffix(".vg.json") {
            candidates = [.vegalite]
        } else if lower.hasSuffix(".plot.json") {
            candidates = [.plot]
        } else if lower.hasSuffix(".composition.json") {
            candidates = [.composition]
        } else if lower.hasSuffix(".temporal.json") {
            candidates = [.temporal]
        } else if lower.hasSuffix(".color.json") {
            candidates = [.color]
        } else if lower.hasSuffix(".typography.json") {
            candidates = [.typography]
        } else if lower.hasSuffix(".map.json") {
            candidates = [.map]
        } else if lower.hasSuffix(".chart.json") {
            candidates = [.charts]
        } else if lower.hasSuffix(".graph.json") {
            candidates = [.trees]
        } else {
            switch (lower as NSString).pathExtension {
            case "mmd", "mermaid": candidates = [.mermaid]
            case "puml", "plantuml", "pu", "iuml", "wsd": candidates = [.plantuml]
            case "dot", "gv": candidates = [.graphviz]
            case "json": candidates = [jsonEngine(source)]
            default: return nil
            }
        }
        return candidates.first(where: \.isAvailable)
    }

    /// Tells Vega-Lite, ECharts, G2, Plot, composition, temporal, colour, typography, map, chart and tree specifications apart.
    static func jsonEngine(_ source: String) -> GalleryEngine {
        // Both name a type of the catalogue; the trees are the four that Swift-Graph-Graphics places.
        if source.contains("\"selector\"") && source.contains("\"data\"") {
            let trees = ["trees/mindmap/mindmap", "trees/tree/indented-tree", "trees/tree/radial-node-tree", "trees/tree/tidy-tree"]
            return trees.contains { source.contains("\"\($0)\"") } ? .trees : .charts
        }
        if source.contains("\"profile\"") && source.contains("\"typography.") && source.contains("\"sha256\"") {
            return .typography
        }
        if source.contains("\"preset\"") && source.contains("\"schemaVersion\"") && !source.contains("\"profile\"") {
            return .map
        }
        if source.contains("\"profile\"") && source.contains("\"color-") && source.contains("\"context\"") {
            return .color
        }
        if source.contains("\"profile\"") && source.contains("\"calendar.") {
            return .temporal
        }
        if source.contains("\"profile\"") && source.contains("\"schemaVersion\"") {
            return .composition
        }
        if source.contains("\"marks\"") {
            return .plot
        }
        if source.contains("vega.github.io/schema/vega-lite") || source.contains("\"mark\"") {
            return .vegalite
        }
        if source.contains("\"series\"") || source.contains("\"xAxis\"") || source.contains("\"radar\"") {
            return .echarts
        }
        if source.contains("\"encode\"") || source.contains("\"children\"") || source.contains("\"type\"") {
            return .antv
        }
        return .vegalite
    }

    /// The file types Open accepts.
    public static var openableTypes: [UTType] {
        let extensions = ["mmd", "mermaid", "puml", "plantuml", "pu", "iuml", "wsd", "dot", "gv"]
        return extensions.compactMap { UTType(filenameExtension: $0, conformingTo: .plainText) } + [.json, .plainText]
    }
}
