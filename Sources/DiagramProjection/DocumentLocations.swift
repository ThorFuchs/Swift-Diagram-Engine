// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import JSON

/// Where a finding about a contract's payload stands in the document that the payload came from.
///
/// The catalogue checks `data[2].value` and `context.unit`. Whoever wrote the document knows neither; there it is the
/// column `sales` of the third row, and that column's unit.
package struct DocumentLocations {
    let document: DiagramDocument
    let specimen: Specimen
    /// Whether the rows were computed, so that no line of the document holds them.
    let isComputed: Bool

    package init(document: DiagramDocument, specimen: Specimen, isComputed: Bool) {
        (self.document, self.specimen, self.isComputed) = (document, specimen, isComputed)
    }

    /// Any error of a projection as findings with paths of the document; nil for an error that isn't about it.
    package func findings(of error: any Error) -> [SelectionFinding]? {
        switch error {
        case let error as DiagramDocumentError: return error.findings
        case let error as ExactPayloadError:
            return error.issues.map { finding("precision", $0.path, $0.description, Projector.correction(for: $0)) }
        case let error as ProjectionError: return findings(of: error)
        default: return nil
        }
    }

    private func findings(of error: ProjectionError) -> [SelectionFinding]? {
        switch error {
        case .unknownSelector(let name):
            return [SelectionFinding(rule: "type", path: "projection.type", message: "The catalogue has no diagram type \(name).",
                                     suggestion: "Use model/family/profile, such as keyed-measures/bar/grouped-column.")]
        case .invalidPayload(let violations): return violations.map(finding)
        case .semanticViolations(let diagnostics):
            return diagnostics.map { finding($0.kind.rawValue, $0.path, $0.message, $0.suggestion, related: $0.related.map(location)) }
        case .optionsNotDrawn(let findings):
            return findings.map { finding("option", $0.path, $0.message, $0.suggestion) }
        case .additionNotAccepted(let name, _):
            return [SelectionFinding(rule: "addition", path: place(ofAddition: name), message: "\(specimen.name) takes no \(name).", suggestion: "Remove it.")]
        case .additionNotDrawn(let name, let engine, let engines):
            return [SelectionFinding(rule: "addition", path: place(ofAddition: name), message: "\(engine) can't draw \(name).",
                                     suggestion: engines.isEmpty ? "Remove it." : "Draw it with \(engines.joined(separator: " or ")), or remove it.")]
        case .unknownProfile(let name):
            return [SelectionFinding(rule: "style", path: "style.profile", message: "There is no profile \(name).",
                                     suggestion: "Use \(DiagramProfile.allCases.map(\.rawValue).joined(separator: " or ")).")]
        case .unknownLook(let name):
            return [SelectionFinding(rule: "style", path: "style.look", message: "There is no look \(name).", suggestion: "Use normal or notebook.")]
        case .noRecipe, .engineHasNoLanguage, .missingStyleRole, .missingResource, .template: return nil
        }
    }

    private func finding(_ violation: SchemaViolation) -> SelectionFinding {
        let missing = "missing required property "
        if violation.message.hasPrefix(missing) {
            let name = String(violation.message.dropFirst(missing.count))
            if violation.path == "context" {
                return SelectionFinding(rule: "schema", path: location("context.\(name)"), message: "This is not declared.",
                                        suggestion: Projector.question(forContext: name))
            }
            let place = location(violation.path + "." + name)
            return SelectionFinding(rule: "schema", path: place, message: "This is missing.",
                                    suggestion: "Add \(place.split(separator: ".").last ?? "it").")
        }
        return finding("schema", violation.path, violation.message, Projector.correction(for: violation))
    }

    private func finding(_ rule: String, _ path: String, _ message: String, _ suggestion: String, related: [String] = []) -> SelectionFinding {
        SelectionFinding(rule: rule, path: location(path), related: related, message: message, suggestion: suggestion)
    }

    private func place(ofAddition name: String) -> String {
        switch name {
        case "change", "valueLine": "annotations"
        case "dataTableTotal": "presentation.dataTable.total"
        case "others": "projection.others"
        default: "presentation.\(name)"
        }
    }

    /// A path of the payload, such as `data[2].value`, as one of the document, such as `source.rows[2].sales`.
    package func location(_ path: String) -> String {
        if path == "qualifications.additive" { return "projection.additive" }
        if let rest = path.dropping("data") {
            guard case .rows = document.source.content else { return "source.value" + rest }
            let rows = isComputed ? "the computed rows" : "source.rows"
            // `[2].value`: the first name after the row is a role.
            guard let dot = rest.firstIndex(of: ".") else { return rows + rest }
            let names = rest[rest.index(after: dot)...], end = names.firstIndex { $0 == "." || $0 == "[" } ?? names.endIndex
            let role = String(names[..<end])
            return rows + rest[...dot] + (document.projection.roles[role] ?? role) + names[end...]
        }
        if let rest = path.dropping("context.") {
            let end = rest.firstIndex { $0 == "." || $0 == "[" } ?? rest.endIndex, name = String(rest[..<end])
            for role in specimen.input.roles {
                let column = document.projection.roles[role.name] ?? role.name
                if role.unit == name { return "source.columns.\(column).unit" }
                if role.order == name { return "source.columns.\(column).order" + rest[end...] }
            }
            return "source.context." + rest
        }
        if let rest = path.dropping("parameters.") {
            let end = rest.firstIndex { $0 == "." || $0 == "[" } ?? rest.endIndex, name = String(rest[..<end])
            if let short = specimen.parameters.presentation.first(where: { $0.value == name })?.key { return "presentation.\(short)" + rest[end...] }
            return "projection.options." + rest
        }
        return path
    }
}

extension String {
    fileprivate func dropping(_ prefix: String) -> String? {
        hasPrefix(prefix) ? String(dropFirst(prefix.count)) : nil
    }
}
