// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Foundation
import JSON

/// The icon names that Swift-Composition-Graphics draws, for reporting the others.
///
/// The renderer shows a neutral sign for a name it doesn't know, and its drawing can't say
/// so. The names come from the renderer's own table (`tools/build_icon_names.py`).
struct IconNames: Decodable, Sendable {
    /// The catalogue engine that draws these icons.
    static let engine = "composition-graphics"

    let names: Set<String>
    /// Beginnings that stand for a whole family, such as `file` for `file-music`.
    let prefixes: [String]

    private static let cached = Result { try load() }

    static func bundled() throws -> IconNames { try cached.get() }

    private static func load() throws -> IconNames {
        guard let url = Bundle.module.url(forResource: "composition-icons", withExtension: "json", subdirectory: "Resources")
            ?? Bundle.module.url(forResource: "composition-icons", withExtension: "json") else {
            throw ProjectionError.missingResource("composition-icons.json")
        }
        return try JSONDecoder().decode(IconNames.self, from: Data(contentsOf: url))
    }

    /// Reads a name as the renderer does: in any case, with or without `lucide:` in front.
    func contains(_ rawName: String) -> Bool {
        var name = rawName.lowercased().trimmingCharacters(in: .whitespaces)
        if name.hasPrefix("lucide:") { name = String(name.dropFirst("lucide:".count)) }
        return names.contains(name) || prefixes.contains { name.hasPrefix($0) }
    }

    /// One finding for each row whose icon is drawn as a neutral sign.
    func unknown(in data: JSONValue) -> [SemanticDiagnostic] {
        (data.arrayValue ?? []).enumerated().compactMap { index, row in
            guard let icon = row["icon"]?.stringValue, !icon.isEmpty, !contains(icon) else { return nil }
            return SemanticDiagnostic(kind: .unknownIcon, severity: .missingInformation, path: "data[\(index)].icon",
                                      message: "There is no icon named '\(icon)'; a neutral sign is drawn instead.",
                                      suggestion: "Choose a known icon, such as users, calendar or shield, or leave it out.")
        }
    }
}
