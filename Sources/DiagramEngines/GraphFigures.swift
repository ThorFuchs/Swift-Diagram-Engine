// SPDX-License-Identifier: Apache-2.0
#if canImport(GraphGraphicsCore)
import Foundation
import GraphGraphicsCore

/// A type with rows and a layout of its own. It checks its rows when it is read and is measured when it is drawn.
///
/// Every condition of the catalogue's contract that the layout depends on is checked here too, because a `graph` source can
/// be written by hand. An error names the place in the source.
protocol GraphFigure: Sendable {
    /// `palette` has the colors of groups in their order.
    init(_ source: Data, palette: [GraphColor]) throws
    /// What the rows name, and how it is linked.
    var nodes: [GraphGraphicsSource.Node] { get }
    var links: [GraphGraphicsSource.Link] { get }
    func scene(_ text: GraphFigureText) throws -> GraphScene
}

extension GraphGraphicsSource.Layout {
    /// The figure of a type that has one.
    var figure: (any GraphFigure.Type)? {
        switch self {
        case .bipartiteNetwork: BipartiteFigure.self
        case .bundledNetwork: BundledFigure.self
        case .causalLoop: CausalFigure.self
        case .conceptMap: ConceptFigure.self
        case .neuralNetwork: NeuralFigure.self
        case .ringNetwork: RingFigure.self
        case .valuedNetwork: ValuedFigure.self
        case .dataLineage: LineageFigure.self
        case .bowTie: BowTieFigure.self
        case .faultTree: FaultFigure.self
        case .decisionTree: DecisionFigure.self
        case .familyTree: FamilyFigure.self
        default: nil
        }
    }
}

// MARK: - Text

/// Measures the texts of a figure with the font that will draw them.
struct GraphFigureText {
    let line: (String) throws -> MeasuredLabel

    /// A label broken into lines of at most `limit` points at a font of 12 points. `below` starts a line of its own.
    func lines(_ label: String, below: String? = nil, limit: Double = 110) throws -> MeasuredLabel {
        let boxes = try [label, below].compactMap(\.self).map { try LabelBox(.init(id: "", label: $0, parent: nil), limit: limit, text: line) }
        return MeasuredLabel(boxes.map(\.label).joined(separator: "\n"), width: boxes.map(\.width).max() ?? 0, height: boxes.reduce(0) { $0 + $1.height })
    }

    func box(_ id: String, _ label: String, detail: String? = nil, limit: Double = 150, group: String? = nil, shape: GraphNodeShape = .box) throws -> MeasuredNode {
        try LabelBox(.init(id: id, label: label, parent: nil, detail: detail), limit: limit, text: line).node(id, group: group, shape: shape)
    }

    /// A mark without a text inside, such as the circle of a person. Its name stands beside or below it.
    func mark(_ id: String, side: Double, caption: String?, below: String? = nil, group: String? = nil, shape: GraphNodeShape = .circle, color: GraphColor? = nil, spoken: String? = nil) throws -> MeasuredNode {
        try MeasuredNode(id: .init(id), label: "", width: side, height: side, group: group.map { .init($0) }, shape: shape, color: color,
                         caption: caption.map { try lines($0, below: below) }, spokenName: spoken)
    }
}

/// Numbers in a drawing, the same in every language: a point before the decimals and no other separators.
enum GraphNumber {
    /// As given, or rounded to four digits if it was computed. Whole numbers keep all their digits.
    static func text(_ value: Double, isComputed: Bool = false) -> String {
        guard value != 0 else { return "0" }
        let size = Int(log10(abs(value)).rounded(.down)) + 1
        return minus(decimals(value, isComputed ? max(0, 4 - size) : max(0, 12 - size)))
    }

    /// With its sign, for an amount that is added on the way.
    static func signed(_ value: Double) -> String { (value > 0 ? "+" : "") + text(value) }

    /// A probability in percent. A computed one has three digits and never looks certain or impossible when it isn't.
    static func percent(_ probability: Double, isComputed: Bool = false) -> String {
        let value = probability * 100
        guard value > 0 else { return "0 %" }
        if value < 0.001 {
            let power = Int(log10(probability).rounded(.down))
            return text(probability / pow(10, Double(power)), isComputed: true) + " × 10⁻" + superscript(-power)
        }
        let digits = max(0, (isComputed ? 2 : 6) - Int(log10(value).rounded(.down)))
        let number = decimals(value, digits)
        return (number == "100" && probability < 1 ? "> 99.9" : number) + " %"
    }

    private static func decimals(_ value: Double, _ digits: Int) -> String {
        var number = String(format: "%.*f", min(digits, 15), value)
        if number.contains(".") {
            while number.last == "0" { number.removeLast() }
            if number.last == "." { number.removeLast() }
        }
        return number == "-0" ? "0" : number
    }

    private static func minus(_ number: String) -> String { number.replacing("-", with: "−") }

    private static func superscript(_ value: Int) -> String {
        String(String(value).compactMap { $0.wholeNumberValue.map { Array("⁰¹²³⁴⁵⁶⁷⁸⁹")[$0] } })
    }
}

// MARK: - Reading

/// An object whose fields are all known. A misspelled field is an error.
private protocol Fields: Decodable {
    associatedtype CodingKeys: CodingKey & CaseIterable
}

@dynamicMemberLookup
private struct Checked<Value: Fields>: Decodable {
    let fields: Value

    init(from decoder: any Decoder) throws {
        _ = try decoder.allow(only: Value.CodingKeys.self)
        fields = try Value(from: decoder)
    }

    subscript<Member>(dynamicMember path: KeyPath<Value, Member>) -> Member { fields[keyPath: path] }
}

/// A context or parameters without any field.
private struct Nothing: Fields {
    enum CodingKeys: CodingKey, CaseIterable {}
    init(from decoder: any Decoder) {}
}

private struct FigurePayload<Row: Fields, Context: Fields, Parameters: Fields>: Decodable {
    enum Key: String, CodingKey, CaseIterable { case selector, data, context, parameters }
    let data: [Checked<Row>]
    let context: Checked<Context>?
    let parameters: Checked<Parameters>?

    init(_ source: Data) throws { self = try JSONDecoder().decode(Self.self, from: source) }

