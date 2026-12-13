import Foundation
import CoreGraphics
import Mermaid
import KaTeX
import SwiftTypst
import ECharts
import VegaLite
import AntV
#if canImport(GraphViz)
import GraphViz
#endif
#if canImport(PlantUML)
import PlantUML
#endif

/// A drawn diagram: vector PDF, the SVG where the engine makes one, and
/// its size in points.
public struct Drawing: Sendable {
    public let pdf: Data
    public let svg: String?
    public let size: CGSize
    /// How long the engine took, in milliseconds.
    public let milliseconds: Double
}

/// What an example tells the engine besides its source: the size a chart
/// is designed for and the Graphviz layout engine.
public struct RenderHints: Hashable, Sendable {
    public var size: CGSize?
    public var layout: String?

    public init(size: CGSize? = nil, layout: String? = nil) {
        self.size = size
        self.layout = layout
    }

    public static let none = RenderHints()
}

/// Why a diagram did not draw, with the place in the source where the
/// engine names one (1-based line and column).
public struct DrawingFailure: Error, Sendable, Hashable, CustomStringConvertible {
    public let message: String
    public let line: Int?
    public let column: Int?

    public init(_ message: String, line: Int? = nil, column: Int? = nil) {
        self.message = message
        self.line = line
        self.column = column
    }

    public var description: String {
        switch (line, column) {
        case let (line?, column?): "Line \(line), column \(column): \(message)"
        case let (line?, nil): "Line \(line): \(message)"
        default: message
        }
    }
}

/// Draws a source with its engine. Every engine renders on the device,
/// offline; the JavaScript-based ones keep one warm instance each.
@MainActor public enum DiagramRenderer {
    /// The size the chart engines draw at, when the source doesn't set one.
    static let chartSize = CGSize(width: 760, height: 480)

    public static func draw(_ engine: DiagramEngine, source: String, dark: Bool,
                            hints: RenderHints = .none) async throws(DrawingFailure) -> Drawing {
        let chart = hints.size ?? chartSize
        let start = ContinuousClock.now
        func finish(pdf: Data, svg: String?, size: CGSize) -> Drawing {
            let elapsed = ContinuousClock.now - start
            let milliseconds = Double(elapsed.components.seconds) * 1000 + Double(elapsed.components.attoseconds) / 1e15
            return Drawing(pdf: pdf, svg: svg, size: size, milliseconds: milliseconds)
        }
        do {
            switch engine {
            case .mermaid:
                let artwork = try await MermaidRenderer.shared.render(source, theme: dark ? .dark : .default)
                return finish(pdf: artwork.pdf, svg: artwork.svg, size: artwork.size)
            case .katex:
                let artwork = try await KaTeXRenderer.shared.render(source, displayMode: true, fontSize: 30,
                                                                     color: dark ? "#FFFFFF" : "#000000")
                return finish(pdf: artwork.pdf, svg: nil, size: artwork.size)
            case .typst:
                let pdf = try await Task.detached(priority: .userInitiated) {
                    try TypstCompiler().compilePDF(source).pdf
                }.value
                return finish(pdf: pdf, svg: nil, size: firstPageSize(pdf))
            case .echarts:
                let options = EChartsOptions(width: chart.width, height: chart.height, theme: dark ? .dark : .default)
                let artwork = try await EChartsRenderer.shared.render(source, options: options)
                return finish(pdf: artwork.pdf, svg: artwork.svg, size: artwork.size)
            case .vegalite:
                let artwork = try await VegaLiteRenderer.shared.render(source, options: VegaLiteOptions(theme: dark ? .dark : .default))
                return finish(pdf: artwork.pdf, svg: artwork.svg, size: artwork.size)
            case .antv:
                let options = G2Options(width: chart.width, height: chart.height, theme: dark ? .classicDark : .classic)
                let artwork = try await G2Renderer.shared.render(source, options: options)
                return finish(pdf: artwork.pdf, svg: artwork.svg, size: artwork.size)
            case .graphviz:
                #if canImport(GraphViz)
                let layout = graphvizLayout(hints.layout ?? graphvizLayoutName(source))
                let (pdf, svg, size) = try await Task.detached(priority: .userInitiated) {
                    let drawing = try GraphvizEngine().svg(source, options: GraphvizOptions(layout: layout))
                    let pdf = try drawing.pdf()
                    return (pdf.data, drawing.svg, pdf.size)
                }.value
                return finish(pdf: pdf, svg: svg, size: size)
                #else
                throw DrawingFailure("This build doesn't include Swift-GraphViz.")
                #endif
            case .plantuml:
                #if canImport(PlantUML)
                let artwork = try await PlantUMLRenderer.shared.render(source, options: PlantUMLOptions(dark: dark))
                return finish(pdf: artwork.pdf, svg: artwork.svg, size: artwork.size)
                #else
                throw DrawingFailure("This build doesn't include Swift-PlantUML.")
                #endif
            }
        } catch let failure as DrawingFailure {
            throw failure
        } catch {
            throw Self.failure(error, source: source)
        }
    }

