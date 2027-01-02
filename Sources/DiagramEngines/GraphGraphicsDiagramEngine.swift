// SPDX-License-Identifier: Apache-2.0
#if canImport(GraphGraphicsCore)
import ColorKit
import Diagrams
import Foundation
import GraphGraphicsCore
import Paint
#if canImport(CoreText) && canImport(GraphGraphicsPDF)
import GraphGraphicsPDF
import GraphGraphicsScene
#endif

extension DiagramLanguage {
    /// Trees, mind maps and networks placed natively: one JSON document with a
    /// qualified selector, rows and their context.
    public static let graph = DiagramLanguage(id: "graph")!
}

/// A validated `graph` source: one tree or network, not measured or placed yet. Works on
/// every platform.
///
/// The rows of a tree name each node and its parent. The rows of a network are
/// its links:
///
/// ```json
/// {"selector": "trees/mindmap/mindmap",
///  "data": [{"node": "Garden"}, {"node": "Plants", "parent": "Garden"}]}
/// {"selector": "trees/tree/tidy-tree",
///  "data": [{"node": "root"}, {"node": "a", "parent": "root", "label": "A"}]}
/// {"selector": "graphs/network/radial-network",
///  "data": [{"source": "Router", "target": "Laptop", "label": "Wi-Fi"}],
///  "context": {"center": "Router"}}
/// ```
///
/// Two types have rows of their own: a machine with the computer network it is on, and a
/// step with those it waits for:
///
/// ```json
/// {"selector": "graphs/network/network-topology",
///  "data": [{"host": "web", "network": "DMZ", "address": "10.0.0.5"}]}
/// {"selector": "graphs/workflow/process-chain",
///  "data": [{"step": "Order"}, {"step": "Ship", "after": ["Order"], "owner": "Warehouse"}]}
/// ```
///
/// The ways of a control flow are its rows. Its nodes say which step is a start, an end, a
/// decision or data. In a process with lanes, each also has who does it:
///
/// ```json
/// {"selector": "graphs/workflow/control-flow",
///  "data": [{"source": "Known?", "target": "Greet", "label": "yes"}, {"source": "Known?", "target": "Ask", "label": "no"}],
///  "context": {"nodes": [{"node": "Known?", "kind": "decision"}, {"node": "Greet", "kind": "end"}, {"node": "Ask"}]}}
/// {"selector": "graphs/workflow/swimlane-process",
///  "data": [{"source": "Ask", "target": "Known?"}],
///  "context": {"nodes": [{"node": "Ask", "lane": "Guest"}, {"node": "Known?", "lane": "Host", "kind": "decision"}]}}
/// ```
///
/// Twelve more types have rows that only their layout can read, such as the branches of a decision
/// with their probabilities or the people of a family with both parents. What follows from the rows
/// is computed: whether a loop reinforces, how likely a fault is and what a decision is worth.
///
/// ```json
/// {"selector": "trees/tree/decision-tree",
///  "data": [{"node": "start", "kind": "decision"},
///           {"node": "new", "kind": "result", "parent": "start", "branch": "New product", "value": 100},
///           {"node": "old", "kind": "result", "parent": "start", "branch": "Keep the old one", "value": 70}]}
/// ```
///
/// The selector chooses the layout and nothing replaces it. Rows keep their
/// order: siblings are never sorted.
///
/// Sources of earlier versions are still read: the rows of a tree with a path
/// from the root or with a depth, and `graphs/network/prepared-directed-network`
/// with given positions, where no layout runs. There every node needs a position, and boxes and
/// labels that would cover each other are an error.
public struct GraphGraphicsSource: Sendable {
    /// The types this engine draws, by selector.
    public enum Layout: String, Sendable, CaseIterable {
        case indentedTree = "trees/tree/indented-tree"
        case tidyTree = "trees/tree/tidy-tree"
        case radialTree = "trees/tree/radial-node-tree"
        case mindmap = "trees/mindmap/mindmap"
        case workBreakdown = "trees/work-breakdown/work-breakdown"
        case directedNetwork = "graphs/network/directed-network"
        case preparedNetwork = "graphs/network/prepared-directed-network"
        case circularNetwork = "graphs/network/circular-network"
        case forceNetwork = "graphs/network/force-network"
        case clusteredNetwork = "graphs/network/clustered-network"
        case radialNetwork = "graphs/network/radial-network"
        case rankedNetwork = "graphs/network/rank-constrained-network"
        case networkTopology = "graphs/network/network-topology"
        case processChain = "graphs/workflow/process-chain"
        case controlFlow = "graphs/workflow/control-flow"
        case swimlaneProcess = "graphs/workflow/swimlane-process"
        case bipartiteNetwork = "graphs/network/bipartite-network"
        case bundledNetwork = "graphs/network/bundled-network"
        case causalLoop = "graphs/network/causal-loop"
        case conceptMap = "graphs/network/concept-map"
        case neuralNetwork = "graphs/network/neural-network"
        case ringNetwork = "graphs/network/ring-network"
        case valuedNetwork = "graphs/network/valued-network"
        case dataLineage = "graphs/workflow/data-lineage"
        case bowTie = "trees/cause-effect/bow-tie"
        case faultTree = "trees/cause-effect/fault-tree"
        case decisionTree = "trees/tree/decision-tree"
        case familyTree = "trees/tree/family-tree"

        /// Whether each row names a node and its parent. Bow-ties and families have rows of another kind.
        public var isTree: Bool { rawValue.hasPrefix("trees/") && self != .bowTie && self != .familyTree }
    }

    /// One node. A root and the nodes of a network have no parent.
    public struct Node: Hashable, Sendable {
        public let id: String
        public let label: String
        public let parent: String?
        /// A quiet second line, such as an owner or an address.
        public var detail: String?
    }

    /// One link of a network. The label is empty if it has none.
    public struct Link: Hashable, Sendable {
        public let source, target: String
        public let label: String
    }

    public let layout: Layout
    public let nodes: [Node]
    /// The links of a network in the order of the rows. Empty for a tree.
    public let links: [Link]
    private let network: Network?
    private let figure: (any GraphFigure)?

    /// The longest source, in UTF-8 bytes.
    public static let maximumSourceLength = 4 << 20

    /// The colors of groups without a document style. They show on light and dark pages.
    private static let palette = ["#2F6FB7", "#D9822B", "#3C8D5A", "#B8455A", "#8A5BB5", "#2A8C99", "#A07A1F", "#6B7280"]
        .compactMap { DiagramColor(hex: $0).map { GraphColor($0) } }