    init(from decoder: any Decoder) throws {
        let values = try decoder.allow(only: Key.self)
        data = try values.decode([Checked<Row>].self, forKey: .data)
        context = try values.decodeIfPresent(Checked<Context>.self, forKey: .context)
        parameters = try values.decodeIfPresent(Checked<Parameters>.self, forKey: .parameters)
        guard !data.isEmpty else { throw Problem("there is at least one row", at: "/data") }
    }

    func needed() throws -> Checked<Context> {
        guard let context else { throw Problem("'context' is missing", at: "") }
        return context
    }
}

/// The names of a list, each once and none empty.
private struct Names {
    let what: String
    private(set) var place: [String: Int] = [:]
    private(set) var all: [String] = []

    init(_ what: String) { self.what = what }

    init(_ what: String, _ names: [String], at path: (Int) -> String) throws {
        self.what = what
        for (index, name) in names.enumerated() { try add(name, at: path(index)) }
    }

    mutating func add(_ name: String, at path: String) throws {
        guard !name.isEmpty else { throw Problem("the name is empty", at: path) }
        guard insert(name) else { throw Problem("'\(name)' is there twice", at: path) }
    }

    /// Adds a name that may be there already.
    @discardableResult
    mutating func insert(_ name: String) -> Bool {
        guard place[name] == nil else { return false }
        place[name] = all.count
        all.append(name)
        return true
    }

    func require(_ name: String, at path: String) throws {
        guard place[name] != nil else { throw Problem("'\(name)' is not \(what)", at: path) }
    }
}

/// The ends of links, each pair once. Without a direction, the other way round is the same link.
private struct Pairs {
    private var seen: Set<[String]> = []

    mutating func add(_ parts: [String], isDirected: Bool = true, at path: String) throws {
        guard seen.insert(isDirected ? parts : parts.sorted()).inserted else {
            throw Problem("the link between '\(parts[0])' and '\(parts[1])' is there twice", at: path)
        }
    }
}

private func positive(_ value: Double?, _ name: String, at path: String) throws {
    if let value, value <= 0 { throw Problem("'\(name)' is above 0", at: "\(path)/\(name)") }
}

/// One color for each name, or none at all if there aren't enough: two groups never share one.
private func colors(_ names: [String], _ palette: [GraphColor]) -> [String: GraphColor] {
    names.count <= palette.count ? Dictionary(uniqueKeysWithValues: zip(names, palette)) : [:]
}

private func edge(_ index: Int, _ source: String, _ target: String, arrows: GraphArrows = .none, label: MeasuredLabel? = nil, line: GraphLine? = nil) -> MeasuredEdge {
    .init(id: .init("link \(index)"), source: .node(.init(source)), target: .node(.init(target)), arrows: arrows, label: label, line: line)
}

/// Line widths for weights. Where only some links have one, the others are dashed, because a thin line would be a small weight.
private func weighted(_ weights: [Double?]) -> [GraphLine?] {
    let largest = weights.compactMap(\.self).max()
    return weights.map { weight in
        guard let largest else { return nil }
        return weight.map { GraphLine(width: GraphValueScale.width($0, maximum: largest, largest: 7)) } ?? .dashed
    }
}

extension GraphScene {
    /// The scene with a band behind some of its nodes and the name of the band above or below them.
    fileprivate func banded(_ bands: [(id: String, name: MeasuredLabel, nodes: Set<NodeID>)], below: Bool = false, padding: Double = 10) throws -> GraphScene {
        let boxes = nodes.map(\.frame), top = (boxes.map(\.y).min() ?? 0) - padding, bottom = (boxes.map(\.maxY).max() ?? 0) + padding
        let line = (bands.map(\.name.height).max() ?? 0) + padding
        let groups = bands.map { band -> Group in
            let own = nodes.filter { band.nodes.contains($0.id) }.map(\.frame)
            let left = own.map(\.x).min() ?? 0, right = own.map(\.maxX).max() ?? 0, middle = (left + right) / 2
            let width = max(right - left, band.name.width) + 2 * padding
            return Group(id: .init(band.id), frame: .init(x: middle - width / 2, y: below ? top : top - line, width: width, height: bottom - top + line),
                         label: .init(band.name, center: .init(x: middle, y: below ? bottom + line / 2 - padding / 2 : top - line / 2 + padding / 2)))
        }
        let members = try nodes.map { node in
            let value = node.value
            return Node(try MeasuredNode(id: value.id, label: value.label, width: value.width, height: value.height, ports: value.ports,
                                         group: bands.first { $0.nodes.contains(value.id) }.map { .init($0.id) }, symbol: value.symbol, shape: value.shape,
                                         detailLines: value.detailLines, color: value.color, caption: value.caption, spokenName: value.spokenName),
                        origin: node.origin, captionCenter: node.caption?.frame.center)
        }
        return try GraphScene(nodes: members, groups: groups, edges: edges, legend: legend, diagnostics: diagnostics)
    }
}

// MARK: - Networks

/// Things of two kinds with links between the kinds.
private struct BipartiteFigure: GraphFigure {
    struct Row: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case left, right, weight }
        let left, right: String
        let weight: Double?
    }

    struct Context: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case titles }
        let titles: Checked<Titles>?
    }

    struct Titles: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case left, right }
        let left, right: String
    }

    let nodes: [GraphGraphicsSource.Node]
    let links: [GraphGraphicsSource.Link]
    private let weights: [Double?]
    private let left, right: [String]
    private let titles: Titles?

    init(_ source: Data, palette: [GraphColor]) throws {
        let payload = try FigurePayload<Row, Context, Nothing>(source)
        var pairs = Pairs(), names = (left: Names("on the left"), right: Names("on the right"))
        for (index, row) in payload.data.enumerated() {
            let path = "/data/\(index)"
            for (side, name) in [("left", row.left), ("right", row.right)] where name.isEmpty { throw Problem("the name is empty", at: "\(path)/\(side)") }
            try pairs.add([row.left, row.right], at: path)
            try positive(row.weight, "weight", at: path)
            names.left.insert(row.left)
            names.right.insert(row.right)
        }
        // The same name on both sides is two things.
        (left, right) = (names.left.all.map { "left " + $0 }, names.right.all.map { "right " + $0 })
        nodes = zip(left + right, names.left.all + names.right.all).map { .init(id: $0, label: $1, parent: nil) }
        links = payload.data.map { .init(source: "left " + $0.left, target: "right " + $0.right, label: "") }
        weights = payload.data.map(\.weight)
        titles = payload.context?.titles?.fields
    }

    func scene(_ text: GraphFigureText) throws -> GraphScene {
        let lines = weighted(weights)
        let graph = try MeasuredGraph(nodes: nodes.map { try text.box($0.id, $0.label) }, edges: links.enumerated().map { edge($0, $1.source, $1.target, line: lines[$0]) })
        let sides = (left: left.map { NodeID($0) }, right: right.map { NodeID($0) })
        let scene = try BipartiteNetworkLayout().layout(BipartiteGraph(graph, left: sides.left, right: sides.right))
        guard let titles else { return scene }
        return try scene.banded([("left", text.line(titles.left), Set(sides.left)), ("right", text.line(titles.right), Set(sides.right))])
    }
}