    /// Starts the JavaScript engines so the first diagram draws quickly.
    public static func prewarm() async {
        await MermaidRenderer.shared.prewarm()
        await VegaLiteRenderer.shared.prewarm()
        await EChartsRenderer.shared.prewarm()
        await G2Renderer.shared.prewarm()
        await KaTeXRenderer.shared.prewarm()
        #if canImport(PlantUML)
        await PlantUMLRenderer.shared.prewarm()
        #endif
    }

    /// The `layout=` a DOT source asks for, as Graphviz's `-K` would.
    nonisolated static func graphvizLayoutName(_ source: String) -> String? {
        let pattern = #"(?m)^\s*(?:graph\s*\[[^\]]*?)?\blayout\s*=\s*"?([a-z]+)"?"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: source, range: NSRange(source.startIndex..., in: source)),
              let range = Range(match.range(at: 1), in: source) else { return nil }
        return String(source[range])
    }

    #if canImport(GraphViz)
    nonisolated static func graphvizLayout(_ name: String?) -> GraphvizLayout {
        name.flatMap(GraphvizLayout.init(rawValue:)) ?? .dot
    }
    #endif

    nonisolated static func firstPageSize(_ pdf: Data) -> CGSize {
        guard let provider = CGDataProvider(data: pdf as CFData),
              let document = CGPDFDocument(provider),
              let page = document.page(at: 1) else { return .zero }
        return page.getBoxRect(.mediaBox).size
    }

    /// One failure type for every engine's errors.
    static func failure(_ error: any Error, source: String) -> DrawingFailure {
        switch error {
        case let error as MermaidError:
            switch error {
            case .parse(let diagnostic): DrawingFailure(diagnostic.message, line: diagnostic.line, column: diagnostic.column)
            case .tooLong: DrawingFailure("The diagram is too long.")
            case .invalidOptions(let message), .engine(let message): DrawingFailure(message)
            }
        case let error as KaTeXError:
            switch error {
            case .parse(let diagnostic): DrawingFailure(diagnostic.message, line: diagnostic.line, column: diagnostic.column)
            case .tooLong: DrawingFailure("The formula is too long.")
            case .invalidOptions(let message), .engine(let message): DrawingFailure(message)
            }
        case let error as EChartsError:
            switch error {
            case .parse(let diagnostic): DrawingFailure(diagnostic.message, line: diagnostic.line, column: diagnostic.column)
            case .tooLong: DrawingFailure("The option object is too long.")
            case .invalidOptions(let message), .engine(let message): DrawingFailure(message)
            }
        case let error as VegaLiteError:
            switch error {
            case .parse(let diagnostic): DrawingFailure(diagnostic.message, line: diagnostic.line, column: diagnostic.column)
            case .tooLong: DrawingFailure("The specification is too long.")
            case .invalidOptions(let message), .engine(let message): DrawingFailure(message)
            }
        case let error as AntVError:
            switch error {
            case .parse(let diagnostic): DrawingFailure(diagnostic.message, line: diagnostic.line, column: diagnostic.column)
            case .tooLong: DrawingFailure("The specification is too long.")
            case .invalidOptions(let message), .engine(let message): DrawingFailure(message)
            }
        case let error as TypstError:
            typstFailure(error, source: source)
        default:
            otherFailure(error)
        }
    }

    private static func otherFailure(_ error: any Error) -> DrawingFailure {
        #if canImport(PlantUML)
        if let error = error as? PlantUMLError {
            switch error {
            case .parse(let diagnostic): return DrawingFailure(diagnostic.message, line: diagnostic.line, column: diagnostic.column)
            case .tooLong: return DrawingFailure("The diagram is too long.")
            case .invalidOptions(let message), .engine(let message): return DrawingFailure(message)
            }
        }
        #endif
        #if canImport(GraphViz)
        if let error = error as? GraphvizError {
            return DrawingFailure(String(describing: error))
        }
        #endif
        return DrawingFailure(String(describing: error))
    }

    /// Typst names UTF-8 byte ranges; the editor wants a line and column.
    static func typstFailure(_ error: TypstError, source: String) -> DrawingFailure {
        let diagnostic = error.diagnostics.first { $0.severity == .error } ?? error.diagnostics.first
        guard let diagnostic, let offset = diagnostic.start else { return DrawingFailure(error.description) }
        let (line, column) = lineAndColumn(utf8Offset: offset, in: source)
        let hint = diagnostic.hints.first.map { " (\($0.message))" } ?? ""
        return DrawingFailure(diagnostic.message + hint, line: line, column: column)
    }

    /// The 1-based line and UTF-16 column of a UTF-8 offset.
    nonisolated static func lineAndColumn(utf8Offset: Int, in source: String) -> (Int, Int) {
        let utf8 = source.utf8
        let clamped = min(max(utf8Offset, 0), utf8.count)
        let index = utf8.index(utf8.startIndex, offsetBy: clamped)
        let before = source[..<index]
        let line = before.reduce(1) { $1 == "\n" ? $0 + 1 : $0 }
        let lineStart = before.lastIndex(of: "\n").map { source.index(after: $0) } ?? source.startIndex
        let column = source[lineStart..<index].utf16.count + 1
        return (line, column)
    }
}
