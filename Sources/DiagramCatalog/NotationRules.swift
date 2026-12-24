// SPDX-License-Identifier: Apache-2.0

/// The rules of grammars, patterns, records, event models and networks whose
/// parts have kinds. A row the schemas already reject is skipped here, so
/// nothing is reported twice.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func notationFindings(_ id: String, rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic]? {
        func list(_ name: String) -> [JSONValue] { context?[name]?.arrayValue ?? [] }
        switch id {
        case "event-model":
            return events(rows)
        case "railroad-grammar":
            return repeats(rows, by: ["node"]) + parents(rows) + grammar(rows)
        case "railroad-regex":
            return repeats(rows, by: ["name"]) + patterns(rows)
        case "structured-data-inspection":
            return tree(rows) + record(rows)
        case "architecture-topology":
            return topology(rows, services: list("services"), groups: list("groups"))
        case "typed-component-network":
            return repeats(list("components"), by: ["component"], at: "context.components")
                + unknownEnds(of: rows, at: "data", names: names(list("components"), "component"), what: "listed in context.components") + loops(rows)
        case "styled-network":
            return repeats(list("kinds"), by: ["kind"], at: "context.kinds") + unlisted(rows, "kind", in: list("kinds").compactMap { $0["kind"]?.stringValue }, at: "context.kinds")
                + repeats(list("nodes"), by: ["node"], at: "context.nodes")
                + unlisted(list("nodes"), "node", of: "context.nodes", in: rows.flatMap { [$0["source"], $0["target"]].compactMap { $0?.stringValue } }, at: "data")
        case "process-chain":
            return repeats(rows, by: ["step"]) + waiting(rows)
        default:
            return nil
        }
    }

    static func loops(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().compactMap { index, row in
            guard let name = row["source"]?.stringValue, name == row["target"]?.stringValue else { return nil }
            return SemanticDiagnostic(kind: .cycle, severity: .violation, path: "data[\(index)]", message: "\(name) is connected to itself.",
                                      suggestion: "Remove the row, or name the other end.")
        }
    }

    // MARK: Events and steps

    private static func events(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        var kinds: [Double: String] = [:]
        var last: Double?
        for (index, row) in rows.enumerated() {
            guard let step = row["step"]?.numberValue, let kind = row["kind"]?.stringValue else { continue }
            if let last, step <= last {
                found.append(SemanticDiagnostic(kind: kinds[step] == nil ? .outOfOrder : .duplicateKey, severity: .violation, path: "data[\(index)].step",
                                                message: "Step \(format(step)) comes after step \(format(last)).", suggestion: "Number the steps in the order of the rows."))
            }
            for (place, before) in (row["after"]?.arrayValue ?? []).enumerated() {
                guard let number = before.numberValue else { continue }
                let path = "data[\(index)].after[\(place)]"
                guard let cause = kinds[number] else {
                    found.append(SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: path, message: "Step \(format(number)) is not a step before \(format(step)).",
                                                    suggestion: "Name an earlier step."))
                    continue
                }
                let allowed = switch kind {
                case "command": ["screen", "processor"]
                case "event": ["command"]
                case "readModel": ["event"]
                default: ["readModel"]
                }
                // A processor may also wait for an event itself.
                if !allowed.contains(cause), !(kind == "processor" && cause == "event") {
                    found.append(contradiction(at: path, "Step \(format(step)) is a \(kind) and follows a \(cause).", "Let it follow a \(allowed.joined(separator: " or a ")), or correct the kind."))
                }
            }
            kinds[step] = kind
            last = max(last ?? step, step)
        }
        return found
    }

    private static func waiting(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let before = Dictionary(rows.compactMap { row in
            row["step"]?.stringValue.map { ($0, row["after"]?.arrayValue?.compactMap(\.stringValue) ?? []) }
        }, uniquingKeysWith: { first, _ in first })
        var found: [SemanticDiagnostic] = []
        for (index, row) in rows.enumerated() {
            guard let step = row["step"]?.stringValue else { continue }
            for (place, name) in (row["after"]?.arrayValue ?? []).compactMap(\.stringValue).enumerated() where before[name] == nil {
                found.append(SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: "data[\(index)].after[\(place)]", message: "\(name) is not a step of the rows.",
                                                suggestion: "Correct the name, or add a row for \(name)."))
            }
            if reaches(step, along: before) {
                found.append(SemanticDiagnostic(kind: .cycle, severity: .violation, path: "data[\(index)].after", message: "\(step) waits for itself.",
                                                suggestion: "Remove one of the steps it waits for."))
            }
        }
        return found
    }

    private static func reaches(_ step: String, along before: [String: [String]]) -> Bool {
        var open = before[step] ?? [], seen: Set<String> = []
        while let name = open.popLast() {
            if name == step { return true }
            if seen.insert(name).inserted { open += before[name] ?? [] }
        }
        return false
    }

    // MARK: Grammars, patterns and records

    private static func grammar(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let withParts = names(rows, "parent")
        var found: [SemanticDiagnostic] = []
        var rules: [String: Int] = [:]
        for (index, row) in rows.enumerated() {
            guard let node = row["node"]?.stringValue, let kind = row["kind"]?.stringValue else { continue }
            let path = "data[\(index)]", text = row["text"]?.stringValue
            if (kind == "rule") != (row["parent"] == nil) {
                found.append(contradiction(at: "\(path).parent", kind == "rule" ? "The rule \(node) is part of something else." : "\(node) is no rule and has no parent.",
                                           kind == "rule" ? "Leave its parent out, or refer to the rule." : "Name the part it belongs to."))
            }
            switch kind {
            case "terminal", "reference":
                if text == nil { found.append(contradiction(at: "\(path).text", "The \(kind) \(node) has no text.", "Add it.")) }
                if withParts.contains(node) { found.append(contradiction(at: path, "The \(kind) \(node) has parts.", "Move them to a sequence.")) }
            case "rule":
                guard let text, text.wholeMatch(of: /[A-Za-z_][A-Za-z0-9_-]*/) != nil else {
                    found.append(contradiction(at: "\(path).text", "The rule \(node) has no name that can be referred to.", "Use letters, digits, - and _, and start with a letter."))
                    break
                }
                if let earlier = rules[text] {
                    found.append(SemanticDiagnostic(kind: .duplicateKey, severity: .violation, path: "\(path).text", related: ["data[\(earlier)].text"], message: "There are two rules named \(text).",
                                                    suggestion: "Join them as a choice, or rename one."))
                } else {
                    rules[text] = index
                }
            default:
                if text != nil { found.append(contradiction(at: "\(path).text", "The \(kind) \(node) has a text.", "Give the text to a terminal in it.")) }
            }
            if !["terminal", "reference"].contains(kind), !withParts.contains(node) {
                found.append(contradiction(at: path, "The \(kind) \(node) has no parts.", "Add a part, or remove it."))
            }
        }
        return found
    }

    private static func patterns(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().compactMap { index, row in
            guard let pattern = row["pattern"]?.stringValue, let problem = problem(in: pattern) else { return nil }
            return contradiction(at: "data[\(index)].pattern", problem.0, problem.1)
        }
    }

    /// What keeps a piece of a regular expression from standing on its own.
    private static func problem(in pattern: String) -> (String, String)? {
        let letters = Array(pattern)
        var groups = 0, inClass = false, index = 0
        while index < letters.count {
            switch letters[index] {
            case "\\":
                guard index + 1 < letters.count else { return ("The piece ends with a single \\.", "Write \\\\ for the character itself.") }
                index += 1
                if letters[index].isNumber || letters[index] == "k" { return ("\\\(letters[index]) refers back to a group.", "Write out what is repeated.") }
            case "[" where !inClass: inClass = true
            case "]" where inClass: inClass = false
            case "(" where !inClass:
                groups += 1
                if index + 1 < letters.count, letters[index + 1] == "?" {
                    guard index + 2 < letters.count, letters[index + 2] == ":" else { return ("The piece has a group with a special meaning.", "Use a plain group or (?:…); names belong in `name`.") }
                    index += 2
                }
            case ")" where !inClass:
                groups -= 1
                if groups < 0 { return ("A parenthesis is closed that wasn't opened.", "Remove it, or write \\).") }
            default: break
            }
            index += 1
        }
        if inClass { return ("A bracket stays open.", "Close it, or write \\[.") }
        return groups > 0 ? ("A parenthesis stays open.", "Close it, or write \\(.") : nil
    }

    private static func record(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let kinds = Dictionary(rows.compactMap { row in row["node"]?.stringValue.map { ($0, row["kind"]?.stringValue) } }, uniquingKeysWith: { first, _ in first })
        var keys: [[String]: Int] = [:]
        var found: [SemanticDiagnostic] = []
        for (index, row) in rows.enumerated() {
            guard let node = row["node"]?.stringValue, let kind = row["kind"]?.stringValue else { continue }
            let path = "data[\(index)]", key = row["key"]?.stringValue
            if (kind == "value") != (row["value"] != nil) {
                found.append(contradiction(at: "\(path).value", kind == "value" ? "\(node) has no value." : "The \(kind) \(node) has a value.", kind == "value" ? "Add it; null is a value." : "Give the value a row of its own."))
            }
            guard let parent = row["parent"]?.stringValue else {
                if kind == "value" { found.append(contradiction(at: "\(path).kind", "The whole is a single value.", "Put it into an object or a list.")) }
                if key != nil { found.append(contradiction(at: "\(path).key", "The whole has a key.", "Leave it out.")) }
                continue
            }
            switch kinds[parent] ?? nil {
            case "value": found.append(contradiction(at: "\(path).parent", "\(node) is part of the value \(parent).", "Name an object or a list."))
            case "list": if key != nil { found.append(contradiction(at: "\(path).key", "\(node) has a key in a list.", "Leave it out, or make \(parent) an object.")) }
            case "object":
                guard let key else { found.append(contradiction(at: "\(path).key", "\(node) has no key in the object \(parent).", "Add it, or make \(parent) a list.")); continue }
                if let earlier = keys.updateValue(index, forKey: [parent, key]) {
                    found.append(SemanticDiagnostic(kind: .duplicateKey, severity: .violation, path: "\(path).key", related: ["data[\(earlier)].key"], message: "\(parent) has the key \(key) twice.",
                                                    suggestion: "Rename one, or use a list."))
                }
            default: break
            }
        }
        return found
    }

    // MARK: Architecture

    private static func topology(_ rows: [JSONValue], services: [JSONValue], groups: [JSONValue]) -> [SemanticDiagnostic] {
        let all = groups.compactMap { $0["group"]?.stringValue }
        var found = repeats(services, by: ["service"], at: "context.services") + repeats(groups, by: ["group"], at: "context.groups")
        found += unknownEnds(of: rows, at: "data", names: names(services, "service"), what: "listed in context.services") + loops(rows)
        found += unlisted(services, "group", of: "context.services", in: all, at: "context.groups") + unlisted(groups, "parent", of: "context.groups", in: all, at: "context.groups")
        let above = Dictionary(groups.compactMap { row in row["group"]?.stringValue.map { ($0, row["parent"]?.stringValue.map { [$0] } ?? []) } }, uniquingKeysWith: { first, _ in first })
        let used = names(services, "group").union(names(groups, "parent"))
        for (index, name) in all.enumerated() {
            if reaches(name, along: above) {
                found.append(SemanticDiagnostic(kind: .cycle, severity: .violation, path: "context.groups[\(index)].parent", message: "\(name) is in itself.", suggestion: "Give it another parent, or none."))
            }
            if !used.contains(name) {
                found.append(SemanticDiagnostic(kind: .emptySegment, severity: .violation, path: "context.groups[\(index)]", message: "\(name) has no service.", suggestion: "Add one, or remove the group."))
            }
        }
        return found
    }
}