/// Many links between the members of groups.
private struct BundledFigure: GraphFigure {
    struct Row: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case source, target }
        let source, target: String
    }

    struct Context: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case nodes, groups }
        let nodes: [Checked<Node>]
        let groups: [Checked<Group>]?
    }

    struct Node: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case node, group, label }
        let node, group: String
        let label: String?
    }

    struct Group: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case group, parent }
        let group, parent: String
    }

    let nodes: [GraphGraphicsSource.Node]
    let links: [GraphGraphicsSource.Link]
    private let member: [String: String]
    private let groups: [String]
    private let parent: [String: String]
    private let color: [String: GraphColor]

    init(_ source: Data, palette: [GraphColor]) throws {
        let payload = try FigurePayload<Row, Context, Nothing>(source), context = try payload.needed()
        let names = try Names("one of nodes", context.nodes.map(\.node)) { "/context/nodes/\($0)/node" }
        var groups = Names("a group"), parent: [String: String] = [:], pairs = Pairs()
        for (index, node) in context.nodes.enumerated() {
            guard !node.group.isEmpty else { throw Problem("the name is empty", at: "/context/nodes/\(index)/group") }
            groups.insert(node.group)
        }
        var used = Set(groups.all)
        for (index, group) in (context.groups ?? []).enumerated() {
            let path = "/context/groups/\(index)"
            guard !group.group.isEmpty, !group.parent.isEmpty else { throw Problem("the name is empty", at: path) }
            guard parent.updateValue(group.parent, forKey: group.group) == nil else { throw Problem("'\(group.group)' is there twice", at: path) }
            groups.insert(group.group)
            groups.insert(group.parent)
        }
        for group in groups.all {
            var path = [group]
            while let next = parent[path[path.count - 1]] {
                guard !path.contains(next) else { throw Problem("the group '\(next)' is inside itself", at: "/context/groups") }
                path.append(next)
            }
            if used.contains(group) { used.formUnion(path) }
        }
        if let empty = groups.all.first(where: { !used.contains($0) }) { throw Problem("the group '\(empty)' has no node", at: "/context/groups") }
        for (index, row) in payload.data.enumerated() {
            try names.require(row.source, at: "/data/\(index)/source")
            try names.require(row.target, at: "/data/\(index)/target")
            try pairs.add([row.source, row.target], at: "/data/\(index)")
        }
        nodes = context.nodes.map { .init(id: $0.node, label: $0.label ?? $0.node, parent: nil) }
        links = payload.data.map { .init(source: $0.source, target: $0.target, label: "") }
        member = Dictionary(uniqueKeysWithValues: context.nodes.map { ($0.node, $0.group) })
        // Groups inside a group have its color.
        func outermost(_ group: String) -> String { parent[group].map(outermost) ?? group }
        var outer = Names("")
        for group in groups.all { outer.insert(outermost(group)) }
        let shades = colors(outer.all, palette)
        color = Dictionary(uniqueKeysWithValues: groups.all.compactMap { group in shades[outermost(group)].map { (group, $0) } })
        (self.groups, self.parent) = (groups.all, parent)
    }

    func scene(_ text: GraphFigureText) throws -> GraphScene {
        let graph = try MeasuredGraph(
            nodes: nodes.map { try text.mark($0.id, side: 10, caption: $0.label, group: member[$0.id], color: member[$0.id].flatMap { color[$0] }) },
            groups: groups.map { .init(id: .init($0), parent: parent[$0].map { .init($0) }, label: try text.line($0), color: color[$0]) },
            edges: links.enumerated().map { edge($0, $1.source, $1.target, arrows: .forward, line: GraphLine(width: 0.7)) })
        return try BundledNetworkLayout().layout(graph)
    }
}

