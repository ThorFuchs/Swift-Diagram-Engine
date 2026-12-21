// SPDX-License-Identifier: Apache-2.0
import Diagrams

extension Engine {
    /// The language under which ``Diagrams`` renders this engine's native
    /// source, or nil while Swift-Diagrams has no adapter for the engine.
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