    /// Reads and checks the source of `request`.
    public init(_ request: DiagramRequest) throws(DiagramError) {
        guard request.language == .graph else { throw .unsupportedLanguage(request.language) }
        guard request.source.utf8.count <= Self.maximumSourceLength else { throw .tooLong(limit: Self.maximumSourceLength) }
        do {
            let source = Data(request.source.utf8)
            let selector = try JSONDecoder().decode(Selected.self, from: source).selector
            guard let layout = Layout(rawValue: selector) else {
                throw Problem("'\(selector)' is not one of \(Layout.allCases.map(\.rawValue).joined(separator: ", "))", at: "/selector")
            }
            self.layout = layout
            if let type = layout.figure {
                let given = request.style?.palette.map { GraphColor($0) } ?? []
                let figure = try type.init(source, palette: given.isEmpty ? Self.palette : given)
                (nodes, links, network, self.figure) = (figure.nodes, figure.links, nil, figure)
                return
            }
            figure = nil
            switch layout {
            case .networkTopology:
                (nodes, links, network) = try JSONDecoder().decode(TopologyPayload.self, from: source).graph()
                return
            case .processChain:
                (nodes, links, network) = try JSONDecoder().decode(ProcessPayload.self, from: source).graph()
                return
            case .controlFlow, .swimlaneProcess:
                (nodes, links, network) = try JSONDecoder().decode(FlowPayload.self, from: source).graph(lanes: layout == .swimlaneProcess)
                return
            default: break
            }
            guard layout.isTree else {
                let payload = try JSONDecoder().decode(NetworkPayload.self, from: source)
                let network = try payload.network(layout)
                (nodes, links, self.network) = (payload.nodes(), payload.links(), network)
                return
            }
            (links, network) = ([], nil)
            let payload = try JSONDecoder().decode(TreePayload.self, from: source)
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

    /// The placed tree or network. `measureText` gives the size of a text with the font that will
    /// draw it, and long labels break into lines. Without it, `measure` gives the box that fits a
    /// label in one line, and the labels of links, groups and levels take as much room as a box.
    ///
    /// A control flow is placed by `flowLayout` if there is one, such as `GraphvizGraphLayout` of
    /// Swift-Graph-Graphics. Nothing stands in for it when it fails or lacks a feature. No other type uses it.
    public func scene(measure: (NodeID, String) throws -> MeasuredNode,
                      measureText: ((String) throws -> MeasuredLabel)? = nil,
                      flowLayout: (any GraphLayoutProvider<MeasuredGraph>)? = nil) throws(DiagramError) -> GraphScene {
        func size(_ text: String) throws -> MeasuredLabel {
            if let measureText { return try measureText(text) }
            let box = try measure("text", text)
            return MeasuredLabel(text, width: box.width, height: box.height)
        }
        do {
            if let figure { return try withoutActuallyEscaping(size) { try figure.scene(GraphFigureText(line: $0)) } }
            if var network {
                if layout == .controlFlow { network.provider = flowLayout }
                return try network.fitted(layout, nodes: nodes, links: links, text: size)
            }
            let items = try nodes.map { node in
                let box = try measureText.map { try LabelBox(node, limit: layout == .radialTree ? 120 : 150, text: $0).node(node.id) }
                    ?? measure(.init(node.id), node.label)
                return TreeItem(box, parent: node.parent.map { .init($0) })
            }
            return switch layout {
            case .indentedTree: try IndentedTreeLayout(indent: 24, rowGap: 8).layout(items)
            case .tidyTree: try TidyTreeLayout(siblingGap: 10, subtreeGap: 18, levelGap: 36).layout(items, fitting: LabelBox.pageWidth, 376)
            case .radialTree: try RadialTreeLayout(ringGap: 20, nodeGap: 8, connector: .curve).layout(items)
            case .workBreakdown: try WorkBreakdownLayout(columnGap: 20, rowGap: 8, levelGap: 36).layout(items)
            default: try MindMapLayout(siblingGap: 10, subtreeGap: 18, levelGap: 36).layout(items)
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
            value.map { GraphColor($0) } ?? standard
        }
        var style = GraphStyle(ink: color(given?.ink, base.nodeLabel), paper: given?.background.map { color($0, base.nodeFill) },
                               rule: color(given?.lineColor, base.edge), accent: color(given?.accent, base.nodeStroke))
        // Without a background the page is unknown, and the appearance says whether it is light.
        let page = given?.background ?? (request.appearance == .dark ? DiagramColor(red: 0, green: 0, blue: 0) : DiagramColor(red: 255, green: 255, blue: 255))
        let paper = color(page, style.nodeLabel)
        (style.lineRadius, style.groupBorderWidth, style.markerLength) = (8, 0, 8)
        style.groupFill = style.nodeLabel.over(paper, 0.06)
        (style.groupLabel, style.edgeLabel) = (style.nodeLabel.quiet(on: [paper, style.groupFill]), style.nodeLabel.quiet(on: [paper, style.groupFill]))
        if let node = given?.part(.node) {
            style.nodeFill = color(node.fill, style.nodeFill)
            style.nodeStroke = color(node.lineColor, style.nodeStroke)
            style.nodeLabel = color(node.ink, style.nodeLabel)
            if let width = node.lineWidth { style.nodeBorderWidth = width }
            if let radius = node.radius { style.cornerRadius = radius }
            style.edge = color(given?.part(.edge).lineColor, style.edge)
        }
        if let group = given?.part(.group) {
            style.groupFill = color(group.fill, style.groupFill)
            style.groupStroke = color(group.lineColor, style.groupStroke)
            style.groupLabel = color(group.ink, style.groupLabel)
            if let width = group.lineWidth { style.groupBorderWidth = width }
        }
        if let given {
            style.edgeLabel = color(given.part(.edgeLabel).ink, style.edgeLabel)
            style.nodePattern = GraphFill(given.part(.node).fillStyle, color: style.nodeFill, page: page)
            style.groupPattern = GraphFill(given.part(.group).fillStyle, color: style.groupFill, page: page)
        }
        switch layout {
        case .ringNetwork:
            // Rings lie on each other, so an edge tells them apart.
            style.groupBorderWidth = max(style.groupBorderWidth ?? 0, 1)
            style.groupStroke = style.nodeLabel.over(paper, 0.3)
            style.nodeBorderWidth = max(style.nodeBorderWidth ?? 0, 1.5)
        case .neuralNetwork, .valuedNetwork, .faultTree, .decisionTree:
            // The shape of a mark without words has to be seen by itself.
            style.nodeBorderWidth = max(style.nodeBorderWidth ?? 0, 1.5)
            if layout == .decisionTree { style.cornerRadius = min(style.cornerRadius, 3) }
        default: break
        }
        style.nodeDetail = style.nodeLabel.quiet(on: [style.nodeFill.over(paper, 1)])
        style.font = .init(name: given?.fontFamily, size: given?.fontSize ?? base.font.size)
        if layout == .indentedTree {
            style.nodeAlignment = .leading
            style.nodePadding = 12
        } else if layout == .dataLineage {
            style.nodeAlignment = .leading
            style.nodePadding = 8
        } else {
            style.nodePadding = 7
        }
        return style
    }
}

extension GraphColor {
    init(_ color: DiagramColor) {
        self.init(red: Double(color.red) / 255, green: Double(color.green) / 255, blue: Double(color.blue) / 255, alpha: Double(color.alpha) / 255)
    }

    /// This color with `share` of its opacity over an opaque one.
    fileprivate func over(_ ground: GraphColor, _ share: Double) -> GraphColor {
        let top = alpha * share
        func mix(_ a: Double, _ b: Double) -> Double { b + (a - b) * top }
        return GraphColor(red: mix(red, ground.red), green: mix(green, ground.green), blue: mix(blue, ground.blue))
    }

    /// The quietest shade of a word's color that has 4.5 to 1 on every one of `grounds`.
    fileprivate func quiet(on grounds: [GraphColor]) -> GraphColor {
        func light(_ color: GraphColor) -> Double {
            func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 * linear(color.blue)
        }
        func contrast(_ a: Double, _ b: Double) -> Double { (max(a, b) + 0.05) / (min(a, b) + 0.05) }
        guard let first = grounds.first else { return self }
        return stride(from: 0.65, to: 1, by: 0.05).lazy.map { over(first, $0) }
            .first { word in grounds.allSatisfy { contrast(light(word), light($0)) >= 4.5 } } ?? self
    }
}

/// The lines of a label in its box: the name in up to `limit` points, then the quiet detail in one line.
struct LabelBox {
    /// The width of a text column, which a drawing should not exceed.
    static let pageWidth = 616.0

    let label: String
    /// The size of the text without the box.
    let width, height: Double
    let hasDetail: Bool

    /// `limit` is for text of 12 points and grows with the font.
    init(_ node: GraphGraphicsSource.Node, limit: Double, text: (String) throws -> MeasuredLabel) throws {
        // `LabelLines` cannot throw, so what goes wrong is thrown here.
        let size = try text(node.label).height / 15
        let lines = LabelLines(node.label, limit: limit * max(1, size)) { (try? text($0)) ?? MeasuredLabel($0, width: 1, height: 1) }
        let detail = try node.detail.map(text)
        label = lines.text + (detail.map { "\n" + $0.text } ?? "")
        (width, height) = (max(lines.width, detail?.width ?? 0), lines.height + (detail?.height ?? 0))
        hasDetail = detail != nil
    }

    func node(_ id: String, smallest: Double = 0, minimumWidth: Double = 0, group: String? = nil, cloud: Bool = false, shape: GraphNodeShape = .box) throws -> MeasuredNode {
        // An outline that is no box fits the text itself.
        let size = shape == .box ? (width: width + 24, height: height + 14) : shape.size(for: width, height: height)
        return try MeasuredNode(id: .init(id), label: label, width: max(size.width + (cloud ? GraphSymbol.size + GraphSymbol.spacing : 0), smallest, minimumWidth),
                                height: max(size.height, smallest), group: group.map { .init($0) }, symbol: cloud ? .cloud : nil, shape: shape,
                                detailLines: hasDetail ? 1 : 0)
    }
}

extension GraphFill {
    /// The gradient or pattern of a part whose plain color is `color`. Nil without one, and for a pattern that the
    /// tile catalog does not have, so that the part keeps its plain color.
    fileprivate init?(_ fill: DiagramFill?, color: GraphColor, page: DiagramColor) {
        func rgb(_ color: DiagramColor) -> RGBColor {
            RGBColor(red: Double(color.red) / 255, green: Double(color.green) / 255, blue: Double(color.blue) / 255)
        }
        switch fill {
        case nil, .plain: return nil
        case .gradient(let gradient):
            self = .gradient(angle: gradient.angle, stops: gradient.stops.map { .init(offset: $0.offset, color: GraphColor($0.color)) })
        case .pattern(let pattern):
            guard let tile = try? TileCatalog.bundled().pattern(pattern.name) else { return nil }
            // The shapes are opaque, so a translucent plain color counts as what it gives on the page.
            let paper = rgb(page)
            func over(_ top: Double, _ bottom: Double) -> Double { bottom + (top - bottom) * color.alpha }
            let opaque = RGBColor(red: over(color.red, paper.red), green: over(color.green, paper.green), blue: over(color.blue, paper.blue))
            let paint = TileFill(tile, color: opaque, page: paper, ground: pattern.background.map(rgb), cellWidth: pattern.size)
            func channel(_ channel: TileChannel) -> GraphColor? {
                guard let hex = try? paint.colors[channel]?.hex(), let color = RGBColor(hex: hex) else { return nil }
                return GraphColor(red: color.red, green: color.green, blue: color.blue)
            }
            guard let ground = channel(.background) else { return nil }
            self = .tile(GraphTile(width: paint.cellWidth, height: paint.cellHeight, background: ground,
                                   shapes: tile.shapes(width: paint.cellWidth, height: paint.cellHeight).compactMap { shape in
                guard let color = channel(shape.channel) else { return nil }
                return switch shape.outline {
                case .rectangle(let x, let y, let width, let height): .init(.rectangle(x: x, y: y, width: width, height: height), color: color)
                case .ellipse(let x, let y, let rx, let ry): .init(.ellipse(centerX: x, centerY: y, radiusX: rx, radiusY: ry), color: color)
                case .polygon(let corners): .init(.polygon(corners), color: color)
                }
            }))
        }
    }
}

// MARK: - Reading

struct Problem: Error, CustomStringConvertible {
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
    func allow<Key: CodingKey & CaseIterable>(only keys: Key.Type) throws -> KeyedDecodingContainer<Key> {
        let known = Set(keys.allCases.map(\.stringValue))
        if let extra = try container(keyedBy: AnyKey.self).allKeys.map(\.stringValue).filter({ !known.contains($0) }).min() {
            throw DecodingError.dataCorrupted(.init(codingPath: codingPath, debugDescription: "unknown field '\(extra)'"))
        }
        return try container(keyedBy: keys)
    }
}

private struct Selected: Decodable { let selector: String }

private struct TreePayload: Decodable {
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

private struct NetworkPayload: Decodable {
    struct Row: Decodable {
        enum Key: String, CodingKey, CaseIterable { case source, target, label, x1, y1, x2, y2 }
        let source, target: String
        let label: String?
        let x1, y1, x2, y2: Double?

        init(from decoder: any Decoder) throws {
            let values = try decoder.allow(only: Key.self)
            source = try values.decode(String.self, forKey: .source)
            target = try values.decode(String.self, forKey: .target)
            label = try values.decodeIfPresent(String.self, forKey: .label)
            x1 = try values.decodeIfPresent(Double.self, forKey: .x1)
            y1 = try values.decodeIfPresent(Double.self, forKey: .y1)
            x2 = try values.decodeIfPresent(Double.self, forKey: .x2)
            y2 = try values.decodeIfPresent(Double.self, forKey: .y2)
        }
    }

    struct Node: Decodable {
        enum Key: String, CodingKey, CaseIterable { case node, label, group, level }
        let node: String
        let label, group, level: String?

        init(from decoder: any Decoder) throws {
            let values = try decoder.allow(only: Key.self)
            node = try values.decode(String.self, forKey: .node)
            label = try values.decodeIfPresent(String.self, forKey: .label)
            group = try values.decodeIfPresent(String.self, forKey: .group)
            level = try values.decodeIfPresent(String.self, forKey: .level)
        }
    }

    struct Context: Decodable {
        enum Key: String, CodingKey, CaseIterable { case directed, nodes, center, levels, layout }
        let directed: Bool?
        let nodes: [Node]?
        let center: String?
        let levels: [String]?

        init(from decoder: any Decoder) throws {
            let values = try decoder.allow(only: Key.self)
            directed = try values.decodeIfPresent(Bool.self, forKey: .directed)
            nodes = try values.decodeIfPresent([Node].self, forKey: .nodes)
            center = try values.decodeIfPresent(String.self, forKey: .center)
            levels = try values.decodeIfPresent([String].self, forKey: .levels)
            // The name of the given layout. The positions are in the rows.
            _ = try values.decodeIfPresent(String.self, forKey: .layout)
        }
    }

    struct Parameters: Decodable {
        enum Key: String, CodingKey, CaseIterable { case direction, showLevels, nodeRadius, width, height }
        let direction: String?
        let showLevels: Bool?
        let nodeRadius, width, height: Double?

        init(from decoder: any Decoder) throws {
            let values = try decoder.allow(only: Key.self)
            direction = try values.decodeIfPresent(String.self, forKey: .direction)
            showLevels = try values.decodeIfPresent(Bool.self, forKey: .showLevels)
            nodeRadius = try values.decodeIfPresent(Double.self, forKey: .nodeRadius)
            width = try values.decodeIfPresent(Double.self, forKey: .width)
            height = try values.decodeIfPresent(Double.self, forKey: .height)
        }
    }

    enum Key: String, CodingKey, CaseIterable { case selector, data, context, parameters }
    let data: [Row]
    let context: Context?
    let parameters: Parameters?

    init(from decoder: any Decoder) throws {
        let values = try decoder.allow(only: Key.self)
        data = try values.decode([Row].self, forKey: .data)
        context = try values.decodeIfPresent(Context.self, forKey: .context)
        parameters = try values.decodeIfPresent(Parameters.self, forKey: .parameters)
    }

    /// The declared nodes in their order, or else the ends of the links as they first appear.
    func nodes() -> [GraphGraphicsSource.Node] {
        if let declared = context?.nodes { return declared.map { .init(id: $0.node, label: $0.label ?? $0.node, parent: nil) } }
        var seen: Set<String> = []
        return data.flatMap { [$0.source, $0.target] }.filter { seen.insert($0).inserted }.map { .init(id: $0, label: $0, parent: nil) }
    }

    func links() -> [GraphGraphicsSource.Link] {
        data.map { .init(source: $0.source, target: $0.target, label: $0.label ?? "") }
    }

    /// What `layout` needs besides nodes and links. A field that it can't draw is an error.
    func network(_ layout: GraphGraphicsSource.Layout) throws -> Network {
        guard !data.isEmpty else { throw Problem("a network has at least one link", at: "/data") }
        let declared = context?.nodes ?? []
        func refuse(_ given: Bool, _ field: String, at path: String, unless type: GraphGraphicsSource.Layout) throws {
            if given, layout != type { throw Problem("'\(field)' has no meaning for '\(layout.rawValue)'", at: path) }
        }
        try refuse(context?.center != nil, "center", at: "/context", unless: .radialNetwork)
        try refuse(context?.levels != nil || declared.contains { $0.level != nil }, "level", at: "/context", unless: .rankedNetwork)
        try refuse(declared.contains { $0.group != nil }, "group", at: "/context/nodes", unless: .clusteredNetwork)
        if let layout = [GraphGraphicsSource.Layout.directedNetwork, .preparedNetwork].first(where: { $0 == layout }), context?.directed == false {
            throw Problem("the links of '\(layout.rawValue)' have a direction", at: "/context/directed")
        }
        // A group has a message of its own below.
        if layout != .clusteredNetwork { try refuse(parameters?.direction != nil, "direction", at: "/parameters", unless: .rankedNetwork) }
        try refuse(parameters?.showLevels != nil, "showLevels", at: "/parameters", unless: .rankedNetwork)
        if layout != .preparedNetwork { try refuse(parameters?.nodeRadius != nil, "nodeRadius", at: "/parameters", unless: .directedNetwork) }
        try refuse(data.contains { ($0.x1 ?? $0.y1 ?? $0.x2 ?? $0.y2) != nil }, "x1", at: "/data", unless: .preparedNetwork)

        var network = Network(directed: context?.directed ?? false)
        switch layout {
        case .radialNetwork:
            guard let center = context?.center else { throw Problem("'center' is missing", at: "/context") }
            network.center = center
        case .clusteredNetwork:
            for node in declared { network.group[node.node] = node.group }
            if parameters?.direction ?? "down" != "down" {
                throw Problem("groups are placed by their links and have no direction", at: "/parameters/direction")
            }
        case .rankedNetwork:
            guard let levels = context?.levels else { throw Problem("'levels' is missing", at: "/context") }
            for (index, node) in declared.enumerated() {
                guard let level = node.level, levels.contains(level) else {
                    throw Problem("the level of '\(node.node)' is not one of levels", at: "/context/nodes/\(index)")
                }
                network.group[node.node] = level
            }
            let direction = parameters?.direction ?? "down"
            guard let direction = GraphDirection(rawValue: direction) else { throw Problem("'\(direction)' is no direction", at: "/parameters/direction") }
            network.levels = levels
            network.direction = direction
            network.showLevels = parameters?.showLevels ?? true
            if network.showLevels, let empty = levels.first(where: { !network.group.values.contains($0) }) {
                throw Problem("the level '\(empty)' has no node", at: "/context/levels")
            }
        case .directedNetwork:
            network.directed = true
            network.direction = .right
            network.smallest = 2 * (parameters?.nodeRadius ?? 0)
            if let index = data.firstIndex(where: { $0.source == $0.target }) {
                throw Problem("a link joins two different nodes here", at: "/data/\(index)")
            }
        case .preparedNetwork:
            network.directed = true
            network.size = (parameters?.width ?? 640, parameters?.height ?? 360)
            network.smallest = 2 * (parameters?.nodeRadius ?? 0)
            for (index, row) in data.enumerated() {
                guard let x1 = row.x1, let y1 = row.y1, let x2 = row.x2, let y2 = row.y2 else {
                    throw Problem("a link gives the positions x1, y1, x2 and y2", at: "/data/\(index)")
                }
                guard row.source != row.target else { throw Problem("a link joins two different nodes here", at: "/data/\(index)") }
                for (id, place) in [(row.source, GraphPoint(x: x1, y: y1)), (row.target, GraphPoint(x: x2, y: y2))] {
                    if let known = network.places.updateValue(place, forKey: id), known != place {
                        throw Problem("'\(id)' has two positions", at: "/data/\(index)")
                    }
                }
            }
            // A place that nobody gave would look like a given one.
            if let index = declared.firstIndex(where: { network.places[$0.node] == nil }) {
                throw Problem("'\(declared[index].node)' has no position, because no link names it", at: "/context/nodes/\(index)")
            }
        default: break
        }
        return network
    }
}

/// Machines and the computer networks they are on.
private struct TopologyPayload: Decodable {
    struct Row: Decodable {
        enum Key: String, CodingKey, CaseIterable { case host, network, address }
        let host, network: String
        let address: String?

        init(from decoder: any Decoder) throws {
            let values = try decoder.allow(only: Key.self)
            host = try values.decode(String.self, forKey: .host)
            network = try values.decode(String.self, forKey: .network)
            address = try values.decodeIfPresent(String.self, forKey: .address)
        }
    }

    struct Segment: Decodable {
        enum Key: String, CodingKey, CaseIterable { case network, address }
        let network: String
        let address: String?

        init(from decoder: any Decoder) throws {
            let values = try decoder.allow(only: Key.self)
            network = try values.decode(String.self, forKey: .network)
            address = try values.decodeIfPresent(String.self, forKey: .address)
        }
    }

    struct Context: Decodable {
        enum Key: String, CodingKey, CaseIterable { case networks }
        let networks: [Segment]?

        init(from decoder: any Decoder) throws {
            networks = try decoder.allow(only: Key.self).decodeIfPresent([Segment].self, forKey: .networks)
        }
    }

    /// The type has no parameters of its own. The drawing is as large as its content.
    struct Parameters: Decodable {
        enum Key: String, CodingKey, CaseIterable { case width, height }

        init(from decoder: any Decoder) throws {
            let values = try decoder.allow(only: Key.self)
            _ = try values.decodeIfPresent(Double.self, forKey: .width)
            _ = try values.decodeIfPresent(Double.self, forKey: .height)
        }
    }

    enum Key: String, CodingKey, CaseIterable { case selector, data, context, parameters }
    let data: [Row]
    let context: Context?

    init(from decoder: any Decoder) throws {
        let values = try decoder.allow(only: Key.self)
        data = try values.decode([Row].self, forKey: .data)
        context = try values.decodeIfPresent(Context.self, forKey: .context)
        _ = try values.decodeIfPresent(Parameters.self, forKey: .parameters)
    }

    /// A machine and a network can have the same name, so the kind is part of the id.
    func graph() throws -> ([GraphGraphicsSource.Node], [GraphGraphicsSource.Link], Network) {
        guard !data.isEmpty else { throw Problem("a network has at least one machine", at: "/data") }
        var pairs: Set<[String]> = [], addresses: Set<[String]> = []
        for (index, row) in data.enumerated() {
            guard !row.host.isEmpty else { throw Problem("a machine has a name", at: "/data/\(index)/host") }
            guard !row.network.isEmpty else { throw Problem("a network has a name", at: "/data/\(index)/network") }
            guard pairs.insert([row.host, row.network]).inserted else {
                throw Problem("'\(row.host)' is on '\(row.network)' twice", at: "/data/\(index)")
            }
            if let address = row.address, !addresses.insert([row.network, address]).inserted {
                throw Problem("the address '\(address)' is on '\(row.network)' twice", at: "/data/\(index)/address")
            }
        }
        var seen: Set<String> = []
        let hosts = data.map(\.host).filter { seen.insert($0).inserted }
        seen = []
        var segments = data.map(\.network).filter { seen.insert($0).inserted }.map { (name: $0, address: String?.none) }
        if let declared = context?.networks {
            var known: Set<String> = []
            for (index, segment) in declared.enumerated() {
                guard !segment.network.isEmpty else { throw Problem("a network has a name", at: "/context/networks/\(index)/network") }
                guard known.insert(segment.network).inserted else {
                    throw Problem("the network '\(segment.network)' is there twice", at: "/context/networks/\(index)")
                }
            }
            if let index = data.firstIndex(where: { !known.contains($0.network) }) {
                throw Problem("'\(data[index].network)' is not one of networks", at: "/data/\(index)/network")
            }
            segments = declared.map { ($0.network, $0.address) }
        }
        // A machine on one network has one address, and that stands in its box. Others have them at their links.
        let single = Set(hosts.filter { host in data.count { $0.host == host } == 1 })
        let nodes = segments.map { segment in
            GraphGraphicsSource.Node(id: "network " + segment.name, label: segment.name, parent: nil, detail: segment.address.flatMap { $0.isEmpty ? nil : $0 })
        } + hosts.map { host in
            let address = single.contains(host) ? data.first { $0.host == host }?.address : nil
            return .init(id: "host " + host, label: host, parent: nil, detail: address.flatMap { $0.isEmpty ? nil : $0 })
        }
        var network = Network(directed: false)
        network.clouds = Set(segments.map { "network " + $0.name })
        return (nodes, data.map { .init(source: "network " + $0.network, target: "host " + $0.host, label: single.contains($0.host) ? "" : $0.address ?? "") }, network)
    }
}

/// Steps and those they wait for.
private struct ProcessPayload: Decodable {
    struct Row: Decodable {
        enum Key: String, CodingKey, CaseIterable { case step, after, owner }
        let step: String
        let after: [String]?
        let owner: String?

        init(from decoder: any Decoder) throws {
            let values = try decoder.allow(only: Key.self)
            step = try values.decode(String.self, forKey: .step)
            after = try values.decodeIfPresent([String].self, forKey: .after)
            owner = try values.decodeIfPresent(String.self, forKey: .owner)
        }
    }

    /// The type has no context.
    struct Context: Decodable {
        init(from decoder: any Decoder) throws {
            if let extra = try decoder.container(keyedBy: AnyKey.self).allKeys.map(\.stringValue).min() {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "unknown field '\(extra)'"))
            }
        }
    }

    struct Parameters: Decodable {
        enum Key: String, CodingKey, CaseIterable { case direction, showOwner, width, height }
        let direction: String?
        let showOwner: Bool?

        init(from decoder: any Decoder) throws {
            let values = try decoder.allow(only: Key.self)
            direction = try values.decodeIfPresent(String.self, forKey: .direction)
            showOwner = try values.decodeIfPresent(Bool.self, forKey: .showOwner)
            _ = try values.decodeIfPresent(Double.self, forKey: .width)
            _ = try values.decodeIfPresent(Double.self, forKey: .height)
        }
    }

    enum Key: String, CodingKey, CaseIterable { case selector, data, context, parameters }
    let data: [Row]
    let parameters: Parameters?

    init(from decoder: any Decoder) throws {
        let values = try decoder.allow(only: Key.self)
        data = try values.decode([Row].self, forKey: .data)
        _ = try values.decodeIfPresent(Context.self, forKey: .context)
        parameters = try values.decodeIfPresent(Parameters.self, forKey: .parameters)
    }

    func graph() throws -> ([GraphGraphicsSource.Node], [GraphGraphicsSource.Link], Network) {
        guard !data.isEmpty else { throw Problem("a process has at least one step", at: "/data") }
        var steps: Set<String> = []
        for (index, row) in data.enumerated() {
            guard !row.step.isEmpty else { throw Problem("a step has a name", at: "/data/\(index)/step") }
            guard steps.insert(row.step).inserted else { throw Problem("the step '\(row.step)' is there twice", at: "/data/\(index)/step") }
        }
        for (index, row) in data.enumerated() {
            var given: Set<String> = []
            for (position, step) in (row.after ?? []).enumerated() {
                let path = "/data/\(index)/after/\(position)"
                guard steps.contains(step) else { throw Problem("'\(step)' is not a step", at: path) }
                guard given.insert(step).inserted else { throw Problem("'\(row.step)' waits for '\(step)' twice", at: path) }
            }
        }
        // Take away the steps that wait for nothing until none is left, or only a circle.
        var waiting = Dictionary(uniqueKeysWithValues: data.map { ($0.step, $0.after?.count ?? 0) }), following: [String: [String]] = [:]
        for row in data { for step in row.after ?? [] { following[step, default: []].append(row.step) } }
        var ready = data.map(\.step).filter { waiting[$0] == 0 }
        while let step = ready.popLast() {
            waiting[step] = nil
            for next in following[step] ?? [] {
                waiting[next]? -= 1
                if waiting[next] == 0 { ready.append(next) }
            }
        }
        if let index = data.firstIndex(where: { waiting[$0.step] != nil }) {
            throw Problem("'\(data[index].step)' waits for itself, or for steps that do", at: "/data/\(index)/after")
        }
        let name = parameters?.direction ?? "down"
        guard let direction = GraphDirection(rawValue: name), [.down, .right].contains(direction) else {
            throw Problem("'\(name)' is not one of down, right", at: "/parameters/direction")
        }
        var network = Network(directed: true)
        network.direction = direction
        network.isFree = parameters?.direction == nil
        let nodes = data.map { row in
            GraphGraphicsSource.Node(id: row.step, label: row.step, parent: nil,
                                     detail: parameters?.showOwner ?? true ? row.owner.flatMap { $0.isEmpty ? nil : $0 } : nil)
        }
        return (nodes, data.flatMap { row in (row.after ?? []).map { .init(source: $0, target: row.step, label: "") } }, network)
    }
}

/// Steps with their roles and the ways between them, with or without lanes of those who do them.
private struct FlowPayload: Decodable {
    struct Row: Decodable {
        enum Key: String, CodingKey, CaseIterable { case source, target, label }
        let source, target: String
        let label: String?

        init(from decoder: any Decoder) throws {
            let values = try decoder.allow(only: Key.self)
            source = try values.decode(String.self, forKey: .source)
            target = try values.decode(String.self, forKey: .target)
            label = try values.decodeIfPresent(String.self, forKey: .label)
        }
    }

    struct Node: Decodable {
        enum Key: String, CodingKey, CaseIterable { case node, lane, kind, label }
        enum Kind: String, Decodable { case start, end, step, decision, data }
        let node: String
        let kind: Kind
        let lane, label: String?

        init(from decoder: any Decoder) throws {
            let values = try decoder.allow(only: Key.self)
            node = try values.decode(String.self, forKey: .node)
            lane = try values.decodeIfPresent(String.self, forKey: .lane)
            kind = try values.decodeIfPresent(Kind.self, forKey: .kind) ?? .step
            label = try values.decodeIfPresent(String.self, forKey: .label)
        }

        var shape: GraphNodeShape {
            switch kind {
            case .start, .end: .capsule
            case .decision: .diamond
            case .data: .parallelogram
            case .step: .box
            }
        }
    }

    struct Context: Decodable {
        enum Key: String, CodingKey, CaseIterable { case nodes }
        let nodes: [Node]?

        init(from decoder: any Decoder) throws {
            nodes = try decoder.allow(only: Key.self).decodeIfPresent([Node].self, forKey: .nodes)
        }
    }

    /// The drawing is as large as its content.
    struct Parameters: Decodable {
        enum Key: String, CodingKey, CaseIterable { case direction, width, height }
        let direction: String?

        init(from decoder: any Decoder) throws {
            let values = try decoder.allow(only: Key.self)
            direction = try values.decodeIfPresent(String.self, forKey: .direction)
            _ = try values.decodeIfPresent(Double.self, forKey: .width)
            _ = try values.decodeIfPresent(Double.self, forKey: .height)
        }
    }

    enum Key: String, CodingKey, CaseIterable { case selector, data, context, parameters }
    let data: [Row]
    let context: Context?
    let parameters: Parameters?

    init(from decoder: any Decoder) throws {
        let values = try decoder.allow(only: Key.self)
        data = try values.decode([Row].self, forKey: .data)
        context = try values.decodeIfPresent(Context.self, forKey: .context)
        parameters = try values.decodeIfPresent(Parameters.self, forKey: .parameters)
    }

    /// Lanes need every step with its lane. Without lanes the steps can be left out, or have a name only.
    func graph(lanes: Bool) throws -> ([GraphGraphicsSource.Node], [GraphGraphicsSource.Link], Network) {
        guard !data.isEmpty else { throw Problem("a process has at least one way", at: "/data") }
        let name = parameters?.direction ?? (lanes ? "right" : "down")
        guard let direction = GraphDirection(rawValue: name), [.down, .right].contains(direction) else {
            throw Problem("'\(name)' is not one of down, right", at: "/parameters/direction")
        }
        if lanes, context?.nodes == nil { throw Problem(context == nil ? "'context' is missing" : "'nodes' is missing", at: context == nil ? "" : "/context") }
        var network = Network(directed: true), steps: Set<String> = []
        network.direction = direction
        network.isFree = parameters?.direction == nil
        for (index, node) in (context?.nodes ?? []).enumerated() {
            guard steps.insert(node.node).inserted else { throw Problem("the step '\(node.node)' is there twice", at: "/context/nodes/\(index)/node") }
            if lanes {
                guard let lane = node.lane else { throw Problem("'lane' is missing", at: "/context/nodes/\(index)") }
                guard !lane.isEmpty else { throw Problem("a lane has a name", at: "/context/nodes/\(index)/lane") }
                network.group[node.node] = lane
            } else if node.lane != nil {
                throw Problem("a control flow has no lanes", at: "/context/nodes/\(index)/lane")
            }
            network.shape[node.node] = node.shape
        }
        var ways: Set<[String]> = []
        for (index, row) in data.enumerated() {
            if context?.nodes != nil {
                for (end, step) in [("source", row.source), ("target", row.target)] where !steps.contains(step) {
                    throw Problem("'\(step)' is not one of nodes", at: "/data/\(index)/\(end)")
                }
            }
            guard ways.insert([row.source, row.target, row.label ?? ""]).inserted else {
                throw Problem("the way from '\(row.source)' to '\(row.target)' is there twice", at: "/data/\(index)")
            }
        }
        // Without a list, the steps stand in the order in which the ways name them.
        let nodes = context?.nodes?.map { GraphGraphicsSource.Node(id: $0.node, label: $0.label ?? $0.node, parent: nil) }
            ?? data.flatMap { [$0.source, $0.target] }.filter { steps.insert($0).inserted }.map { .init(id: $0, label: $0, parent: nil) }
        return (nodes, data.map { .init(source: $0.source, target: $0.target, label: $0.label ?? "") }, network)
    }
}

// MARK: - Networks

/// What a network declares besides its nodes and links.
private struct Network: Sendable {
    var directed: Bool
    var center = ""
    /// The group, level or lane of each node.
    var group: [String: String] = [:]
    var levels: [String] = []
    var showLevels = false
    var direction = GraphDirection.down
    /// The rows leave the direction to the drawing.
    var isFree = false
    /// The given positions, y up, and the size of the drawing they fill.
    var places: [String: GraphPoint] = [:]
    var size = (width: 0.0, height: 0.0)
    /// The least width and height of a box.
    var smallest = 0.0
    /// The outline of each node that is no box.
    var shape: [String: GraphNodeShape] = [:]
    /// The nodes with a cloud before their label.
    var clouds: Set<String> = []
    /// Places a control flow instead of the native layout.
    var provider: (any GraphLayoutProvider<MeasuredGraph>)?

    /// The direction that can be drawn larger, if the rows leave it open. A tie goes to the usual one.
    func fitted(_ layout: GraphGraphicsSource.Layout, nodes: [GraphGraphicsSource.Node], links: [GraphGraphicsSource.Link],
                text: (String) throws -> MeasuredLabel) throws -> GraphScene {
        let own = try scene(layout, nodes: nodes, links: links, text: text)
        // A page can go on below, but not to the side.
        guard isFree, own.width > LabelBox.pageWidth, provider?.capabilities.contains(.direction) ?? true else { return own }
        var turned = self
        turned.direction = direction == .right ? .down : .right
        let other = try turned.scene(layout, nodes: nodes, links: links, text: text)
        return other.width < own.width ? other : own
    }

    private func scene(_ layout: GraphGraphicsSource.Layout, nodes: [GraphGraphicsSource.Node], links: [GraphGraphicsSource.Link],
                       text: (String) throws -> MeasuredLabel) throws -> GraphScene {
        let clustered = layout == .clusteredNetwork || layout == .swimlaneProcess
        // Beside each other, levels are as wide as their boxes. So a box is at least as wide as the name above it.
        let wide = showLevels && (direction == .right || direction == .left)
        let limit: Double = switch layout {
        case .processChain, .swimlaneProcess, .controlFlow, .radialNetwork: 110
        default: 150
        }
        let boxes = try nodes.map { node in
            try LabelBox(node, limit: limit, text: text).node(
                node.id, smallest: smallest, minimumWidth: wide ? try group[node.id].map { try text($0).width } ?? 0 : 0,
                group: clustered ? group[node.id] : nil, cloud: clouds.contains(node.id), shape: shape[node.id] ?? .box)
        }
        var seen: Set<String> = []
        let groups = clustered ? nodes.compactMap { group[$0.id] }.filter { seen.insert($0).inserted } : []
        // Links have no name of their own, so their place in the rows tells two between the same nodes apart.
        let graph = try MeasuredGraph(
            direction: direction, nodes: boxes, groups: groups.map { .init(id: .init($0), label: try text($0)) },
            edges: links.enumerated().map { index, link in
                .init(id: .init("link \(index)"), source: .node(.init(link.source)), target: .node(.init(link.target)),
                      arrows: directed ? .forward : .none, label: link.label.isEmpty ? nil : try text(link.label))
            })
        if let provider { return try Self.place(graph, with: provider) }
        switch layout {
        case .circularNetwork: return try CircularNetworkLayout().layout(graph)
        case .swimlaneProcess: return try SwimlaneLayout(stepGap: 28).layout(graph)
        case .clusteredNetwork: return try ClusteredNetworkLayout(edgeLength: 40).layout(graph)
        case .radialNetwork: return try RadialNetworkLayout(ringGap: 28).layout(RootedGraph(graph, root: .init(center)))
        case .rankedNetwork:
            let ranks = levels.map { level in nodes.filter { group[$0.id] == level }.map { NodeID($0.id) } }
            let scene = try RankedNetworkLayout(rankGap: 44).layout(RankedGraph(graph, ranks: ranks))
            return showLevels ? try withLevels(scene, text: text) : scene
        case .directedNetwork, .processChain, .controlFlow:
            return try RankedNetworkLayout(rankGap: 40, nodeGap: 20).layout(RankedGraph(graph, ranks: Self.ranks(nodes.map(\.id), links)))
        case .networkTopology: return try ForceNetworkLayout(edgeLength: 26).layout(graph)
        case .preparedNetwork: return try prepared(graph)
        default: return try ForceNetworkLayout().layout(graph)
        }
    }

    /// The scene of a provider that the host chose. It has to draw what it was asked for: a feature that the provider
    /// lacks is an error, and so is a scene with other nodes, groups or links.
    private static func place<Provider: GraphLayoutProvider<MeasuredGraph>>(_ graph: MeasuredGraph, with provider: Provider) throws -> GraphScene {
        try provider.requireCapabilities(for: graph)
        // Not among the features that a graph requires, because every layout has a direction of its own.
        if graph.direction != .down, !provider.capabilities.contains(.direction) {
            throw GraphIssue.unsupported(.direction, provider: provider.identity.name, element: nil)
        }
        let scene = try provider.layout(graph)
        func same(_ edge: GraphScene.Edge, _ given: MeasuredEdge) -> Bool {
            edge.id == given.id && edge.source == given.source && edge.target == given.target && edge.arrows == given.arrows
                && edge.isConstraint == given.isConstraint && (edge.isConstraint || edge.label?.text == given.label?.text)
        }
        guard scene.nodes.map(\.value) == graph.nodes, Set(scene.groups.map(\.id)) == Set(graph.groups.map(\.id)),
              scene.edges.count == graph.edges.count, zip(scene.edges, graph.edges).allSatisfy(same) else {
            throw GraphIssue.provider(provider.identity.name, message: "the scene has other nodes, groups, links or labels than the graph")
        }
        return scene
    }

    /// Every node behind all those that lead to it. A link that closes a circle
    /// doesn't count: it is found in the order of the rows and runs back.
    private static func ranks(_ nodes: [String], _ links: [GraphGraphicsSource.Link]) -> [[NodeID]] {
        let index = Dictionary(uniqueKeysWithValues: nodes.enumerated().map { ($1, $0) })
        var next = [[Int]](repeating: [], count: nodes.count)
        for link in links { if let from = index[link.source], let to = index[link.target] { next[from].append(to) } }
        enum Visit { case new, open, done }
        var visit = nodes.map { _ in Visit.new }, forward = next.map { _ in [Int]() }, finished: [Int] = []
        for start in nodes.indices where visit[start] == .new {
            visit[start] = .open
            var path = [(node: start, step: 0)]
            while let top = path.last {
                guard top.step < next[top.node].count else {
                    visit[top.node] = .done
                    finished.append(top.node)
                    path.removeLast()
                    continue
                }
                path[path.count - 1].step += 1
                let to = next[top.node][top.step]
                if visit[to] == .open { continue }
                forward[top.node].append(to)
                if visit[to] == .new { visit[to] = .open; path.append((to, 0)) }
            }
        }
        var rank = nodes.map { _ in 0 }
        for node in finished.reversed() { for to in forward[node] { rank[to] = max(rank[to], rank[node] + 1) } }
        return (0...(rank.max() ?? 0)).map { level in nodes.indices.filter { rank[$0] == level }.map { NodeID(nodes[$0]) } }
    }

    /// A band behind the nodes of each level, with its name before them.
    private func withLevels(_ scene: GraphScene, text: (String) throws -> MeasuredLabel) throws -> GraphScene {
        let names = try levels.map(text)
        let down = direction == .down || direction == .up
        let padding = 10.0
        let nameWidth = names.map(\.width).max() ?? 0, nameHeight = names.map(\.height).max() ?? 0
        let all = scene.bounds
        let bands = levels.indices.map { index -> GraphScene.Group in
            let boxes = scene.nodes.filter { group[$0.id.rawValue] == levels[index] }.map(\.frame)
            let name = names[index]
            let frame: GraphRect, center: GraphPoint
            if down {
                let top = (boxes.map(\.y).min() ?? 0) - padding, bottom = (boxes.map(\.maxY).max() ?? 0) + padding
                let left = all.x - 3 * padding - nameWidth
                frame = .init(x: left, y: top, width: all.maxX + padding - left, height: bottom - top)
                center = .init(x: left + padding + name.width / 2, y: (top + bottom) / 2)
            } else {
                let left = (boxes.map(\.x).min() ?? 0) - padding, right = (boxes.map(\.maxX).max() ?? 0) + padding
                let top = all.y - 3 * padding - nameHeight
                frame = .init(x: left, y: top, width: right - left, height: all.maxY + padding - top)
                center = .init(x: (left + right) / 2, y: top + padding + nameHeight / 2)
            }
            return .init(id: .init(levels[index]), frame: frame, label: .init(name, center: center))
        }
        let nodes = try scene.nodes.map { node in
            GraphScene.Node(try MeasuredNode(id: node.id, label: node.value.label, width: node.value.width, height: node.value.height,
                                             group: group[node.id.rawValue].map { .init($0) }), origin: node.origin)
        }
        return try GraphScene(nodes: nodes, groups: bands, edges: scene.edges, diagnostics: scene.diagnostics)
    }

    /// The boxes at the given positions, scaled to the size of the drawing, with straight links. No layout runs.
    private func prepared(_ graph: MeasuredGraph) throws -> GraphScene {
        let xs = places.values.map(\.x), ys = places.values.map(\.y)
        let margin = GraphStyle.light.margin
        let across = max(0, size.width - 2 * margin - (graph.nodes.map(\.width).max() ?? 0))
        let along = max(0, size.height - 2 * margin - (graph.nodes.map(\.height).max() ?? 0))
        func scaled(_ value: Double, _ values: [Double], _ length: Double) -> Double {
            guard let low = values.min(), let high = values.max(), high > low else { return length / 2 }
            return (value / 2 - low / 2) / (high / 2 - low / 2) * length
        }
        let nodes = graph.nodes.map { node -> GraphScene.Node in
            let place = places[node.id.rawValue] ?? .init(x: 0, y: 0)
            let center = GraphPoint(x: scaled(place.x, xs, across), y: along - scaled(place.y, ys, along))
            return .init(node, origin: .init(x: center.x - node.width / 2, y: center.y - node.height / 2))
        }
        for (index, node) in nodes.enumerated() {
            if let other = nodes[..<index].first(where: { $0.frame.intersects(node.frame) }) {
                throw Problem("'\(other.id.rawValue)' and '\(node.id.rawValue)' overlap at their positions; make the drawing larger", at: "/parameters")
            }
        }
        let frames = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0.frame) })
        // Links between the same two nodes run side by side.
        var lanes: [Set<NodeID>: [Int]] = [:]
        for (index, edge) in graph.edges.enumerated() { lanes[ends(edge), default: []].append(index) }
        let lines = graph.edges.enumerated().map { index, edge -> (start: GraphPoint, end: GraphPoint)? in
            guard let a = edge.source.nodeID, let b = edge.target.nodeID, let from = frames[a], let to = frames[b] else { return nil }
            let lane = lanes[ends(edge)] ?? [index], position = Double(lane.firstIndex(of: index) ?? 0) - Double(lane.count - 1) / 2
            let step = min(10, min(from.width, from.height, to.width, to.height) * 0.7 / Double(max(lane.count - 1, 1)))
            let dx = to.center.x - from.center.x, dy = to.center.y - from.center.y, length = (dx * dx + dy * dy).squareRoot()
            // The same side for both directions, whichever end a link starts at.
            let side = (a < b ? 1 : -1) * position * step / length
            let start = GraphPoint(x: from.center.x - dy * side, y: from.center.y + dx * side)
            let end = GraphPoint(x: to.center.x - dy * side, y: to.center.y + dx * side)
            return (border(of: from, from: start, toward: end), border(of: to, from: end, toward: start))
        }
        let labels = try labels(of: graph.edges, beside: lines, lanes: lanes, nodes: nodes)
        let edges = graph.edges.enumerated().compactMap { index, edge -> GraphScene.Edge? in
            guard let line = lines[index] else { return nil }
            // A line leaves room for the labels that lie between it and the lines beside it.
            let gaps = (lanes[ends(edge)] ?? []).compactMap { labels[$0] }.filter(\.isOnLine).compactMap {
                $0.label.frame.insetBy(-2).share(ofLineFrom: line.start, to: line.end)
            }.sorted { $0.lowerBound < $1.lowerBound }
            var pieces: [GraphSection] = [], from = 0.0
            func point(_ share: Double) -> GraphPoint {
                .init(x: line.start.x + (line.end.x - line.start.x) * share, y: line.start.y + (line.end.y - line.start.y) * share)
            }
            for gap in gaps + [1...1] {
                if gap.lowerBound > from, let piece = GraphSection(polyline: [point(from), point(gap.lowerBound)]) { pieces.append(piece) }
                from = max(from, gap.upperBound)
            }
            return .init(id: edge.id, source: edge.source, target: edge.target, arrows: edge.arrows, sections: pieces, label: labels[index]?.label)
        }
        return try GraphScene(nodes: nodes, edges: edges)
    }

    /// Puts each label beside its line, 4 points away, where it covers no node, no other label and as few lines as possible.
    /// The label of a line between two others has no such place. It lies on its line, which is interrupted there.
    private func labels(of edges: [MeasuredEdge], beside lines: [(start: GraphPoint, end: GraphPoint)?], lanes: [Set<NodeID>: [Int]],
                        nodes: [GraphScene.Node]) throws -> [Int: (label: GraphScene.Label, isOnLine: Bool)] {
        var found: [Int: (label: GraphScene.Label, isOnLine: Bool)] = [:], taken: [GraphScene.Label] = []
        for (index, edge) in edges.enumerated() {
            guard let text = edge.label, let line = lines[index], let a = edge.source.nodeID, let b = edge.target.nodeID else { continue }
            let lane = lanes[ends(edge)] ?? [index], place = lane.firstIndex(of: index) ?? 0
            let dx = line.end.x - line.start.x, dy = line.end.y - line.start.y, length = (dx * dx + dy * dy).squareRoot()
            // Labels of links side by side follow each other along the way, from the same end for both directions.
            let share = Double(place + 1) / Double(lane.count + 1), way = a < b ? share : 1 - share
            let isInner = place > 0 && place < lane.count - 1
            var best: (label: GraphScene.Label, isOnLine: Bool, cost: Double)?
            for (order, shift) in [0, -0.08, 0.08, -0.16, 0.16, -0.24, 0.24].enumerated() where 0.1...0.9 ~= way + shift {
                for side in isInner ? [-1.0, 1, 0] : [-1, 1] {
                    // Upwards or to the left first.
                    let turn = dx > 0 || (dx == 0 && dy < 0) ? side : -side
                    let nx = length > 0 ? -dy / length * turn : 0, ny = length > 0 ? dx / length * turn : 0
                    let distance = abs(nx) * text.width / 2 + abs(ny) * text.height / 2 + 4
                    let label = GraphScene.Label(text, center: .init(x: line.start.x + dx * (way + shift) + nx * distance,
                                                                     y: line.start.y + dy * (way + shift) + ny * distance))
                    let crossed = lines.indices.count { other in
                        guard let line = lines[other], side != 0 || !lane.contains(other) else { return false }
                        return label.frame.share(ofLineFrom: line.start, to: line.end) != nil
                    }
                    let covered = nodes.count { $0.frame.intersects(label.frame) } + taken.count { $0.frame.intersects(label.frame) }
                    let cost = Double(order) * 0.4 + (side > 0 ? 0.1 : side == 0 ? 3 : 0) + 5 * Double(crossed) + 1000 * Double(covered)
                    if cost < best?.cost ?? .infinity { best = (label, side == 0, cost) }
                }
            }
            guard let best else { continue }
            if nodes.contains(where: { $0.frame.intersects(best.label.frame) }) {
                throw Problem("the label '\(text.text)' has no room between '\(a.rawValue)' and '\(b.rawValue)'; make the drawing larger", at: "/parameters")
            }
            if let other = taken.first(where: { $0.frame.intersects(best.label.frame) }) {
                throw Problem("the labels '\(other.text)' and '\(text.text)' overlap; make the drawing larger", at: "/parameters")
            }
            taken.append(best.label)
            found[index] = (best.label, best.isOnLine)
        }
        return found
    }

    private func ends(_ edge: MeasuredEdge) -> Set<NodeID> { Set([edge.source.nodeID, edge.target.nodeID].compactMap { $0 }) }

    /// Where the way from `inside` to `outside` leaves `box`.
    private func border(of box: GraphRect, from inside: GraphPoint, toward outside: GraphPoint) -> GraphPoint {
        let dx = outside.x - inside.x, dy = outside.y - inside.y
        let x = dx == 0 ? .infinity : ((dx > 0 ? box.maxX : box.x) - inside.x) / dx
        let y = dy == 0 ? .infinity : ((dy > 0 ? box.maxY : box.y) - inside.y) / dy
        let share = min(x, y, 1)
        return .init(x: inside.x + dx * share, y: inside.y + dy * share)
    }
}

