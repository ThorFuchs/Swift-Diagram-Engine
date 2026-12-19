// SPDX-License-Identifier: Apache-2.0
import Diagrams
import ECharts
import Mermaid
import VegaLite
import CompositionDiagrams
#if canImport(AntV)
import AntV
#endif
#if canImport(GraphViz)
import GraphViz
#endif
#if canImport(PlantUML)
import PlantUML
#endif
#if canImport(Plot)
import Plot
#endif

extension DiagramRegistry {
    /// The registrations of every engine this build links, in a stable order:
    /// Mermaid, PlantUML, Graphviz, Vega-Lite, ECharts, AntV G2, Observable Plot, widget markup and
    /// composition requests.
    public nonisolated static var standardRegistrations: [Registration] {
        var registrations = [MermaidDiagramEngine.registration]
        #if canImport(PlantUML)
        registrations.append(PlantUMLDiagramEngine.registration)
        #endif
        #if canImport(GraphViz)
        registrations.append(GraphvizDiagramEngine.registration)
        #endif
        registrations.append(VegaLiteDiagramEngine.registration)
        registrations.append(EChartsDiagramEngine.registration)
        #if canImport(AntV)
        registrations.append(G2DiagramEngine.registration)
        #endif
        #if canImport(Plot)
        // Swift-Plot is built on DiagramKit and brings its own engine.
        registrations.append(PlotDiagramEngine.registration)
        #endif
        // Swift-Composition-Graphics is built on DiagramKit and brings its own engines.
        registrations += CompositionDiagramEngine.registrations
        return registrations
    }

    /// A registry with every engine this build links. No engine is created
    /// until a diagram of its language is drawn.
    public static func standard() -> DiagramRegistry {
        // The standard registrations claim distinct languages, fences and extensions.
        try! DiagramRegistry(standardRegistrations)
    }
}

extension DiagramError {
    /// Any engine's error as a ``DiagramError``.
    init(any error: any Error) {
        switch error {
        case let error as DiagramError: self = error
        case let error as MermaidError: self.init(error)
        case let error as EChartsError: self.init(error)
        case let error as VegaLiteError: self.init(error)
        default:
            #if canImport(AntV)
            if let error = error as? AntVError { self.init(error); return }
            #endif
            #if canImport(GraphViz)
            if let error = error as? GraphvizError { self.init(error); return }
            #endif
            #if canImport(PlantUML)
            if let error = error as? PlantUMLError { self.init(error); return }
            #endif
            self = .engine(String(describing: error))
        }
    }
}