/// Causes that act on each other, and the loops they form.
private struct CausalFigure: GraphFigure {
    struct Row: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case source, target, effect }
        enum Effect: String, Decodable { case same, opposite }
        let source, target: String
        let effect: Effect
    }

    struct Context: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case loops }
        let loops: [Checked<Loop>]?
    }

    struct Loop: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case nodes, label }
        let nodes: [String]
        let label: String?
    }

    let nodes: [GraphGraphicsSource.Node]
    let links: [GraphGraphicsSource.Link]
    private let effects: [CausalGraph.Polarity]
    private let loops: [(nodes: [String], label: String?)]

    init(_ source: Data, palette: [GraphColor]) throws {
        let payload = try FigurePayload<Row, Context, Nothing>(source)
        var names = Names("a cause or an effect of the rows"), pairs = Pairs(), next: Set<[String]> = []
        for (index, row) in payload.data.enumerated() {
            let path = "/data/\(index)"
            guard !row.source.isEmpty, !row.target.isEmpty else { throw Problem("the name is empty", at: path) }
            guard row.source != row.target else { throw Problem("'\(row.source)' acts on itself; name what lies in between", at: path) }
            try pairs.add([row.source, row.target], at: path)
            next.insert([row.source, row.target])
            names.insert(row.source)
            names.insert(row.target)
        }
        loops = try (payload.context?.loops ?? []).enumerated().map { index, loop in
            let path = "/context/loops/\(index)/nodes"
            guard loop.nodes.count > 1 else { throw Problem("a loop has at least two nodes", at: path) }
            var own = Names("")
            for (position, node) in loop.nodes.enumerated() {
                try names.require(node, at: "\(path)/\(position)")
                try own.add(node, at: "\(path)/\(position)")
                let following = loop.nodes[(position + 1) % loop.nodes.count]
                guard next.contains([node, following]) else { throw Problem("no row leads from '\(node)' to '\(following)'", at: "\(path)/\(position)") }
            }
            return (loop.nodes, loop.label)
        }
        nodes = names.all.map { .init(id: $0, label: $0, parent: nil) }
        links = payload.data.map { .init(source: $0.source, target: $0.target, label: $0.effect == .same ? "+" : "−") }
        effects = payload.data.map { $0.effect == .same ? .same : .opposite }
    }

    func scene(_ text: GraphFigureText) throws -> GraphScene {
        // Only words, as these diagrams are usually drawn. The arrows leave them some room.
        let clear = GraphColor(red: 1, green: 1, blue: 1, alpha: 0)
        let words = try nodes.map { node in
            let label = try text.lines(node.label)
            return try MeasuredNode(id: .init(node.id), label: label.text, width: label.width + 8, height: label.height + 6, color: clear)
        }
        let links = try zip(links, effects).enumerated().map { index, link in
            CausalGraph.Link(id: .init("link \(index)"), source: .init(link.0.source), target: .init(link.0.target), polarity: link.1, sign: try text.line(link.0.label))
        }
        let plain = CausalGraph(nodes: words, links: links)
        let marks = try loops.enumerated().map { index, loop in
            let path = loop.nodes.map { NodeID($0) }, letter = try text.line(plain.kind(of: path) == .reinforcing ? "R" : "B")
            let side = max(letter.width, letter.height) + 9
            return CausalGraph.Loop(try MeasuredNode(id: .init("loop \(index)"), label: letter.text, width: side, height: side, shape: .circle,
                                                     caption: loop.label.map { try text.lines($0) }), nodes: path)
        }
        return try CausalLoopLayout().layout(CausalGraph(nodes: words, links: links, loops: marks))
    }
}

/// Terms with words on their links.
private struct ConceptFigure: GraphFigure {
    struct Row: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case source, label, target }
        let source, label, target: String
    }

    let nodes: [GraphGraphicsSource.Node]
    let links: [GraphGraphicsSource.Link]

    init(_ source: Data, palette: [GraphColor]) throws {
        let payload = try FigurePayload<Row, Nothing, Nothing>(source)
        var names = Names("a term"), pairs = Pairs()
        for (index, row) in payload.data.enumerated() {
            guard !row.source.isEmpty, !row.target.isEmpty, !row.label.isEmpty else { throw Problem("a statement has two terms and words between them", at: "/data/\(index)") }
            try pairs.add([row.source, row.target, row.label], at: "/data/\(index)")
            names.insert(row.source)
            names.insert(row.target)
        }
        nodes = names.all.map { .init(id: $0, label: $0, parent: nil) }
        links = payload.data.map { .init(source: $0.source, target: $0.target, label: $0.label) }
    }

    func scene(_ text: GraphFigureText) throws -> GraphScene {
        try ForceNetworkLayout().layout(MeasuredGraph(nodes: nodes.map { try text.box($0.id, $0.label) }, edges: links.enumerated().map {
            edge($0, $1.source, $1.target, arrows: .forward, label: try text.line($1.label))
        }))
    }
}

/// Layers in which every node is linked with every node of the next one.
private struct NeuralFigure: GraphFigure {
    struct Row: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case layer, nodes, label }
        let layer: String
        let nodes: Int
        let label: String?
    }

    /// The layers. A node of a layer has no name.
    let nodes: [GraphGraphicsSource.Node]
    let links: [GraphGraphicsSource.Link]
    private let counts: [Int]

    init(_ source: Data, palette: [GraphColor]) throws {
        let payload = try FigurePayload<Row, Nothing, Nothing>(source)
        _ = try Names("a layer", payload.data.map(\.layer)) { "/data/\($0)/layer" }
        guard payload.data.count > 1 else { throw Problem("a network has at least two layers", at: "/data") }
        for (index, row) in payload.data.enumerated() where !(1...32).contains(row.nodes) { throw Problem("a layer has 1 to 32 nodes", at: "/data/\(index)/nodes") }
        counts = payload.data.map(\.nodes)
        let ways = zip(counts, counts.dropFirst()).reduce(0) { $0 + $1.0 * $1.1 }
        guard ways <= GraphLimits.edges else { throw Problem("the layers have \(ways) links; at most \(GraphLimits.edges) can be drawn", at: "/data") }
        nodes = payload.data.map { .init(id: $0.layer, label: $0.label ?? $0.layer, parent: nil) }
        links = zip(nodes, nodes.dropFirst()).map { .init(source: $0.id, target: $1.id, label: "") }
    }

    func scene(_ text: GraphFigureText) throws -> GraphScene {
        let ranks = counts.enumerated().map { layer, count in (0..<count).map { NodeID("\(layer)/\($0)") } }
        let names = try nodes.map { try text.line($0.label) }
        let circles = try zip(ranks, nodes).flatMap { rank, layer in
            try rank.enumerated().map { try MeasuredNode(id: $1, label: "", width: 20, height: 20, shape: .circle, spokenName: "\(layer.label) \($0 + 1)") }
        }
        let ways = zip(ranks, ranks.dropFirst()).flatMap { from, to in from.flatMap { a in to.map { (a, $0) } } }
        let graph = try MeasuredGraph(direction: .right, nodes: circles, edges: ways.enumerated().map { edge($0, $1.0.rawValue, $1.1.rawValue, line: ways.count > 200 ? GraphLine(width: 0.5) : nil) })
        // Names of layers beside each other must not touch.
        let gap = max(80, (names.map(\.width).max() ?? 0) + 24)
        let scene = try RankedNetworkLayout(rankGap: gap, nodeGap: 10, order: .input, line: .straight).layout(RankedGraph(graph, ranks: ranks))
        return try scene.banded(names.enumerated().map { ("layer \($0)", $1, Set(ranks[$0])) }, below: true)
    }
}

