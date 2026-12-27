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

    /// What a type is for, what it answers and, in brackets, what people call it.
    /// - Parameter brief: only the first of the questions it answers.
    func summary(_ type: DiagramType, brief: Bool = false) -> String {
        var parts = [catalogue.profile(type)?.purpose ?? ""]
        if let answers = catalogue.cards[type]?.answers { parts.append(answers.prefix(brief ? 1 : answers.count).joined(separator: " ")) }
        if let names = catalogue.commonNames[type], !names.isEmpty {
            parts.append("(\(names.joined(separator: ", ")))")
        }
        return parts.filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// `{"model name": {"id": "summary"}}` in the catalogue's order.
    func overview(of types: [DiagramType], brief: Bool = false) -> String {
        grouped(types.map { type in
            (catalogue.models.first { $0.id == type.model }?.name ?? type.model, id(type), summary(type, brief: brief))
        })
    }

    /// Something people want to show, with the types that do.
    struct Topic: Hashable, Sendable {
        let id: String
        let summary: String
        let types: [DiagramType]
    }

    /// The catalogue's reader questions. The types that answer none, such as a
    /// colour palette, follow by the model of their data.
    var topics: [Topic] {
        catalogue.questions.map { question in
            let types = catalogue.types(answering: question.id)
            return Topic(id: question.id, summary: "\(question.name): \(question.asks) \(examples(types))", types: types)
        } + catalogue.models.compactMap { model in
            let rest = catalogue.types.filter { $0.model == model.id && catalogue.questionsByType[$0]?.isEmpty != false }
            return rest.isEmpty ? nil : Topic(id: model.id, summary: "\(model.name): \(model.purpose) \(examples(rest))", types: rest)
        }
    }

    /// What people call some of the types, from as many families as possible.
    /// A small model finds a topic by the diagrams it knows sooner than by a question alone.
    private func examples(_ types: [DiagramType]) -> String {
        var rank: [String: Int] = [:]
        let ranked = types.enumerated().map { index, type in
            let family = "\(type.model)/\(type.family)"
            defer { rank[family, default: 0] += 1 }
            return (rank: rank[family, default: 0], index: index, type: type)
        }
        let names = ranked.sorted { ($0.rank, $0.index) < ($1.rank, $1.index) }.prefix(10).map { entry in
            catalogue.commonNames[entry.type]?.first ?? catalogue.profile(entry.type)?.name ?? entry.type.profile
        }
        return "Shown by \(names.joined(separator: ", "))."
    }

    func overview(of topics: [Topic]) -> String {
        Self.text(Self.object(topics.map { Self.member($0.id, .string($0.summary)) }))
    }

    private func grouped(_ entries: [(group: String, id: String, text: String)]) -> String {
        var groups: [(name: String, members: [JSONMember])] = []
        for entry in entries {
            // The types of a topic don't come model by model, and a JSON object names each group once.
            let index = groups.firstIndex { $0.name == entry.group } ?? groups.count
            if index == groups.count { groups.append((entry.group, [])) }
            groups[index].members.append(Self.member(entry.id, .string(entry.text)))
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
