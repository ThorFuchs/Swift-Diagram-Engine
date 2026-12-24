// SPDX-License-Identifier: Apache-2.0
#if canImport(GraphGraphicsCore)
import Diagrams
import Foundation
import GraphGraphicsCore
#if canImport(CoreText) && canImport(GraphGraphicsPDF)
import GraphGraphicsPDF
#endif

extension DiagramLanguage {
    /// Trees and mind maps placed natively: one JSON document with a
    /// qualified selector, rows and their context.
    public static let graph = DiagramLanguage(id: "graph")!
}

/// A validated `graph` source: one tree, not measured or placed yet. Works on
/// every platform.
///
/// The rows name each node and its parent, or give the path from the root:
///
/// ```json
/// {"selector": "trees/mindmap/mindmap",
///  "data": [{"node": "Garden"}, {"node": "Plants", "parent": "Garden"}]}
/// {"selector": "trees/tree/tidy-tree",
///  "data": [{"path": "root"}, {"path": "root/A"}],
///  "context": {"pathDelimiter": "/", "rootIdentity": "root"}}
/// ```
///
/// The selector chooses the layout and nothing replaces it. Rows keep their
/// order: siblings are never sorted.
public struct GraphGraphicsSource: Sendable {
    /// The types this engine draws, by selector.
    public enum Layout: String, Sendable, CaseIterable {
        case indentedTree = "trees/tree/indented-tree"
        case tidyTree = "trees/tree/tidy-tree"
        case radialTree = "trees/tree/radial-node-tree"
        case mindmap = "trees/mindmap/mindmap"
    }

    /// One node. A root has no parent.
    public struct Node: Hashable, Sendable {
        public let id: String
        public let label: String
        public let parent: String?
    }

    public let layout: Layout
    public let nodes: [Node]

    /// The longest source, in UTF-8 bytes.
    public static let maximumSourceLength = 4 << 20

    /// Reads and checks the source of `request`.
    public init(_ request: DiagramRequest) throws(DiagramError) {
        guard request.language == .graph else { throw .unsupportedLanguage(request.language) }
        guard request.source.utf8.count <= Self.maximumSourceLength else { throw .tooLong(limit: Self.maximumSourceLength) }
        do {
            let payload = try JSONDecoder().decode(Payload.self, from: Data(request.source.utf8))
            guard let layout = Layout(rawValue: payload.selector) else {
                throw Problem("'\(payload.selector)' is not one of \(Layout.allCases.map(\.rawValue).joined(separator: ", "))", at: "/selector")
            }
            self.layout = layout
            let showLabels = payload.parameters?.showLabels ?? true
            nodes = try payload.nodes().map { showLabels ? $0 : Node(id: $0.id, label: "", parent: $0.parent) }
        } catch let error as Problem {
            throw .parse(DiagramDiagnostic(message: error.description))
        } catch let error as DecodingError {
            throw .parse(DiagramDiagnostic(message: Problem(error).description))
        } catch {
            throw .engine(String(describing: error))
        }
    }

    /// The placed tree. `measure` gives the box that fits a label, with the font that will draw it.
    public func scene(measure: (NodeID, String) throws -> MeasuredNode) throws(DiagramError) -> GraphScene {
        do {
            let items = try nodes.map { TreeItem(try measure(.init($0.id), $0.label), parent: $0.parent.map { .init($0) }) }
            return switch layout {
            case .indentedTree: try IndentedTreeLayout().layout(items)
            case .tidyTree: try TidyTreeLayout().layout(items)
            case .radialTree: try RadialTreeLayout().layout(items)
            case .mindmap: try MindMapLayout().layout(items)
            }
        } catch {
            throw DiagramError(graph: error)
        }
    }

    /// The paint and font of `request`: its document style over the light or dark standard.
    public func style(for request: DiagramRequest) -> GraphStyle {
        let base: GraphStyle = request.appearance == .dark ? .dark : .light
        let given = request.style
        func color(_ value: DiagramColor?, _ standard: GraphColor) -> GraphColor {
            guard let value else { return standard }
            return GraphColor(red: Double(value.red) / 255, green: Double(value.green) / 255, blue: Double(value.blue) / 255,
                              alpha: Double(value.alpha) / 255)
        }
        var style = GraphStyle(ink: color(given?.ink, base.nodeLabel), paper: given?.background.map { color($0, base.nodeFill) },
                               rule: color(given?.lineColor, base.edge), accent: color(given?.accent, base.nodeStroke))
        if let node = given?.part(.node) {
            style.nodeFill = color(node.fill, style.nodeFill)
            style.nodeStroke = color(node.lineColor, style.nodeStroke)
            style.nodeLabel = color(node.ink, style.nodeLabel)
            if let width = node.lineWidth { style.nodeBorderWidth = width }
            if let radius = node.radius { style.cornerRadius = radius }
            style.edge = color(given?.part(.edge).lineColor, style.edge)
        }
        style.font = .init(name: given?.fontFamily, size: given?.fontSize ?? base.font.size)
        if layout == .indentedTree {
            style.nodeAlignment = .leading
            style.nodePadding = 12
        }
        return style
    }
}