/// Nodes on rings by their importance.
private struct RingFigure: GraphFigure {
    struct Row: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case source, target }
        let source, target: String
    }

    struct Context: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case nodes, rings }
        let nodes: [Checked<Node>]
        let rings: [Checked<Ring>]
    }

    struct Node: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case node, value, label }
        let node: String
        let value: Double
        let label: String?
    }

    struct Ring: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case from, label }
        let from: Double
        let label: String?
    }

    let nodes: [GraphGraphicsSource.Node]
    let links: [GraphGraphicsSource.Link]
    private let rings: [(label: String, nodes: [String])]

    init(_ source: Data, palette: [GraphColor]) throws {
        let payload = try FigurePayload<Row, Context, Nothing>(source), context = try payload.needed()
        let names = try Names("one of nodes", context.nodes.map(\.node)) { "/context/nodes/\($0)/node" }
        var pairs = Pairs()
        for (index, row) in payload.data.enumerated() {
            try names.require(row.source, at: "/data/\(index)/source")
            try names.require(row.target, at: "/data/\(index)/target")
            try pairs.add([row.source, row.target], isDirected: false, at: "/data/\(index)")
        }
        let limits = context.rings.map(\.from)
        guard let last = limits.last else { throw Problem("there is at least one ring", at: "/context/rings") }
        for (index, pair) in zip(limits, limits.dropFirst()).enumerated() where pair.0 <= pair.1 {
            throw Problem("the limits fall from the inside to the outside", at: "/context/rings/\(index + 1)/from")
        }
        if let index = context.nodes.firstIndex(where: { $0.value < last }) {
            throw Problem("'\(context.nodes[index].node)' lies below the last ring", at: "/context/nodes/\(index)/value")
        }
        rings = try context.rings.enumerated().map { index, ring in
            let members = context.nodes.filter { node in limits.firstIndex { node.value >= $0 } == index }.map(\.node)
            guard !members.isEmpty else { throw Problem("the ring from \(GraphNumber.text(ring.from)) has no node", at: "/context/rings/\(index)") }
            return (ring.label ?? "≥ " + GraphNumber.text(ring.from), members)
        }
        nodes = context.nodes.map { .init(id: $0.node, label: $0.label ?? $0.node, parent: nil) }
        links = payload.data.map { .init(source: $0.source, target: $0.target, label: "") }
    }

    func scene(_ text: GraphFigureText) throws -> GraphScene {
        let graph = try MeasuredGraph(nodes: nodes.map { try text.mark($0.id, side: 18, caption: $0.label) }, edges: links.enumerated().map { edge($0, $1.source, $1.target) })
        return try RingNetworkLayout().layout(RingNetwork(graph, rings: rings.enumerated().map { index, ring in
            .init(id: .init("ring \(index)"), label: try text.line(ring.label), nodes: ring.nodes.map { .init($0) })
        }))
    }
}

/// A network with sizes, weights and groups.
private struct ValuedFigure: GraphFigure {
    struct Row: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case source, target, weight }
        let source, target: String
        let weight: Double?
    }

    struct Context: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case nodes, directed }
        let nodes: [Checked<Node>]
        let directed: Bool?
    }

    struct Node: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case node, label, value, group }
        let node: String
        let label: String?
        let value: Double?
        let group: String?
    }

    let nodes: [GraphGraphicsSource.Node]
    let links: [GraphGraphicsSource.Link]
    private let weights: [Double?]
    private let values: [Double?]
    private let member: [String?]
    private let groups: [String]
    private let color: [String: GraphColor]
    private let isDirected: Bool

    init(_ source: Data, palette: [GraphColor]) throws {
        let payload = try FigurePayload<Row, Context, Nothing>(source), context = try payload.needed()
        let names = try Names("one of nodes", context.nodes.map(\.node)) { "/context/nodes/\($0)/node" }
        isDirected = context.directed ?? false
        var pairs = Pairs(), groups = Names("a group")
        for (index, row) in payload.data.enumerated() {
            try names.require(row.source, at: "/data/\(index)/source")
            try names.require(row.target, at: "/data/\(index)/target")
            try pairs.add([row.source, row.target], isDirected: isDirected, at: "/data/\(index)")
            try positive(row.weight, "weight", at: "/data/\(index)")
            guard (row.weight == nil) == (payload.data[0].weight == nil) else { throw Problem("either all links have a weight or none", at: "/data/\(index)") }
        }
        for (index, node) in context.nodes.enumerated() {
            let path = "/context/nodes/\(index)"
            guard (node.value == nil) == (context.nodes[0].value == nil) else { throw Problem("either all nodes have a value or none", at: path) }
            if let value = node.value, value < 0 { throw Problem("'value' is not below 0", at: path + "/value") }
            if let group = node.group {
                guard !group.isEmpty else { throw Problem("the name is empty", at: path + "/group") }
                groups.insert(group)
            }
        }
        nodes = context.nodes.map { .init(id: $0.node, label: $0.label ?? $0.node, parent: nil) }
        links = payload.data.map { .init(source: $0.source, target: $0.target, label: "") }
        (weights, values, member) = (payload.data.map(\.weight), context.nodes.map(\.value), context.nodes.map(\.group))
        self.groups = groups.all
        color = colors(groups.all, palette)
    }

    func scene(_ text: GraphFigureText) throws -> GraphScene {
        let largest = values.compactMap(\.self).max() ?? 0, lines = weighted(weights)
        let circles = try nodes.enumerated().map { index, node in
            let side = values[index].map { largest > 0 ? GraphValueScale.side($0, maximum: largest, largest: 56) : 8 } ?? 22
            return try text.mark(node.id, side: side, caption: node.label, group: member[index], color: member[index].flatMap { color[$0] })
        }
        return try ForceNetworkLayout().layout(MeasuredGraph(
            nodes: circles, groups: groups.map { .init(id: .init($0), label: try text.line($0), color: color[$0]) },
            edges: links.enumerated().map { edge($0, $1.source, $1.target, arrows: isDirected ? .forward : .none, line: lines[$0]) }))
    }
}

