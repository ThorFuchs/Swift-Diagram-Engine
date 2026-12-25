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
/// `parameters` and `theme` are optional. Without a `theme` the request's
/// appearance decides: `standard` when light, `midnight` when dark.
public struct ChartGraphicsSource: Sendable {
    /// The checked request. Its context can carry pictures.
    let request: ChartRequest
    /// The chart as Swift-Chart-Graphics planned and checked it.
    public let plan: ChartPlan
    /// The style context of `diagram-v1`.
    public let theme: ChartTheme.Context
    /// The look: `diagram-rounded-v1` unless the source names another `profile`.
    public let profile: DiagramProfile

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
            } else {
                theme = request.appearance == .dark ? .midnight : .standard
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
            if let extra = members.keys.min() { throw ChartIssue(.malformed, "unknown field '\(extra)'", path: "/\(extra)") }
            guard let selector, let data, let context else {
                throw ChartIssue(.malformed, "selector, data and context are required")
            }
            // Only profiles that the package has evidence for. A planned or preview profile is not drawn.
            // A key of an earlier version leads to the type of today.
            guard try Self.qualified.get().contains(ChartContract.forward(from: selector)?.selector ?? selector) else {
                throw ChartIssue(.unknownSelector, "'\(selector)' is not a qualified chart", path: "/selector")
            }
            self.request = ChartRequest(selector: selector, data: data, context: context, parameters: parameters)
            plan = try ChartPlan(self.request)
        } catch {
            throw DiagramError(chart: error)
        }
    }

    /// The selectors Swift-Chart-Graphics has qualified.
    public static func qualifiedSelectors() throws -> Set<String> { try qualified.get() }

    private static let qualified = Result { Set(try ChartProfile.catalog().filter { $0.state == .qualified }.map(\.id)) }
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
/// 640 × 400. Fonts and colours come from the diagram profiles in Swift-Styles,
/// chosen by the source's `profile` and `theme`; `DiagramRequest.style` is only validated.
@MainActor
public final class ChartGraphicsDiagramEngine: DiagramEngine {
    /// `ChartScene.rendererVersion`, which is isolated to the main actor. A test compares them.
    nonisolated static let rendererVersion = "4"
    /// The size of a chart without `DiagramRequest.chartSize`, in points.
    public nonisolated static let defaultSize = DiagramSize(width: 640, height: 400)

    /// Swift Charts is part of the system and its layout differs between releases, so the system version belongs to the artwork's version.
    public nonisolated static let descriptor: DiagramEngineDescriptor = {
        let system = ProcessInfo.processInfo.operatingSystemVersion
        let version = "\(system.majorVersion).\(system.minorVersion).\(system.patchVersion)"
        return DiagramEngineDescriptor(
            language: .swiftCharts, displayName: "Swift Charts",
            engineVersion: "chart-graphics-\(rendererVersion)+styles.\(ChartTheme.styleRevision.prefix(7))"
                + "+\(DiagramPlatform.current.rawValue).\(version)+swift-diagram-engine.1",
            upstreamVersion: rendererVersion, package: "Swift-Chart-Graphics", fenceNames: ["swift-charts"],
            fileExtensions: ["chart.json"], sourceFormat: .json,
            maximumSourceLength: ChartGraphicsSource.maximumSourceLength, supportsDarkAppearance: true)
    }()

    /// A registration that creates an engine.
    public nonisolated static var registration: DiagramRegistry.Registration {
        DiagramRegistry.Registration(descriptor: descriptor) { ChartGraphicsDiagramEngine() }
    }

    /// Fonts and colours are resolved once per theme.
    private struct Look: Hashable {
        let profile: DiagramProfile, theme: ChartTheme.Context
    }

    private var appearances: [Look: ChartAppearance] = [:]

    public init() {}

    public func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        try request.style?.validate()
        let source = try await Task.detached(priority: Task.currentPriority) { try ChartGraphicsSource(request) }.value
        try Task.checkCancellation()
        let size = request.chartSize ?? Self.defaultSize
        do {
            let scene = try ChartScene(plan: source.plan, appearance: appearance(Look(profile: source.profile, theme: source.theme)),
                                       assets: ChartPictures.images(in: source.request))
            let pdf = try ChartExport.pdf(scene, size: CGSize(width: size.width, height: size.height))
            return DiagramArtwork(language: request.language, pdf: pdf, svg: nil, width: size.width, height: size.height,
                                  engineVersion: Self.descriptor.engineVersion)
        } catch ChartExportError.invalidFrame {
            throw DiagramError.invalidOptions("a chart is at most \(Int(ChartExport.largestSide)) points wide and high")
        } catch {
            throw DiagramError(chart: error)
        }
    }

    public func prewarm() async { _ = try? appearance(Look(profile: .rounded, theme: .standard)) }

    public func reset() { appearances.removeAll() }

    private func appearance(_ look: Look) throws -> ChartAppearance {
        if let known = appearances[look] { return known }
        let made = try ChartAppearance(theme: ChartTheme(profile: look.profile, context: look.theme))
        appearances[look] = made
        return made
    }
}
#endif
#endif
