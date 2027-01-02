// SPDX-License-Identifier: Apache-2.0
#if canImport(ChartGraphicsCore) && canImport(ChartGraphicsStyles)
import ChartGraphicsCore
import ChartGraphicsStyles
import DesignTokensCore
import DiagramRuntime
import Diagrams
import Foundation
#if canImport(ChartGraphicsScene) && canImport(VectorKit)
import VectorKit
#endif

extension DiagramLanguage {
    /// Charts drawn by Swift-Chart-Graphics: one JSON document with a
    /// qualified selector, data, context and parameters. The name is older than
    /// the drawing, which Swift Charts has no part in any more.
    public static let swiftCharts = DiagramLanguage(id: "swift-charts")!
}

/// A validated `swift-charts` source, before anything is drawn. Works on
/// every platform.
///
/// ```json
/// {"selector": "keyed-measures/bar/vertical-category-column",
///  "data": [{"category": "North", "value": 12}, {"category": "South", "value": 18}],
///  "context": {"unit": "items", "categoryOrder": ["North", "South"]},
///  "theme": "editorial"}
/// ```
///
/// `annotations` are arrows with the change from one mark to another, and `valueBreak`
/// leaves out a stretch of the value axis. `dataTable` shows the numbers at the marks,
/// and `others` names the member that stands for several small ones; see `ChartRequest`.
/// `interaction` has the texts for the pointer, `{"hints": [{"at": {"category": "North"}, "text": "New shop"}]}`.
///
/// `parameters` and `theme` are optional. Without a `theme` the request's
/// appearance decides, `standard` when light and `midnight` when dark, and
/// `DiagramRequest.style` applies on top. A `theme` in the source wins over
/// the style, as in calendars.
public struct ChartGraphicsSource: Sendable {
    /// The checked request. Its context can carry pictures.
    let request: ChartRequest
    /// The chart as Swift-Chart-Graphics planned and checked it.
    public let plan: ChartPlan
    /// The style context of `diagram-v1`.
    public let theme: ChartTheme.Context
    /// The look: `diagram-rounded-v1` unless the source names another `profile`.
    public let profile: DiagramProfile
    /// The document style of the request, unless the source names a theme.
    public let style: ChartStyle?

    /// The longest source, in UTF-8 bytes.
    public static let maximumSourceLength = ChartGraphicsCore.JSONValue.Limits().bytes

    /// Reads and checks the source of `request`.
    public init(_ request: DiagramRequest) throws(DiagramError) {
        guard request.language == .swiftCharts else { throw .unsupportedLanguage(request.language) }
        guard request.source.utf8.count <= Self.maximumSourceLength else { throw .tooLong(limit: Self.maximumSourceLength) }
        do {
            guard var members = try ChartGraphicsCore.JSONValue(parsing: Data(request.source.utf8)).objectValue else {
                throw ChartIssue(.malformed, "a chart is a JSON object")
            }
            if let value = members.removeValue(forKey: "theme") {
                guard let name = value.stringValue, let theme = ChartTheme.Context(rawValue: name) else {
                    let names = ChartTheme.Context.allCases.map(\.rawValue).joined(separator: ", ")
                    throw ChartIssue(.unsupported, "a theme is one of \(names)", path: "/theme")
                }
                self.theme = theme
                style = nil
            } else {
                theme = request.appearance == .dark ? .midnight : .standard
                style = request.style.flatMap { $0.isEmptyApartFromLook ? nil : ChartStyle($0) }
            }
            if let value = members.removeValue(forKey: "profile") {
                guard let profile = value.stringValue.flatMap(DiagramProfile.init(rawValue:)) else {
                    let names = DiagramProfile.allCases.map(\.rawValue).joined(separator: ", ")
                    throw ChartIssue(.unsupported, "a profile is one of \(names)", path: "/profile")
                }
                self.profile = profile
            } else {
                profile = .rounded
            }
            let selector = members.removeValue(forKey: "selector")?.stringValue
            let data = members.removeValue(forKey: "data"), context = members.removeValue(forKey: "context")
            let parameters = members.removeValue(forKey: "parameters") ?? [:]
            let annotations = members.removeValue(forKey: "annotations"), valueBreak = members.removeValue(forKey: "valueBreak")
            let dataTable = members.removeValue(forKey: "dataTable"), others = members.removeValue(forKey: "others")
            let interaction = members.removeValue(forKey: "interaction")
            if let extra = members.keys.min() { throw ChartIssue(.malformed, "unknown field '\(extra)'", path: "/\(extra)") }
            guard let selector, let data, let context else {
                throw ChartIssue(.malformed, "selector, data and context are required")
            }
            // Only profiles that the package has evidence for. A planned or preview profile is not drawn.
            // A key of an earlier version leads to the type of today.
            guard try Self.qualified.get().contains(ChartContract.forward(from: selector)?.selector ?? selector) else {
                throw ChartIssue(.unknownSelector, "'\(selector)' is not a qualified chart", path: "/selector")
            }
            self.request = ChartRequest(selector: selector, data: data, context: context, parameters: parameters, annotations: annotations, valueBreak: valueBreak, dataTable: dataTable, others: others, interaction: interaction)
            plan = try ChartPlan(self.request)
        } catch {
            throw DiagramError(chart: error)
        }
    }

    /// The selectors Swift-Chart-Graphics has qualified.
    public static func qualifiedSelectors() throws -> Set<String> { try qualified.get() }