/// Columns of data sets and the way of the data between them.
private struct LineageFigure: GraphFigure {
    struct Row: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case dataset, column }
        let dataset, column: String
    }

    struct Context: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case links }
        let links: [Checked<Way>]
    }

    struct Way: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case source, target, label }
        let source, target: Checked<End>
        let label: String?
    }

    struct End: Fields, Hashable {
        enum CodingKeys: CodingKey, CaseIterable { case dataset, column }
        let dataset: String
        let column: String?
    }

    /// The columns by their place in the rows, because two data sets can have one of the same name.
    let nodes: [GraphGraphicsSource.Node]
    let links: [GraphGraphicsSource.Link]
    private let tables: [(name: String, rows: [Int])]
    private let ends: [(source: GraphEndpoint, target: GraphEndpoint)]

    init(_ source: Data, palette: [GraphColor]) throws {
        let payload = try FigurePayload<Row, Context, Nothing>(source), context = try payload.needed()
        var sets = Names("a data set of the rows"), rows: [[Int]] = [], place: [[String]: Int] = [:]
        for (index, row) in payload.data.enumerated() {
            guard !row.dataset.isEmpty, !row.column.isEmpty else { throw Problem("the name is empty", at: "/data/\(index)") }
            guard place.updateValue(index, forKey: [row.dataset, row.column]) == nil else {
                throw Problem("'\(row.dataset)' has the column '\(row.column)' twice", at: "/data/\(index)")
            }
            if sets.insert(row.dataset) { rows.append([]) }
            rows[sets.place[row.dataset] ?? 0].append(index)
        }
        func end(_ end: End, at path: String) throws -> GraphEndpoint {
            try sets.require(end.dataset, at: path + "/dataset")
            guard let column = end.column else { return .group(.init(end.dataset)) }
            guard let row = place[[end.dataset, column]] else { throw Problem("'\(column)' is not a column of '\(end.dataset)'", at: path + "/column") }
            return .node(.init("row \(row)"))
        }
        var known: Set<[String?]> = []
        ends = try context.links.enumerated().map { index, link in
            let path = "/context/links/\(index)", (a, b) = (link.source.fields, link.target.fields)
            guard known.insert([a.dataset, a.column, b.dataset, b.column, link.label]).inserted else { throw Problem("the link is there twice", at: path) }
            return (try end(a, at: path + "/source"), try end(b, at: path + "/target"))
        }
        nodes = payload.data.enumerated().map { .init(id: "row \($0)", label: $1.column, parent: nil) }
        links = zip(context.links, ends).map { link, ends in
            .init(source: ends.source.nodeID?.rawValue ?? link.source.dataset, target: ends.target.nodeID?.rawValue ?? link.target.dataset, label: link.label ?? "")
        }
        tables = zip(sets.all, rows).map { ($0, $1) }
    }

    func scene(_ text: GraphFigureText) throws -> GraphScene {
        let labels = try links.map { $0.label.isEmpty ? nil : try text.line($0.label) }
        let gap = max(72, (labels.compactMap { $0?.width }.max() ?? 0) + 40)
        return try TableGraphLayout(columnGap: gap).layout(TableGraph(
            tables: tables.map { name, rows in
                .init(id: .init(name), title: try text.line(name), rows: try rows.map { row in
                    let label = try text.line(nodes[row].label)
                    return try MeasuredNode(id: .init(nodes[row].id), label: label.text, width: label.width + 24, height: label.height + 7)
                })
            },
            links: ends.enumerated().map { .init(id: .init("link \($0)"), source: $1.source, target: $1.target, arrows: .forward, label: labels[$0]) }))
    }
}

// MARK: - Trees

/// A risk between its threats and its consequences.
private struct BowTieFigure: GraphFigure {
    struct Row: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case side, path, barrier }
        enum Side: String, Decodable { case threat, consequence }
        let side: Side
        let path: String
        let barrier: String?
    }

    struct Context: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case event, hazard }
        let event: String
        let hazard: String?
    }

    private struct Path { let id, name: String; var barriers: [String] }

    let nodes: [GraphGraphicsSource.Node]
    let links: [GraphGraphicsSource.Link]
    private let threats, consequences: [Path]
    private let event: String
    private let hazard: String?

    init(_ source: Data, palette: [GraphColor]) throws {
        let payload = try FigurePayload<Row, Context, Nothing>(source), context = try payload.needed()
        guard !context.event.isEmpty else { throw Problem("the event has a name", at: "/context/event") }
        func paths(_ side: Row.Side) throws -> [Path] {
            var found: [Path] = [], isOpen: Set<String> = []
            for (index, row) in payload.data.enumerated() where row.side == side {
                let path = "/data/\(index)"
                guard !row.path.isEmpty, row.barrier?.isEmpty != true else { throw Problem("the name is empty", at: path) }
                let place = found.firstIndex { $0.name == row.path }
                // The row of an open path is its only one.
                guard place == nil || row.barrier != nil && !isOpen.contains(row.path) else { throw Problem("'\(row.path)' has a row without a barrier and another one", at: path) }
                if row.barrier == nil { isOpen.insert(row.path) }
                if let place, let barrier = row.barrier {
                    guard !found[place].barriers.contains(barrier) else { throw Problem("'\(row.path)' has the barrier '\(barrier)' twice", at: path) }
                    found[place].barriers.append(barrier)
                } else {
                    found.append(.init(id: "\(side.rawValue) \(found.count)", name: row.path, barriers: row.barrier.map { [$0] } ?? []))
                }
            }
            guard !found.isEmpty else { throw Problem("there is no \(side.rawValue)", at: "/data") }
            return found
        }
        (threats, consequences) = (try paths(.threat), try paths(.consequence))
        (event, hazard) = (context.event, context.hazard)
        // The barriers of a path are its own, even if another path has one of the same name.
        func nodes(_ path: Path) -> [GraphGraphicsSource.Node] {
            [.init(id: path.id, label: path.name, parent: nil)] + path.barriers.enumerated().map { .init(id: "\(path.id) barrier \($0)", label: $1, parent: nil) }
        }
        let left = threats.map(nodes), right = consequences.map(nodes)
        self.nodes = [.init(id: "event", label: event, parent: nil)] + (hazard.map { [.init(id: "hazard", label: $0, parent: nil)] } ?? []) + (left + right).flatMap(\.self)
        func steps(_ ids: [String]) -> [GraphGraphicsSource.Link] { zip(ids, ids.dropFirst()).map { .init(source: $0, target: $1, label: "") } }
        links = left.flatMap { steps($0.map(\.id) + ["event"]) } + right.flatMap { steps(["event"] + $0.dropFirst().map(\.id) + [$0[0].id]) }
    }

    func scene(_ text: GraphFigureText) throws -> GraphScene {
        func path(_ path: Path) throws -> BowTie.Path {
            .init(try text.box(path.id, path.name, limit: 110, shape: .capsule),
                  barriers: try path.barriers.enumerated().map { try text.box("\(path.id) barrier \($0)", $1, limit: 90) })
        }
        return try BowTieLayout().layout(BowTie(
            event: text.box("event", event, limit: 90, shape: .circle), hazard: hazard.map { try text.box("hazard", $0) },
            threats: threats.map(path), consequences: consequences.map(path)))
    }
}