// MARK: - Reading

private struct Problem: Error, CustomStringConvertible {
    let message: String, path: String
    init(_ message: String, at path: String) { (self.message, self.path) = (message, path) }

    init(_ error: DecodingError) {
        func pointer(_ path: [any CodingKey]) -> String { path.map { "/" + ($0.intValue.map(String.init) ?? $0.stringValue) }.joined() }
        switch error {
        case .keyNotFound(let key, let context): self.init("'\(key.stringValue)' is missing", at: pointer(context.codingPath))
        case .typeMismatch(_, let context), .valueNotFound(_, let context), .dataCorrupted(let context):
            self.init(context.debugDescription, at: pointer(context.codingPath))
        @unknown default: self.init(String(describing: error), at: "")
        }
    }

    var description: String { path.isEmpty ? message : "\(path): \(message)" }
}

private struct AnyKey: CodingKey {
    let stringValue: String
    var intValue: Int? { nil }
    init(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
}

extension Decoder {
    /// A misspelled field is an error, not a silently different drawing.
    fileprivate func allow<Key: CodingKey & CaseIterable>(only keys: Key.Type) throws -> KeyedDecodingContainer<Key> {
        let known = Set(keys.allCases.map(\.stringValue))
        if let extra = try container(keyedBy: AnyKey.self).allKeys.map(\.stringValue).filter({ !known.contains($0) }).min() {
            throw DecodingError.dataCorrupted(.init(codingPath: codingPath, debugDescription: "unknown field '\(extra)'"))
        }
        return try container(keyedBy: keys)
    }
}

private struct Payload: Decodable {
    struct Row: Decodable {
        enum Key: String, CodingKey, CaseIterable { case node, label, parent, depth, row, path }
        let node, label, parent, path: String?
        let depth, row: Int?

        init(from decoder: any Decoder) throws {
            let values = try decoder.allow(only: Key.self)
            node = try values.decodeIfPresent(String.self, forKey: .node)
            label = try values.decodeIfPresent(String.self, forKey: .label)
            parent = try values.decodeIfPresent(String.self, forKey: .parent)
            path = try values.decodeIfPresent(String.self, forKey: .path)
            depth = try values.decodeIfPresent(Int.self, forKey: .depth)
            row = try values.decodeIfPresent(Int.self, forKey: .row)
        }
    }

    struct Context: Decodable {
        enum Key: String, CodingKey, CaseIterable { case rootSentinel, rowOrder, pathDelimiter, rootIdentity }
        let rootSentinel, rowOrder, pathDelimiter, rootIdentity: String?

        init(from decoder: any Decoder) throws {
            let values = try decoder.allow(only: Key.self)
            rootSentinel = try values.decodeIfPresent(String.self, forKey: .rootSentinel)
            rowOrder = try values.decodeIfPresent(String.self, forKey: .rowOrder)
            pathDelimiter = try values.decodeIfPresent(String.self, forKey: .pathDelimiter)
            rootIdentity = try values.decodeIfPresent(String.self, forKey: .rootIdentity)
        }
    }

    /// A tree is as large as its content, so `width` and `height` of the catalogue's contract are read and not used.
    struct Parameters: Decodable {
        enum Key: String, CodingKey, CaseIterable { case showLabels, width, height }
        let showLabels: Bool?

        init(from decoder: any Decoder) throws {
            let values = try decoder.allow(only: Key.self)
            showLabels = try values.decodeIfPresent(Bool.self, forKey: .showLabels)
            _ = try values.decodeIfPresent(Double.self, forKey: .width)
            _ = try values.decodeIfPresent(Double.self, forKey: .height)
        }
    }

    enum Key: String, CodingKey, CaseIterable { case selector, data, context, parameters }
    let selector: String
    let data: [Row]
    let context: Context?
    let parameters: Parameters?

    init(from decoder: any Decoder) throws {
        let values = try decoder.allow(only: Key.self)
        selector = try values.decode(String.self, forKey: .selector)
        data = try values.decode([Row].self, forKey: .data)
        context = try values.decodeIfPresent(Context.self, forKey: .context)
        parameters = try values.decodeIfPresent(Parameters.self, forKey: .parameters)
    }

    /// The rows as nodes. The layout checks what makes them one tree: one root, known parents, no cycle.
    func nodes() throws -> [GraphGraphicsSource.Node] {
        guard !data.isEmpty else { throw Problem("a tree has at least one row", at: "/data") }
        return data.contains { $0.path != nil } ? try fromPaths() : try fromParents()
    }