private extension GraphRect {
    /// The part of a straight line inside the box, as shares of its length, or `nil` where the line only touches the box or misses it.
    func share(ofLineFrom a: GraphPoint, to b: GraphPoint) -> ClosedRange<Double>? {
        var low = 0.0, high = 1.0
        for (start, delta, minimum, maximum) in [(a.x, b.x - a.x, x, maxX), (a.y, b.y - a.y, y, maxY)] {
            if abs(delta) < 1e-12 {
                if start <= minimum || start >= maximum { return nil }
                continue
            }
            let first = (minimum - start) / delta, second = (maximum - start) / delta
            low = max(low, min(first, second))
            high = min(high, max(first, second))
        }
        return high - low > 1e-9 ? low...high : nil
    }
}

extension DiagramError {
    /// An error of Swift-Graph-Graphics. What the rows cause is a parse error.
    init(graph error: any Error) {
        func parse(_ message: String) -> Self { .parse(DiagramDiagnostic(message: message)) }
        switch error {
        case let error as DiagramError: self = error
        case let error as Problem: self = parse(error.description)
        case GraphIssue.emptyTree: self = parse("a tree has at least one node")
        case GraphIssue.invalidID(let id): self = parse("the node '\(id)' is there twice")
        case GraphIssue.missingNode(let id): self = parse("'\(id.rawValue)' is not a node")
        case GraphIssue.multipleRoots(let first, let second): self = parse("a tree has one root, not '\(first.rawValue)' and '\(second.rawValue)'")
        case GraphIssue.multipleParents(let id): self = parse("the node '\(id.rawValue)' has two parents")
        case GraphIssue.cycle(let id): self = parse("the node '\(id.rawValue)' is below itself or has no way to a root")
        case GraphIssue.unreachable(let id): self = parse("the node '\(id.rawValue)' has no way to the center")
        case GraphIssue.invalidRank(let id): self = parse("the node '\(id.rawValue)' needs exactly one level")
        // The same request can't succeed later with the same provider.
        case GraphIssue.unsupported(let feature, let provider, let element):
            self = .invalidOptions("\(provider) does not support \(feature.rawValue)" + (element.map { ", which \($0) needs" } ?? ""))
        case GraphIssue.provider(let provider, let message): self = .engine("\(provider): \(message)")
        case GraphIssue.misplaced(let id), GraphIssue.notACycle(let id), GraphIssue.invalidFamily(let id), GraphIssue.invalidProbability(let id):
            self = parse("the node '\(id.rawValue)' doesn't fit its place")
        case GraphIssue.tooLarge: self = parse("the tree or network is too large; it has at most \(GraphLimits.nodes) nodes")
        default: self = .engine(String(describing: error))
        }
    }
}