/// The rows of a tree whose points have a meaning of their own.
private func tree(_ rows: [(node: String, parent: String?)]) throws -> (children: [String: [Int]], root: Int) {
    let names = try Names("a node of the rows", rows.map(\.node)) { "/data/\($0)/node" }
    var children: [String: [Int]] = [:], root: Int?
    for (index, row) in rows.enumerated() {
        guard let parent = row.parent else {
            if let root { throw Problem("a tree has one root, not '\(rows[root].node)' and '\(row.node)'", at: "/data/\(index)") }
            root = index
            continue
        }
        try names.require(parent, at: "/data/\(index)/parent")
        children[parent, default: []].append(index)
    }
    var reached: Set<Int> = [], open = root.map { [$0] } ?? []
    while let index = open.popLast() {
        reached.insert(index)
        open += children[rows[index].node] ?? []
    }
    if let lost = rows.indices.first(where: { !reached.contains($0) }) { throw Problem("'\(rows[lost].node)' is below itself or has no way to a root", at: "/data/\(lost)/parent") }
    return (children, root ?? 0)
}

/// Failures and how they act together.
private struct FaultFigure: GraphFigure {
    struct Row: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case node, parent, gate, label, probability }
        enum Gate: String, Decodable { case and, or }
        let node: String
        let parent: String?
        let gate: Gate?
        let label: String?
        let probability: Double?
    }

    let nodes: [GraphGraphicsSource.Node]
    let links: [GraphGraphicsSource.Link]
    private let gates: [FaultEvent.Gate?]
    private let probabilities: [Double?]

    init(_ source: Data, palette: [GraphColor]) throws {
        let rows = try FigurePayload<Row, Nothing, Nothing>(source).data
        let children = try tree(rows.map { ($0.node, $0.parent) }).children
        let known = rows.first { children[$0.node] == nil }?.probability != nil
        for (index, row) in rows.enumerated() {
            let path = "/data/\(index)", hasCauses = children[row.node] != nil
            guard (row.gate != nil) == hasCauses else { throw Problem(hasCauses ? "'\(row.node)' has causes and no gate" : "'\(row.node)' has a gate and no causes", at: path) }
            if hasCauses, row.probability != nil { throw Problem("the probability of '\(row.node)' follows from its causes", at: path + "/probability") }
            if !hasCauses, (row.probability != nil) != known { throw Problem("either all events without causes have a probability or none", at: path) }
            if let value = row.probability, !(0...1).contains(value) { throw Problem("a probability lies between 0 and 1", at: path + "/probability") }
        }
        nodes = rows.map { .init(id: $0.node, label: $0.label ?? $0.node, parent: $0.parent) }
        links = rows.compactMap { row in row.parent.map { .init(source: $0, target: row.node, label: "") } }
        gates = rows.map { $0.gate.map { $0 == .and ? .and : .or } }
        probabilities = rows.map(\.probability)
    }

    func scene(_ text: GraphFigureText) throws -> GraphScene {
        func events(_ values: [NodeID: Double]) throws -> [FaultEvent] {
            try nodes.enumerated().map { index, node in
                let value = values[.init(node.id)].map { GraphNumber.percent($0, isComputed: gates[index] != nil) }
                let box = gates[index] == nil
                    ? try text.mark(node.id, side: 26, caption: node.label, below: value)
                    : try text.box(node.id, node.label, detail: value)
                return FaultEvent(box, parent: node.parent.map { .init($0) }, gate: gates[index], probability: probabilities[index])
            }
        }
        let plain = try events([:])
        return try FaultTreeLayout().layout(probabilities.contains { $0 != nil } ? events(FaultProbabilities(plain).probability) : plain)
    }
}

