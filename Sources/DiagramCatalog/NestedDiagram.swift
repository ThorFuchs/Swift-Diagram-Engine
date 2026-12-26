// SPDX-License-Identifier: Apache-2.0

/// A diagram that stands in the data of another one, such as the chart in a message figure.
public struct NestedDiagram: Hashable, Sendable {
    /// Where it stands, such as `data[0].diagram`. Its own findings have paths that begin with it.
    public var path: String
    /// The row that holds it.
    public var row: Int
    /// The type as the data names it, `model/family/profile`.
    public var type: String
    public var data: JSONValue
    public var context: JSONValue?
    public var parameters: JSONValue?

    public var selector: ProfileSelector? { ProfileSelector(type) }
}

extension Catalog {
    /// The specimen whose rows hold other diagrams.
    static let messageFigure = "composition.message-figure"

    /// The diagrams in a payload, in the order of the rows. Only `composition.message-figure` has any.
    /// A row that the schemas reject is left out.
    public func nestedDiagrams(in data: JSONValue, for specimen: Specimen) -> [NestedDiagram] {
        guard specimen.id == Self.messageFigure else { return [] }
        return (data.arrayValue ?? []).enumerated().compactMap { index, row in
            guard let diagram = row["diagram"], let type = diagram["type"]?.stringValue, let data = diagram["data"] else { return nil }
            return NestedDiagram(path: "data[\(index)].diagram", row: index, type: type, data: data,
                                 context: diagram["context"], parameters: diagram["parameters"])
        }
    }

    /// The specimen of a nested diagram, unless it is unknown or would hold diagrams itself.
    public func specimen(of diagram: NestedDiagram) -> Specimen? {
        diagram.selector.flatMap { specimens(for: $0).first }.flatMap { $0.id == Self.messageFigure ? nil : $0 }
    }

    /// What is wrong with the diagrams in a payload by the schemas of their own types.
    func nestedViolations(in data: JSONValue, for specimen: Specimen) -> [SchemaViolation] {
        nestedDiagrams(in: data, for: specimen).flatMap { diagram -> [SchemaViolation] in
            guard let own = self.specimen(of: diagram) else {
                let isKnown = diagram.selector.map { !specimens(for: $0).isEmpty } ?? false
                return [SchemaViolation(path: "\(diagram.path).type", message: isKnown ? "a message figure can't stand in another one" : "there is no diagram type \(diagram.type)")]
            }
            return validate(data: diagram.data, context: diagram.context, parameters: diagram.parameters, for: own)
                .map { SchemaViolation(path: "\(diagram.path).\($0.path)", message: $0.message) }
        }
    }

    /// The findings of the rules of the diagrams' own types.
    func nestedFindings(in data: JSONValue, qualifications: DataQualifications, for specimen: Specimen) -> [SemanticDiagnostic] {
        nestedDiagrams(in: data, for: specimen).flatMap { diagram -> [SemanticDiagnostic] in
            guard let own = self.specimen(of: diagram) else { return [] }
            /// The qualifications are those of the whole payload.
            func place(_ path: String) -> String { path.hasPrefix("qualifications") ? path : "\(diagram.path).\(path)" }
            return checkSemantics(data: diagram.data, context: diagram.context, parameters: diagram.parameters, qualifications: qualifications, for: own)
                .diagnostics.map { finding in
                    var finding = finding
                    finding.path = place(finding.path)
                    finding.related = finding.related.map(place)
                    return finding
                }
        }
    }
}