#if canImport(CoreText) && canImport(GraphGraphicsPDF)
/// Trees, mind maps and networks through Swift-Graph-Graphics, as SVG and as a PDF page
/// with real text.
///
/// The document style sets font, ink, lines, accent and background. The
/// drawing is as large as its content; `DiagramRequest.chartSize` is not used.
@MainActor
public final class GraphGraphicsDiagramEngine: DiagramEngine {
    public nonisolated static let descriptor = DiagramEngineDescriptor(
        language: .graph, displayName: "Graph Graphics", engineVersion: "graph-graphics-1+swift-diagram-engine.8",
        upstreamVersion: "1", package: "Swift-Graph-Graphics", fenceNames: ["graph"], fileExtensions: ["graph.json"],
        sourceFormat: .json, maximumSourceLength: GraphGraphicsSource.maximumSourceLength, supportsDarkAppearance: true)

    /// A registration that creates an engine.
    public nonisolated static var registration: DiagramRegistry.Registration {
        DiagramRegistry.Registration(descriptor: descriptor) { GraphGraphicsDiagramEngine() }
    }

    /// A registration whose control flows are placed by `flowLayout`, for hosts that link a provider themselves.
    ///
    /// `DiagramRegistry.standard()` has none and links none. The other types never use it, and nothing stands in for
    /// it: what it can't place is an error. Its name, version, options and seed are part of the engine version, so
    /// cached drawings of another layout don't match.
    ///
    /// ```swift
    /// let own = GraphGraphicsDiagramEngine.registration(flowLayout: GraphvizGraphLayout())
    /// let registry = try DiagramRegistry(DiagramRegistry.standardRegistrations.filter { $0.descriptor.language != .graph } + [own])
    /// ```
    public nonisolated static func registration(flowLayout: any GraphLayoutProvider<MeasuredGraph>) -> DiagramRegistry.Registration {
        let descriptor = descriptor(flowLayout: flowLayout)
        return DiagramRegistry.Registration(descriptor: descriptor) { GraphGraphicsDiagramEngine(flowLayout: flowLayout) }
    }

