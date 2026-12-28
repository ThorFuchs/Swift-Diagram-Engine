// SPDX-License-Identifier: Apache-2.0
#if canImport(ChartGraphicsCore) && canImport(ChartGraphicsStyles)
import ChartGraphicsCore
import ChartGraphicsStyles
import DesignTokensCore
import DiagramRuntime
import Diagrams
import Foundation
#if canImport(ChartGraphicsExport)
import ChartGraphicsExport
import ChartGraphicsSwiftUI
#endif

extension DiagramLanguage {
    /// Charts drawn natively with Swift Charts: one JSON document with a
    /// qualified selector, data, context and parameters.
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
            if let extra = members.keys.min() { throw ChartIssue(.malformed, "unknown field '\(extra)'", path: "/\(extra)") }
            guard let selector, let data, let context else {
                throw ChartIssue(.malformed, "selector, data and context are required")
            }
            // Only profiles that the package has evidence for. A planned or preview profile is not drawn.
            // A key of an earlier version leads to the type of today.
            guard try Self.qualified.get().contains(ChartContract.forward(from: selector)?.selector ?? selector) else {
                throw ChartIssue(.unknownSelector, "'\(selector)' is not a qualified chart", path: "/selector")
            }
            self.request = ChartRequest(selector: selector, data: data, context: context, parameters: parameters, annotations: annotations, valueBreak: valueBreak, dataTable: dataTable, others: others)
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
    /// The colours, the font, the fills and the shape of marks of a document style. Its text size stays out, because the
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

#if canImport(ChartGraphicsExport)
/// Quantitative charts through Swift-Chart-Graphics: Swift Charts and SwiftUI,
/// drawn into a PDF page with embedded fonts. There is no SVG.
///
/// The chart has the request's `DiagramRequest.chartSize` in points, else
/// 640 × 400, or larger if its data table needs that. A data table that has no room
/// in a chosen size is an error that names a size with room, so a table never goes
/// missing unnoticed. Fonts and colours come from the diagram profiles in Swift-Styles,
/// chosen by the source's `profile` and `theme`. Without a `theme` in the source,
/// `DiagramRequest.style` applies on top: colours, font, gradients and patterns,
/// and the shape of marks.
@MainActor
public final class ChartGraphicsDiagramEngine: DiagramEngine {
    /// `ChartScene.rendererVersion`, which is isolated to the main actor. A test compares them.
    nonisolated static let rendererVersion = "6"
    /// The size of a chart without `DiagramRequest.chartSize`, in points.
    public nonisolated static let defaultSize = DiagramSize(width: 640, height: 400)

    /// Swift Charts is part of the system and its layout differs between releases, so the system version belongs to the artwork's version.
    public nonisolated static let descriptor: DiagramEngineDescriptor = {
        let system = ProcessInfo.processInfo.operatingSystemVersion
        let version = "\(system.majorVersion).\(system.minorVersion).\(system.patchVersion)"
        return DiagramEngineDescriptor(
            language: .swiftCharts, displayName: "Swift Charts",
            engineVersion: "chart-graphics-\(rendererVersion)+styles.\(ChartTheme.styleRevision.prefix(7))"
                + "+\(DiagramPlatform.current.rawValue).\(version)+swift-diagram-engine.3",
            upstreamVersion: rendererVersion, package: "Swift-Chart-Graphics", fenceNames: ["swift-charts"],
            fileExtensions: ["chart.json"], sourceFormat: .json,
            maximumSourceLength: ChartGraphicsSource.maximumSourceLength, supportsDarkAppearance: true)
    }()

    /// A registration that creates an engine.
    public nonisolated static var registration: DiagramRegistry.Registration {
        DiagramRegistry.Registration(descriptor: descriptor) { ChartGraphicsDiagramEngine() }
    }

    /// Fonts and colours are resolved once per theme and style.
    private struct Look: Hashable {
        let profile: DiagramProfile, theme: ChartTheme.Context
        var style: ChartStyle?
    }

    private var appearances: [Look: ChartAppearance] = [:]

    public init() {}

    public func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        try request.style?.validate()
        let source = try await Task.detached(priority: Task.currentPriority) { try ChartGraphicsSource(request) }.value
        try Task.checkCancellation()
        var size = request.chartSize ?? Self.defaultSize
        do {
            let (first, needed) = try draw(source, size)
            var pdf = first
            if let needed {
                let larger = try fitting(source, needed, from: size)
                guard request.chartSize == nil, let larger else { throw Self.missingTable(in: size, fits: larger?.size) }
                (pdf, size) = larger
            }
            return DiagramArtwork(language: request.language, pdf: pdf, svg: nil, width: size.width, height: size.height,
                                  engineVersion: Self.descriptor.engineVersion)
        } catch let error as CancellationError {
            throw error
        } catch ChartExportError.invalidFrame {
            throw DiagramError.invalidOptions("a chart is at most \(Int(ChartExport.largestSide)) points wide and high")
        } catch {
            throw DiagramError(chart: error)
        }
    }

    /// The page, and the size that a data table needs if the page has none for lack of room.
    private func draw(_ source: ChartGraphicsSource, _ size: DiagramSize) throws -> (pdf: Data, sizeForTable: CGSize?) {
        let scene = try ChartScene(plan: source.plan, appearance: appearance(Look(profile: source.profile, theme: source.theme, style: source.style)),
                                   assets: ChartPictures.images(in: source.request))
        let pdf = try ChartExport.pdf(scene, size: CGSize(width: size.width, height: size.height))
        return (pdf, scene.log.sizeForTable)
    }

    /// The chart in a size that has room for its table. Titles and names break differently in a larger chart, so it is tried.
    private func fitting(_ source: ChartGraphicsSource, _ needed: CGSize, from size: DiagramSize) throws -> (pdf: Data, size: DiagramSize)? {
        var next = Self.size(for: needed, from: size)
        for _ in 0..<4 {
            try Task.checkCancellation()
            guard let larger = next else { return nil }
            let (pdf, more) = try draw(source, larger)
            guard let more else { return (pdf, larger) }
            next = Self.size(for: more, from: larger)
        }
        return nil
    }

    private static func missingTable(in size: DiagramSize, fits: DiagramSize?) -> DiagramError {
        func text(_ size: DiagramSize) -> String { String(format: "%g × %g", size.width, size.height) }
        guard let fits else { return .invalidOptions("the data table has no room in a chart of \(text(size)) points; draw fewer marks, or leave out the table") }
        return .invalidOptions("the data table has no room in a chart of \(text(size)) points; it fits \(text(fits)). Make the chart larger, or leave out the table")
    }

    /// `needed` in whole points. A side that is long enough stays. Nil if no chart is that large.
    private static func size(for needed: CGSize, from size: DiagramSize) -> DiagramSize? {
        let width = max(size.width, needed.width.rounded(.up)), height = max(size.height, needed.height.rounded(.up))
        guard width <= ChartExport.largestSide, height <= ChartExport.largestSide, width > size.width || height > size.height else { return nil }
        return DiagramSize(width: width, height: height)
    }

    public func prewarm() async { _ = try? appearance(Look(profile: .rounded, theme: .standard)) }

    public func reset() { appearances.removeAll() }

    private func appearance(_ look: Look) throws -> ChartAppearance {
        if let known = appearances[look] { return known }
        let theme = try ChartTheme(profile: look.profile, context: look.theme)
        let made = try ChartAppearance(theme: look.style.map(theme.styled) ?? theme)
        // A host that lets people change a style would otherwise keep every step of it.
        if appearances.count >= 16 { appearances.removeAll() }
        appearances[look] = made
        return made
    }
}
#endif
#endif