    private func fromPaths() throws -> [GraphGraphicsSource.Node] {
        guard let delimiter = context?.pathDelimiter, !delimiter.isEmpty else { throw Problem("'pathDelimiter' is missing", at: "/context") }
        return try data.enumerated().map { index, row in
            guard let path = row.path, row.node == nil, row.parent == nil, row.depth == nil, row.row == nil else {
                throw Problem("every row gives a path, or every row gives a node", at: "/data/\(index)")
            }
            let parts = path.components(separatedBy: delimiter)
            guard parts.allSatisfy({ !$0.isEmpty }) else { throw Problem("'\(path)' has an empty step", at: "/data/\(index)/path") }
            if let root = context?.rootIdentity, parts[0] != root {
                throw Problem("'\(path)' does not start at the root '\(root)'", at: "/data/\(index)/path")
            }
            return .init(id: path, label: row.label ?? parts[parts.count - 1],
                         parent: parts.count == 1 ? nil : parts.dropLast().joined(separator: delimiter))
        }
    }

    private func fromParents() throws -> [GraphGraphicsSource.Node] {
        var rows = Array(data.enumerated())
        if rows.contains(where: { $0.element.row != nil }) {
            // The declared order: 0, 1, 2 … without gaps.
            rows.sort { ($0.element.row ?? -1, $0.offset) < ($1.element.row ?? -1, $1.offset) }
            for (position, row) in rows.enumerated() where row.element.row != position {
                throw Problem("the rows are numbered from 0 without gaps or repeats", at: "/data/\(row.offset)/row")
            }
        }
        var depths: [String: Int] = [:]
        return try rows.map { index, row in
            guard let id = row.node, !id.isEmpty else { throw Problem("'node' is missing", at: "/data/\(index)") }
            let parent = row.parent == context?.rootSentinel ? nil : row.parent
            if let depth = row.depth {
                guard parent.map({ depths[$0] == depth - 1 }) ?? (depth == 0) else {
                    throw Problem("a root has depth 0; a child follows its parent and is one deeper", at: "/data/\(index)/depth")
                }
                depths[id] = depth
            }
            return .init(id: id, label: row.label ?? id, parent: parent)
        }
    }
}

extension DiagramError {
    /// An error of Swift-Graph-Graphics. What the tree causes is a parse error.
    init(graph error: any Error) {
        func parse(_ message: String) -> Self { .parse(DiagramDiagnostic(message: message)) }
        switch error {
        case let error as DiagramError: self = error
        case GraphIssue.emptyTree: self = parse("a tree has at least one node")
        case GraphIssue.invalidID(let id): self = parse("the node '\(id)' is there twice")
        case GraphIssue.missingNode(let id): self = parse("the parent '\(id.rawValue)' is not a node")
        case GraphIssue.multipleRoots(let first, let second): self = parse("a tree has one root, not '\(first.rawValue)' and '\(second.rawValue)'")
        case GraphIssue.multipleParents(let id): self = parse("the node '\(id.rawValue)' has two parents")
        case GraphIssue.cycle(let id): self = parse("the node '\(id.rawValue)' is below itself or has no way to a root")
        case GraphIssue.tooLarge: self = parse("a tree has at most \(GraphLimits.nodes) nodes")
        default: self = .engine(String(describing: error))
        }
    }
}

#if canImport(CoreText) && canImport(GraphGraphicsPDF)
/// Trees and mind maps through Swift-Graph-Graphics, as SVG and as a PDF page
/// with real text.
///
/// The document style sets font, ink, lines, accent and background. The
/// drawing is as large as the tree; `DiagramRequest.chartSize` is not used.
@MainActor
public final class GraphGraphicsDiagramEngine: DiagramEngine {
    public nonisolated static let descriptor = DiagramEngineDescriptor(
        language: .graph, displayName: "Graph Graphics", engineVersion: "graph-graphics-1+swift-diagram-engine.1",
        upstreamVersion: "1", package: "Swift-Graph-Graphics", fenceNames: ["graph"], fileExtensions: ["graph.json"],
        sourceFormat: .json, maximumSourceLength: GraphGraphicsSource.maximumSourceLength, supportsDarkAppearance: true)

    /// A registration that creates an engine.
    public nonisolated static var registration: DiagramRegistry.Registration {
        DiagramRegistry.Registration(descriptor: descriptor) { GraphGraphicsDiagramEngine() }
    }

    public init() {}

    public func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        try request.style?.validate()
        return try await Task.detached(priority: Task.currentPriority) {
            let source = try GraphGraphicsSource(request)
            var style = source.style(for: request)
            // Core Text would draw another font without a word. The system font is the declared one instead.
            if !GraphText(font: style.font).isAvailable { style.font.name = nil }
            let text = GraphText(font: style.font)
            let scene = try source.scene { try text.node(id: $0, label: $1) }
            try Task.checkCancellation()
            let renderer = GraphRenderer(scene, style: style)
            do {
                let canvas = renderer.drawing.canvas
                return DiagramArtwork(language: request.language, pdf: try renderer.pdf(), svg: SVGExporter(style: style).svg(scene),
                                      width: canvas.width, height: canvas.height, engineVersion: Self.descriptor.engineVersion)
            } catch {
                throw DiagramError(graph: error)
            }
        }.value
    }
}
#endif
#endif