    private nonisolated static func descriptor(flowLayout: (any GraphLayoutProvider<MeasuredGraph>)?) -> DiagramEngineDescriptor {
        guard let identity = flowLayout?.identity else { return descriptor }
        let seed = identity.seed.map { ";seed=\($0)" } ?? ""
        return DiagramEngineDescriptor(
            language: descriptor.language, displayName: descriptor.displayName,
            engineVersion: descriptor.engineVersion + "+\(identity.name)-\(identity.version)(\(identity.options)\(seed))",
            upstreamVersion: descriptor.upstreamVersion, package: descriptor.package, fenceNames: descriptor.fenceNames,
            fileExtensions: descriptor.fileExtensions, sourceFormat: descriptor.sourceFormat,
            maximumSourceLength: descriptor.maximumSourceLength, supportsDarkAppearance: descriptor.supportsDarkAppearance)
    }

    private let flowLayout: (any GraphLayoutProvider<MeasuredGraph>)?
    private let engineVersion: String

    public convenience init() { self.init(flowLayout: nil) }

    /// An engine whose control flows are placed by `flowLayout`. See ``registration(flowLayout:)``.
    public init(flowLayout: (any GraphLayoutProvider<MeasuredGraph>)?) {
        self.flowLayout = flowLayout
        engineVersion = Self.descriptor(flowLayout: flowLayout).engineVersion
    }