/// Choices, chances and what comes out.
private struct DecisionFigure: GraphFigure {
    struct Row: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case node, kind, parent, branch, probability, value }
        enum Kind: String, Decodable { case decision, chance, result }
        let node: String
        let kind: Kind
        let parent, branch: String?
        let probability, value: Double?
    }

    struct Parameters: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case best }
        enum Best: String, Decodable { case highest, lowest }
        let best: Best?
    }

    let nodes: [GraphGraphicsSource.Node]
    let links: [GraphGraphicsSource.Link]
    private let rows: [Row]
    private let lowest: Bool

    init(_ source: Data, palette: [GraphColor]) throws {
        let payload = try FigurePayload<Row, Nothing, Parameters>(source)
        let rows = payload.data.map(\.fields)
        self.rows = rows
        lowest = payload.parameters?.best == .lowest
        let (children, root) = try tree(rows.map { ($0.node, $0.parent) })
        let kinds = Dictionary(uniqueKeysWithValues: rows.map { ($0.node, $0.kind) })
        for (index, row) in rows.enumerated() {
            let path = "/data/\(index)", isAfterChance = row.parent.flatMap { kinds[$0] } == .chance
            if index == root, row.branch != nil || row.probability != nil || row.kind != .result && row.value != nil {
                throw Problem("no branch leads to the first point, so it has no 'branch', 'probability' or 'value'", at: path)
            }
            guard (row.kind == .result) == (children[row.node] == nil) else {
                throw Problem(row.kind == .result ? "the result '\(row.node)' has branches" : "'\(row.node)' has no branches; only a result ends a branch", at: path)
            }
            if row.kind == .result, row.value == nil { throw Problem("the result '\(row.node)' has no value", at: path) }
            guard isAfterChance == (row.probability != nil) else {
                throw Problem(isAfterChance ? "'\(row.node)' comes after a chance and has no probability" : "'\(row.node)' has a probability and doesn't come after a chance", at: path)
            }
            if let value = row.probability, !(0...1).contains(value) { throw Problem("a probability lies between 0 and 1", at: path + "/probability") }
            if row.kind == .chance {
                let sum = (children[row.node] ?? []).reduce(0) { $0 + (rows[$1].probability ?? 0) }
                guard abs(sum - 1) < 1e-6 else { throw Problem("the probabilities after '\(row.node)' add up to \(GraphNumber.text(sum)), not 1", at: path) }
            }
        }
        nodes = rows.map { .init(id: $0.node, label: $0.branch ?? "", parent: $0.parent) }
        links = rows.compactMap { row in row.parent.map { .init(source: $0, target: row.node, label: row.branch ?? "") } }
    }

    func scene(_ text: GraphFigureText) throws -> GraphScene {
        func points(_ values: DecisionValues?) throws -> [DecisionPoint] {
            try rows.map { row in
                let id = NodeID(row.node), side: Double = switch row.kind { case .decision: 22; case .chance: 24; case .result: 18 }
                // What a result is worth stands at its end. What a branch costs stands on it, and so it isn't in the number of the point behind it.
                let caption = row.kind == .result ? row.value.map { GraphNumber.text($0) }
                    : values?.expected[id].map { GraphNumber.text($0 - (row.value ?? 0), isComputed: true) }
                let start = [row.branch, row.probability.map { GraphNumber.percent($0) }].compactMap(\.self).joined(separator: " ")
                let branch = [start, row.kind == .result ? "" : row.value.map { GraphNumber.signed($0) } ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
                return DecisionPoint(try text.mark(row.node, side: side, caption: caption, spoken: caption.map { "\(row.node), \($0)" }),
                                     kind: .init(rawValue: row.kind.rawValue) ?? .result, parent: row.parent.map { .init($0) },
                                     branch: branch.isEmpty ? nil : try text.line(branch), probability: row.probability, value: row.value,
                                     line: values?.best.contains(id) == true ? .thick : nil)
            }
        }
        return try DecisionTreeLayout().layout(points(DecisionValues(points(nil), lowest: lowest)))
    }
}

/// People with both of their parents.
private struct FamilyFigure: GraphFigure {
    struct Row: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case person, label, detail, parents }
        let person: String
        let label, detail: String?
        let parents: [String]?
    }

    struct Context: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case partnerships }
        let partnerships: [Checked<Partnership>]?
    }

    struct Partnership: Fields {
        enum CodingKeys: CodingKey, CaseIterable { case partners, label }
        let partners: [String]
        let label: String?
    }

    private struct Home { let parents: [String]; var label: String?; var children: [String] = [] }

    let nodes: [GraphGraphicsSource.Node]
    /// From each parent to the child.
    let links: [GraphGraphicsSource.Link]
    private let homes: [Home]

    init(_ source: Data, palette: [GraphColor]) throws {
        let payload = try FigurePayload<Row, Context, Nothing>(source), rows = payload.data
        let people = try Names("a person of the rows", rows.map(\.person)) { "/data/\($0)/person" }
        var homes: [Home] = [], place: [Set<String>: Int] = [:]
        for (index, pair) in (payload.context?.partnerships ?? []).enumerated() {
            let path = "/context/partnerships/\(index)"
            guard pair.partners.count == 2 else { throw Problem("a partnership has two partners", at: path + "/partners") }
            for (position, name) in pair.partners.enumerated() { try people.require(name, at: "\(path)/partners/\(position)") }
            guard pair.partners[0] != pair.partners[1] else { throw Problem("'\(pair.partners[0])' is their own partner", at: path + "/partners") }
            guard place.updateValue(homes.count, forKey: Set(pair.partners)) == nil else {
                throw Problem("the partnership of '\(pair.partners[0])' and '\(pair.partners[1])' is there twice", at: path)
            }
            homes.append(.init(parents: pair.partners, label: pair.label))
        }
        for (index, row) in rows.enumerated() {
            guard let parents = row.parents else { continue }
            let path = "/data/\(index)/parents"
            guard (1...2).contains(parents.count), Set(parents).count == parents.count else { throw Problem("a person has one or two known parents", at: path) }
            for (position, name) in parents.enumerated() { try people.require(name, at: "\(path)/\(position)") }
            let home = place[Set(parents)] ?? homes.count
            if home == homes.count {
                place[Set(parents)] = home
                homes.append(.init(parents: parents))
            }
            homes[home].children.append(row.person)
        }
        // Up from each person: neither they nor a partner of theirs may stand there.
        let parents = Dictionary(uniqueKeysWithValues: rows.map { ($0.person, $0.parents ?? []) })
        for (index, row) in rows.enumerated() {
            var above: Set<String> = [], open = parents[row.person] ?? []
            while let name = open.popLast() { if above.insert(name).inserted { open += parents[name] ?? [] } }
            if above.contains(row.person) { throw Problem("'\(row.person)' is their own ancestor", at: "/data/\(index)/parents") }
            for home in homes where home.parents.count == 2 && home.parents.contains(row.person) {
                if let partner = home.parents.first(where: { $0 != row.person }), above.contains(partner) {
                    throw Problem("'\(partner)' is an ancestor and a partner of '\(row.person)'", at: "/data/\(index)/person")
                }
            }
        }
        nodes = rows.map { .init(id: $0.person, label: $0.label ?? $0.person, parent: nil, detail: $0.detail) }
        links = rows.flatMap { row in (row.parents ?? []).map { .init(source: $0, target: row.person, label: "") } }
        self.homes = homes
    }

    func scene(_ text: GraphFigureText) throws -> GraphScene {
        try FamilyTreeLayout().layout(FamilyTree(people: nodes.map { try text.box($0.id, $0.label, detail: $0.detail, limit: 120) }, families: homes.enumerated().map { index, home in
            let children = home.children.map { NodeID($0) }
            guard home.parents.count == 2 else { return Family(.init(home.parents[0]), children: children) }
            // Two partners without words between them are joined by a dot.
            let mark = try home.label.map { try text.box("partners \(index)", $0, shape: .capsule) } ?? text.mark("partners \(index)", side: 10, caption: nil)
            return Family(.init(home.parents[0]), .init(home.parents[1]), union: mark, children: children)
        }))
    }
}
#endif
