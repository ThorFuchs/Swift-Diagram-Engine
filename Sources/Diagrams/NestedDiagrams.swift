// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Diagrams that a composition request brings along, such as the chart beside a message.
///
/// The request's source is a composition document with one more member, `diagrams`. It holds a complete
/// `DiagramRequest` for each asset ID that the document names:
///
/// ```json
/// { "schemaVersion": 1,
///   "figure": { "message": "…", "items": [ { "kind": "diagram", "asset": "diagram-1", "alt": "…" } ] },
///   "frame": { "width": 680, "height": 400, "unit": "pt", "padding": 16 },
///   "diagrams": { "diagram-1": { "language": "swift-charts", "source": "…", "appearance": "light" } } }
/// ```
///
/// So one request still says everything about its drawing, and equal requests can share a cache entry. The engine
/// for compositions draws the diagrams first and gives the document without the member to Swift-Composition-Graphics.
public enum NestedDiagrams {
    /// The member's name.
    public static let member = "diagrams"
    /// The most diagrams in one request.
    public static let maximumCount = 4

    /// The document without its diagrams, and the diagrams in the order of their IDs.
    public struct Parts: Sendable {
        public var document: String
        public var diagrams: [(id: String, request: DiagramRequest)]
    }

    /// Takes a source apart; nil if it brings no diagrams.
    ///
    /// - Throws: `DiagramError.engine(_:)` when the member isn't an object of requests, holds more than
    ///   ``maximumCount``, or when a diagram brings diagrams itself.
    public static func parts(of source: String) throws(DiagramError) -> Parts? {
        // Most sources have none; reading them twice would be a waste.
        guard source.contains("\"\(member)\""), var edit = JSONTextEdit(source),
              let index = edit.root.members.firstIndex(where: { $0.key == member }) else { return nil }
        let members = edit.root.members, own = members[index]
        let requests: [String: DiagramRequest]
        do {
            requests = try JSONDecoder().decode([String: DiagramRequest].self, from: Data(edit.text(own.value.range).utf8))
        } catch {
            throw .engine("\(member) is not an object with a diagram request for each ID: \(error)")
        }
        guard requests.count <= maximumCount else { throw .engine("\(member) holds \(requests.count) diagrams; the most is \(maximumCount)") }
        for (id, request) in requests.sorted(by: { $0.key < $1.key }) where JSONTextEdit(request.source)?.root[member] != nil {
            throw .engine("the diagram \(id) brings diagrams itself")
        }
        // With one of the commas beside it.
        let from = index + 1 < members.count || index == 0 ? own.keyRange.lowerBound : members[index - 1].value.range.upperBound
        let to = index + 1 < members.count ? members[index + 1].keyRange.lowerBound : own.value.range.upperBound
        edit.replace(from..<to, with: "")
        return Parts(document: edit.result ?? source, diagrams: requests.sorted { $0.key < $1.key }.map { ($0.key, $0.value) })
    }
}
