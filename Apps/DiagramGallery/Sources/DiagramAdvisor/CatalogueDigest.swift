// SPDX-License-Identifier: Apache-2.0
import DiagramProfiles
import JSON

/// The catalogue as a model reads it: a short JSON overview to choose from,
/// and the full cards of a few types to compare.
struct CatalogueDigest: Sendable {
    let catalogue: DiagramCatalogue
    /// The profile's name alone where it is unique, because it is shorter and
    /// says what it means. Otherwise the whole key.
    private let ids: [DiagramType: String]
    private let types: [String: DiagramType]

    init(_ catalogue: DiagramCatalogue) {
        self.catalogue = catalogue
        let all = catalogue.types
        let count = Dictionary(all.map { ($0.profile, 1) }, uniquingKeysWith: +)
        ids = Dictionary(uniqueKeysWithValues: all.map { ($0, count[$0.profile] == 1 ? $0.profile : $0.description) })
        types = Dictionary(uniqueKeysWithValues: ids.map { ($1.lowercased(), $0) })
    }

    func id(_ type: DiagramType) -> String { ids[type] ?? type.description }

    /// The type an id from a model stands for: also the whole key, or an id in other case.
    func type(_ id: String) -> DiagramType? {
        let id = id.split(whereSeparator: \.isWhitespace).joined(separator: " ").lowercased()
        return types[id] ?? DiagramType(id).flatMap(catalogue.current)
    }

    // MARK: Overview

    /// What a type is for, what it answers and what people call it.
    func summary(_ type: DiagramType) -> String {
        var parts = [catalogue.profile(type)?.purpose ?? ""]
        if let answers = catalogue.cards[type]?.answers { parts.append(answers.joined(separator: " ")) }
        if let names = catalogue.commonNames[type], !names.isEmpty {
            parts.append("Also called \(names.joined(separator: ", ")).")
        }
        return parts.filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// `{"model name": {"id": "summary"}}` in the catalogue's order.
    func overview(of types: [DiagramType]) -> String {
        grouped(types.map { type in
            (catalogue.models.first { $0.id == type.model }?.name ?? type.model, id(type), summary(type))
        })
    }

    /// A family's id is `model/family`.
    struct Family: Hashable, Sendable {
        let id: String
        let model: String
        let summary: String
        let types: [DiagramType]
    }

    /// The families, each with its purpose and the names of its types.
    var families: [Family] {
        catalogue.models.flatMap { model in
            model.families.map { family in
                Family(id: "\(model.id)/\(family.id)", model: model.name,
                       summary: "\(family.purpose) \(family.profiles.map(\.name).joined(separator: ", ")).",
                       types: family.profiles.map { DiagramType(model: model.id, family: family.id, profile: $0.id) })
            }
        }
    }

    func overview(of families: [Family]) -> String { grouped(families.map { ($0.model, $0.id, $0.summary) }) }

    private func grouped(_ entries: [(group: String, id: String, text: String)]) -> String {
        var groups: [(name: String, members: [JSONMember])] = []
        for entry in entries {
            if groups.last?.name != entry.group { groups.append((entry.group, [])) }
            groups[groups.count - 1].members.append(Self.member(entry.id, .string(entry.text)))
        }
        return Self.text(Self.object(groups.map { Self.member($0.name, Self.object($0.members)) }))
    }

    // MARK: Cards

    /// The whole card of a type, with the data it needs.
    func card(_ type: DiagramType) -> String {
        func list(_ texts: [String]) -> JSON { .array(texts.map { .string($0) }) }
        var members = [Self.member("id", .string(id(type)))]
        if let profile = catalogue.profile(type) {
            members += [Self.member("name", .string(profile.name)), Self.member("purpose", .string(profile.purpose))]
        }
        if let card = catalogue.cards[type] {
            members += [
                Self.member("answers", list(card.answers)),
                Self.member("notFor", .array(card.notFor.map { mismatch in
                    Self.object([Self.member("need", .string(mismatch.need))]
                        + (mismatch.instead.map { [Self.member("instead", .string(id($0)))] } ?? []))
                })),
                Self.member("reading", .string(card.reading)),
                Self.member("emphasizes", list(card.emphasizes)),
                Self.member("hides", list(card.hides)),
                Self.member("misuse", list(card.misuse)),
                Self.member("example", .string(card.example)),
            ]
        }
        if let roles = catalogue.contracts[type]?.roles, !roles.isEmpty {
            members.append(Self.member("data", list(roles.map { role in
                [role.name, role.scale?.rawValue, role.kind.rawValue, role.required ? nil : "optional"]
                    .compactMap(\.self).joined(separator: " ")
            })))
        }
        return Self.text(Self.object(members))
    }

    private static func member(_ name: String, _ value: JSON) -> JSONMember { JSONMember(JSONKey(name), value: value) }
    /// Building and writing fail only beyond the size limits of Swift-JSON, far above this catalogue.
    private static func object(_ members: [JSONMember]) -> JSON { (try? JSONObject(members: members)).map(JSON.object) ?? .null }
    private static func text(_ json: JSON) -> String { (try? JSONWriter().writeString(json)) ?? "" }
}
