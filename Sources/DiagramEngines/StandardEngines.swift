// SPDX-License-Identifier: Apache-2.0
import Diagrams
#if canImport(ECharts)
import ECharts
#endif
#if canImport(Mermaid)
import Mermaid
#endif
#if canImport(VegaLite)
import VegaLite
#endif
#if canImport(CompositionDiagrams)
import CompositionDiagrams
#endif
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
#if canImport(TemporalDiagrams)
import TemporalDiagrams
#endif
#if canImport(ColorGraphicsDiagrams)
import ColorGraphicsDiagrams
#endif
// Linked on Linux too, but not registered there: without CoreGraphics the adapter has no PDF and so no artwork.
#if canImport(TypographyDiagrams) && canImport(CoreGraphics)
import TypographyDiagrams
import TypographyGraphics
#endif
#if canImport(MapDiagrams)
import MapDiagrams
#endif

extension DiagramRegistry {
    /// The registrations of every engine this build links, in a stable order:
    /// Mermaid, PlantUML, Graphviz, Vega-Lite, ECharts, AntV G2, Observable Plot, widget markup,
    /// composition requests, temporal graphics, colour specimens, typography specimens, maps, native charts, native
    /// graphs and, drawn by all of these, diagram documents.
    public nonisolated static var standardRegistrations: [Registration] {
        var registrations: [Registration] = []
        #if canImport(Mermaid)
        registrations.append(MermaidDiagramEngine.registration)
        #endif
        #if canImport(PlantUML)
        registrations.append(PlantUMLDiagramEngine.registration)
        #endif
        #if canImport(GraphViz)
        registrations.append(GraphvizDiagramEngine.registration)
        #endif
        #if canImport(VegaLite)
        registrations.append(VegaLiteDiagramEngine.registration)
        #endif
        #if canImport(ECharts)
        registrations.append(EChartsDiagramEngine.registration)
        #endif
        #if canImport(AntV)
        registrations.append(G2DiagramEngine.registration)
        #endif
        #if canImport(Plot)
        // Swift-Plot is built on DiagramKit and brings its own engine. This one adds gradients, patterns and the
        // shape of marks of a document style.
        registrations.append(PlotStyleEngine.registration)
        #endif
        #if canImport(CompositionDiagrams)
        // Swift-Composition-Graphics is built on DiagramKit and brings its own engines.
        // The document style of a request chooses between the rounded and the classic look. They come in below,
        // because they get the other engines for the diagrams that a composition brings along.
        let composition = registrations.count
        #endif
        #if canImport(TemporalDiagrams)
        // Swift-Temporal-Graphics is built on DiagramKit and brings its own engine.
        registrations += TemporalDiagramEngine.registrations
        #endif
        #if canImport(ColorGraphicsDiagrams)
        // Swift-Color-Graphics is built on DiagramKit and brings its own engine.
        registrations += ColorDiagramEngine.registrations
        #endif
        #if canImport(TypographyDiagrams) && canImport(CoreGraphics)
        // Swift-Typography-Graphics brings the engine; fonts come from the native provider over the
        // Swift-Fonts runtime projection that Swift-Typography pins. If that projection cannot be read
        // the engine is left out and the runtime reports it through its capability.
        if let provider = try? NativeFontProvider.bundled() {
            registrations.append(TypographyDiagramEngine.registration(
                options: TypographyDiagramOptions(provider: provider, providerVersion: typographyProviderVersion)))
        }
        #endif
        #if canImport(MapDiagrams)
        // Swift-Cartography is built on DiagramKit and brings its own engine with the
        // Natural Earth 1:50m pack; hosts that need 1:10m register `registrations(pack:)`.
        registrations += MapDiagramEngine.registrations
        #endif
        #if canImport(ChartGraphicsScene) && canImport(VectorKit)
        registrations.append(ChartGraphicsDiagramEngine.registration)
        #endif
        #if canImport(CoreText) && canImport(GraphGraphicsPDF)
        registrations.append(GraphGraphicsDiagramEngine.registration)
        #endif
        #if canImport(CompositionDiagrams)
        registrations.insert(contentsOf: CompositionLookEngine.registrations(nested: registrations), at: composition)
        #endif
        // Diagram documents name no engine. They are drawn by those above, so without any there is nothing to register.
        if !registrations.isEmpty { registrations.append(DiagramDocumentEngine.registration(engines: registrations)) }
        return registrations
    }

    /// The font evidence behind typography specimens: the native provider of Swift-Typography 0.2.
    /// Part of the artwork's engine version, so caches change with it.
    public nonisolated static let typographyProviderVersion = "swift-typography.0.3.native"

    /// A registry with every engine this build links. No engine is created
    /// until a diagram of its language is drawn.
    public static func standard() -> DiagramRegistry {
        // The standard registrations claim distinct languages, fences and extensions.
        try! DiagramRegistry(standardRegistrations)
    }
}

extension DiagramError {
    /// Any engine's error as a `DiagramError`.
    init(any error: any Error) {
        switch error {
        case let error as DiagramError: self = error
        default:
            #if canImport(Mermaid)
            if let error = error as? MermaidError { self.init(error); return }
            #endif
            #if canImport(ECharts)
            if let error = error as? EChartsError { self.init(error); return }
            #endif
            #if canImport(VegaLite)
            if let error = error as? VegaLiteError { self.init(error); return }
            #endif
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
