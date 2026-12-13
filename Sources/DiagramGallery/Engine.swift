import SwiftUI
import UniformTypeIdentifiers

/// A diagram engine of the Swift diagram family.
///
/// Every engine turns text (a diagram language, TeX or Typst markup, or a
/// JSON chart specification) into vector artwork. ``available`` lists the
/// engines this build links.
public enum DiagramEngine: String, CaseIterable, Identifiable, Hashable, Sendable, Codable {
    case mermaid, plantuml, graphviz, typst, katex, vegalite, echarts, antv

    public var id: Self { self }

    /// The engines this build links, in sidebar order.
    public static var available: [DiagramEngine] {
        allCases.filter(\.isAvailable)
    }

    /// Whether this build links the engine's package.
    public var isAvailable: Bool {
        switch self {
        case .graphviz:
            #if canImport(GraphViz)
            true
            #else
            false
            #endif
        case .plantuml:
            #if canImport(PlantUML)
            true
            #else
            false
            #endif
        default:
            true
        }
    }

    /// The engine's name.
    public var title: String {
        switch self {
        case .mermaid: "Mermaid"
        case .plantuml: "PlantUML"
        case .graphviz: "Graphviz"
        case .typst: "Typst"
        case .katex: "KaTeX"
        case .vegalite: "Vega-Lite"
        case .echarts: "ECharts"
        case .antv: "AntV G2"
        }
    }

    /// What the engine draws, in a few words.
    public var tagline: String {
        switch self {
        case .mermaid: "Flowcharts, sequences, timelines and 30 more diagram types from text."
        case .plantuml: "UML and beyond: sequence, class, activity, mind maps and Gantt charts."
        case .graphviz: "Graphs laid out automatically, from DOT."
        case .typst: "Typeset documents, from markup."
        case .katex: "Mathematical formulas, from TeX."
        case .vegalite: "Statistical charts, from a JSON grammar of graphics."
        case .echarts: "Rich business charts, from a JSON option object."
        case .antv: "Expressive charts, from a JSON G2 specification."
        }
    }

    /// The Swift package that renders it.
    public var package: String {
        switch self {
        case .mermaid: "Swift-Mermaid"
        case .plantuml: "Swift-PlantUML"
        case .graphviz: "Swift-GraphViz"
        case .typst: "Swift-Typst"
        case .katex: "Swift-KaTeX"
        case .vegalite: "Swift-Vega-Lite"
        case .echarts: "Swift-ECharts"
        case .antv: "Swift-AntV"
        }
    }

    /// An SF Symbol for the sidebar.
    public var symbol: String {
        switch self {
        case .mermaid: "point.3.connected.trianglepath.dotted"
        case .plantuml: "rectangle.connected.to.line.below"
        case .graphviz: "circle.grid.cross"
        case .typst: "doc.richtext"
        case .katex: "function"
        case .vegalite: "chart.bar.xaxis"
        case .echarts: "chart.pie"
        case .antv: "chart.line.uptrend.xyaxis"
        }
    }

    /// The engine's accent colour.
    public var tint: Color {
        switch self {
        case .mermaid: .pink
        case .plantuml: .orange
        case .graphviz: .green
        case .typst: .teal
        case .katex: .indigo
        case .vegalite: .blue
        case .echarts: .red
        case .antv: .purple
        }
    }

    /// The Swift-Highlight grammar for the editor.
    public var language: String {
        switch self {
        case .mermaid: "mermaid"
        case .plantuml: "plantuml"
        case .graphviz: "dot"
        case .typst: "typst"
        case .katex: "latex"
        case .vegalite, .echarts, .antv: "json"
        }
    }

    /// The file name extension of a source file.
    public var fileExtension: String {
        switch self {
        case .mermaid: "mmd"
        case .plantuml: "puml"
        case .graphviz: "dot"
        case .typst: "typ"
        case .katex: "tex"
        case .vegalite, .echarts, .antv: "json"
        }
    }

    /// Whether the engine reads JSON rather than its own language.
    public var readsJSON: Bool { language == "json" }

    /// Whether the engine can draw for dark mode itself. The others are
    /// drawn on a light page.
    public var drawsDark: Bool {
        switch self {
        case .graphviz, .typst: false
        default: true
        }
    }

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
        case .typst:
            """
            #set page(width: 12cm, height: auto, margin: 1cm)
            = Hello, Typst
            The area of a circle is $A = pi r^2$.
            """
        case .katex:
            #"\int_{-\infty}^{\infty} e^{-x^2}\,dx = \sqrt{\pi}"#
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
        }
    }

    /// The engine for a file, from its name and, for JSON, its content.
    public static func detect(fileName: String, source: String) -> DiagramEngine? {
        let lower = fileName.lowercased()
        let candidates: [DiagramEngine]
        if lower.hasSuffix(".vl.json") || lower.hasSuffix(".vg.json") {
            candidates = [.vegalite]
        } else {
            switch (lower as NSString).pathExtension {
            case "mmd", "mermaid": candidates = [.mermaid]
            case "puml", "plantuml", "pu", "iuml", "wsd": candidates = [.plantuml]
            case "dot", "gv": candidates = [.graphviz]
            case "typ": candidates = [.typst]
            case "tex", "latex", "katex": candidates = [.katex]
            case "json": candidates = [jsonEngine(source)]
            default: return nil
            }
        }
        return candidates.first(where: \.isAvailable)
    }

    /// Tells Vega-Lite, ECharts and G2 specifications apart.
    static func jsonEngine(_ source: String) -> DiagramEngine {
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
        let extensions = ["mmd", "mermaid", "puml", "plantuml", "pu", "iuml", "wsd", "dot", "gv", "typ", "tex", "latex"]
        return extensions.compactMap { UTType(filenameExtension: $0, conformingTo: .plainText) } + [.json, .plainText]
    }
}