    private static let qualified = Result { Set(try ChartProfile.catalog().filter { $0.state == .qualified }.map(\.id)) }
}

extension ChartStyle {
    /// The colours, the font, the fills, the shape of marks, the place of values and the grid of a document style. Its text size stays out, because the
    /// charts are laid out with the sizes of their profile.
    init(_ style: DiagramStyle) {
        func rgb(_ color: DiagramColor) -> ChartRGB {
            ChartRGB(red: Double(color.red) / 255, green: Double(color.green) / 255, blue: Double(color.blue) / 255)
        }
        self.init(background: style.background.map(rgb), label: style.ink.map(rgb), stroke: style.lineColor.map(rgb),
                  accent: style.accent.map(rgb), palette: style.palette.map(rgb), fontFamily: style.fontFamily)
        fills = style.fills.map { fill in
            switch fill {
            case .plain: .plain
            case .gradient(let gradient): .gradient(angle: gradient.angle, stops: gradient.stops.map { .init(offset: $0.offset, color: rgb($0.color)) })
            case .pattern(let pattern): .pattern(pattern.name, background: pattern.background.map(rgb), size: pattern.size)
            }
        }
        (radius, gap, lift, lineWidth) = (style.marks.radius, style.marks.gap, style.marks.lift, style.marks.lineWidth)
        // Both sides write the same words, and an engine newer than the chart package may know one more.
        values = style.values.flatMap { ValuePlacement(rawValue: $0.rawValue) }
        grid = style.grid.flatMap { GridDensity(rawValue: $0.rawValue) }
    }
}

extension DiagramError {
    /// An error of Swift-Chart-Graphics. What the source causes is a parse error with the JSON pointer of the value.
    init(chart error: any Error) {
        switch error {
        case let error as DiagramError: self = error
        case let issue as ChartIssue where issue.code == .missingCatalog: self = .engine(issue.description)
        case let issue as ChartIssue: self = .parse(DiagramDiagnostic(message: issue.description))
        case ChartThemeError.paletteOverflow(let requested, let available):
            self = .parse(DiagramDiagnostic(message: "the chart needs \(requested) category colours; the style has \(available)"))
        case ChartThemeError.missingAsset(let name):
            self = .parse(DiagramDiagnostic(message: "the image '\(name)' is missing; a chart takes the pictures in its context"))
        default: self = .engine(String(describing: error))
        }
    }
}

#if canImport(ChartGraphicsScene) && canImport(VectorKit)
/// Quantitative charts through Swift-Chart-Graphics, as SVG, as a PDF page with embedded fonts made from that SVG,
/// and as the scene for a `DiagramSceneView` with selection (``Diagrams/DiagramArtwork/scene``).
///
/// The chart has the request's `DiagramRequest.chartSize` in points, else
/// 640 × 400, or larger if its data table needs that. A data table that has no room
/// in a chosen size is an error that names a size with room, so a table never goes
/// missing unnoticed. Fonts and colours come from the diagram profiles in Swift-Style-Engine,
/// chosen by the source's `profile` and `theme`. Without a `theme` in the source,
/// `DiagramRequest.style` applies on top: colours, font, gradients and patterns,
/// the shape of marks, the place of values and the grid.
///
/// The scene alone is made on every platform, see ``ChartGraphicsSource/scene(size:)``.
public final class ChartGraphicsDiagramEngine: DiagramEngine {
    /// The size of a chart without `DiagramRequest.chartSize`, in points.
    public nonisolated static let defaultSize = ChartGraphicsSource.defaultSize

    public nonisolated static let descriptor = DiagramEngineDescriptor(
        language: .swiftCharts, displayName: "Chart Graphics",
        engineVersion: "chart-graphics-\(DiagramScene.chartRendererVersion)+styles.\(ChartTheme.styleRevision.prefix(7))+swift-diagram-engine.4",
        upstreamVersion: DiagramScene.chartRendererVersion, package: "Swift-Chart-Graphics", fenceNames: ["swift-charts"],
        fileExtensions: ["chart.json"], sourceFormat: .json,
        maximumSourceLength: ChartGraphicsSource.maximumSourceLength, supportsDarkAppearance: true)

    /// A registration that creates an engine.
    public nonisolated static var registration: DiagramRegistry.Registration {
        DiagramRegistry.Registration(descriptor: descriptor) { ChartGraphicsDiagramEngine() }
    }

    public init() {}

    public func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        try request.style?.validate()
        let work = Task.detached(priority: Task.currentPriority) {
            let source = try ChartGraphicsSource(request)
            try Task.checkCancellation()
            let (scene, fonts) = try source.drawing(size: request.chartSize)
            try Task.checkCancellation()
            let svg = scene.svg(idPrefix: request.idPrefix ?? "")
            let pdf: Data
            do { pdf = try fonts.renderer(for: scene).pdf(from: svg).data } catch { throw DiagramError.engine(String(describing: error)) }
            var artwork = DiagramArtwork(language: request.language, pdf: pdf, svg: svg, width: scene.size.width, height: scene.size.height,
                                         engineVersion: Self.descriptor.engineVersion)
            artwork.scene = scene
            return artwork
        }
        return try await withTaskCancellationHandler { try await work.value } onCancel: { work.cancel() }
    }

    public func prewarm() async {
        await Task.detached(priority: Task.currentPriority) { _ = try? ChartFonts.shared.look(ChartFonts.Key(profile: .rounded, theme: .standard)) }.value
    }

    public func reset() { ChartFonts.shared.reset() }
}
#endif
#endif
