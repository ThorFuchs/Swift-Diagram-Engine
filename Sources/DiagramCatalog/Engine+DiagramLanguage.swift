// SPDX-License-Identifier: Apache-2.0
import Diagrams

extension Engine {
    /// The language under which `Diagrams` renders this engine's native
    /// source, or nil while this package links no adapter for the engine.
    ///
    /// Catalogue engine ids name packages (`antv-g2`), languages name the
    /// input (`g2`), so the mapping is explicit.
    public var language: DiagramLanguage? {
        switch id {
        case "mermaid": .mermaid
        case "plantuml": .plantUML
        case "graphviz": .graphviz
        case "vega-lite": .vegaLite
        case "echarts": .echarts
        case "antv-g2": .g2
        // Swift-Plot defines this language; DiagramCatalog doesn't link the engine.
        case "plot": DiagramLanguage(id: "observable-plot")
        // Swift-Typography-Graphics defines this language; DiagramCatalog doesn't link the adapter.
        case "typography-graphics": DiagramLanguage(id: "typography")
        // The native engines define their languages too. Composition also reads `widget` markup.
        case "composition-graphics": DiagramLanguage(id: "composition")
        case "temporal-graphics": DiagramLanguage(id: "temporal")
        case "color-graphics": DiagramLanguage(id: "color")
        case "cartography": DiagramLanguage(id: "map")
        #if NATIVE_GRAPHICS
        case "chart-graphics": DiagramLanguage(id: "swift-charts")
        case "graph-graphics": DiagramLanguage(id: "graph")
        #endif
        default: nil
        }
    }
}

extension Catalog {
    /// The catalogue engine that renders `language`, if any.
    public func engine(for language: DiagramLanguage) -> Engine? {
        engines.first { $0.language == language }
    }
}