    public func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        try request.style?.validate()
        let (flowLayout, version) = (flowLayout, engineVersion)
        let work = Task.detached(priority: Task.currentPriority) {
            let source = try GraphGraphicsSource(request)
            var style = source.style(for: request)
            // Core Text would draw another font without a word. The system font is the declared one instead.
            if !GraphText(font: style.font).isAvailable { style.font.name = nil }
            let text = GraphText(font: style.font)
            let scene = try source.scene(measure: { try text.node(id: $0, label: $1) }, measureText: text.measure(_:), flowLayout: flowLayout)
            // A provider may take long, and it runs to its end.
            try Task.checkCancellation()
            return try Self.artwork(of: scene, style: style, engineVersion: version)
        }
        return try await withTaskCancellationHandler { try await work.value } onCancel: { work.cancel() }
    }

    /// Draws a scene that the host has placed, with its own groups, ports and routes. No layout runs.
    ///
    /// A link that has no route is an error, because the drawing would miss it. A constraint isn't drawn.
    /// Other findings stay in `GraphScene.diagnostics`: an artwork has no place for them.
    public nonisolated static func artwork(of scene: GraphScene, style: GraphStyle = .light) throws(DiagramError) -> DiagramArtwork {
        try artwork(of: scene, style: style, engineVersion: descriptor.engineVersion)
    }

    private nonisolated static func artwork(of scene: GraphScene, style: GraphStyle, engineVersion: String) throws(DiagramError) -> DiagramArtwork {
        if let lost = scene.diagnostics.first(where: { $0.code == .missingRoute }) {
            throw .engine("\(lost.element ?? "a link"): \(lost.message)")
        }
        let renderer = GraphRenderer(scene, style: style)
        do {
            let canvas = renderer.drawing.canvas
            var artwork = DiagramArtwork(language: .graph, pdf: try renderer.pdf(), svg: SVGExporter(style: style).svg(scene),
                                         width: canvas.width, height: canvas.height, engineVersion: engineVersion)
            let text = GraphText(font: style.font)
            artwork.scene = DiagramScene(scene, style: style, measure: { text.measure($0).width })
            return artwork
        } catch {
            throw DiagramError(graph: error)
        }
    }
}
#endif
#endif
