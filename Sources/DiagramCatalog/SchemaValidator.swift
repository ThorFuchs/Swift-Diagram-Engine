// SPDX-License-Identifier: Apache-2.0
import Foundation

public struct SchemaViolation: Hashable, Sendable, CustomStringConvertible {
    /// JSON-pointer-like location, e.g. `data[3].value`.
    public var path: String
    public var message: String

    public var description: String { "\(path): \(message)" }
}

/// Validates the JSON Schema subset the catalogue uses: `type`,
/// `properties`, `required`, `additionalProperties`, `items`, `prefixItems`,
/// `minItems`, `maxItems`, `uniqueItems`, `minimum`, `maximum`,
/// `exclusiveMinimum`, `exclusiveMaximum`, `minLength`, `maxLength`,
/// `pattern`, `const`, `enum`, `oneOf` and `anyOf`. `format`, `default` and
/// `description` are annotations only.
/// Unknown keywords are ignored, as JSON Schema prescribes.
public enum SchemaValidator {
    public static func validate(_ value: JSONValue, against schema: JSONValue, at path: String = "$") -> [SchemaViolation] {
        var violations: [SchemaViolation] = []
        check(value, schema, path, &violations)
        return violations
    }

    private static func check(_ value: JSONValue, _ schema: JSONValue, _ path: String, _ out: inout [SchemaViolation]) {
        if case .bool(let allowed) = schema {
            if !allowed { out.append(.init(path: path, message: "no value allowed")) }
            return
        }
        guard case .object(let s) = schema else { return }

        func fail(_ message: String) { out.append(.init(path: path, message: message)) }

        if let type = s["type"] {
            let names = type.arrayValue?.compactMap(\.stringValue) ?? [type.stringValue].compactMap { $0 }
            if !names.contains(where: { matches(value, type: $0) }) {
                fail("expected \(names.joined(separator: " or ")), got \(typeName(value))")
                return
            }
        }
        if let constant = s["const"], !equal(constant, value) {
            fail("must equal \(render(constant))")
        }
        if let options = s["enum"]?.arrayValue, !options.contains(where: { equal($0, value) }) {
            fail("must be one of \(options.map(render).joined(separator: ", "))")
        }
        if let branches = s["oneOf"]?.arrayValue {
            let passing = branches.filter { validate(value, against: $0, at: path).isEmpty }.count
            if passing != 1 { fail("must match exactly one oneOf branch, matched \(passing)") }
        }
        if let branches = s["anyOf"]?.arrayValue,
           !branches.contains(where: { validate(value, against: $0, at: path).isEmpty }) {
            fail("must match at least one anyOf branch")
        }

        switch value {
        case .number(let number):
            if let minimum = s["minimum"]?.numberValue, number < minimum { fail("must be ≥ \(format(minimum))") }
            if let maximum = s["maximum"]?.numberValue, number > maximum { fail("must be ≤ \(format(maximum))") }
            if let minimum = s["exclusiveMinimum"]?.numberValue, number <= minimum { fail("must be > \(format(minimum))") }
            if let maximum = s["exclusiveMaximum"]?.numberValue, number >= maximum { fail("must be < \(format(maximum))") }
        case .string(let string):
            if let minLength = s["minLength"]?.numberValue, Double(string.count) < minLength {
                fail("must have at least \(format(minLength)) characters")
            }
            if let maxLength = s["maxLength"]?.numberValue, Double(string.count) > maxLength {
                fail("must have at most \(format(maxLength)) characters")
            }
            if let pattern = s["pattern"]?.stringValue {
                // ECMA-262 semantics as JSON Schema prescribes: a match anywhere, unless the pattern anchors itself.
                if let expression = try? NSRegularExpression(pattern: pattern) {
                    let range = NSRange(string.startIndex..., in: string)
                    if expression.firstMatch(in: string, range: range) == nil { fail("must match pattern \(pattern)") }
                } else {
                    fail("schema pattern \(pattern) is not a valid regular expression")
                }
            }
        case .array(let items):
            if let minItems = s["minItems"]?.numberValue, Double(items.count) < minItems { fail("must have at least \(format(minItems)) items") }
            if let maxItems = s["maxItems"]?.numberValue, Double(items.count) > maxItems { fail("must have at most \(format(maxItems)) items") }
            if s["uniqueItems"]?.boolValue == true, Set(items.map(canonical)).count != items.count { fail("items must be unique") }
            let prefix = s["prefixItems"]?.arrayValue ?? []
            for (index, item) in items.enumerated() {
                let itemPath = "\(path)[\(index)]"
                if index < prefix.count {
                    check(item, prefix[index], itemPath, &out)
                } else if let itemSchema = s["items"] {
                    check(item, itemSchema, itemPath, &out)
                }
            }
        case .object(let members):
            let properties = s["properties"]?.objectValue ?? [:]
            for name in s["required"]?.arrayValue?.compactMap(\.stringValue) ?? [] where members[name] == nil {
                fail("missing required property \(name)")
            }
            for (name, member) in members.sorted(by: { $0.key < $1.key }) {
                let memberPath = "\(path).\(name)"
                if let propertySchema = properties[name] {
                    check(member, propertySchema, memberPath, &out)
                } else if let additional = s["additionalProperties"] {
                    if additional == .bool(false) {
                        out.append(.init(path: memberPath, message: "property not allowed"))
                    } else {
                        check(member, additional, memberPath, &out)
                    }
                }
            }
        default:
            break
        }
    }

    private static func matches(_ value: JSONValue, type: String) -> Bool {
        switch (type, value) {
        case ("null", .null), ("boolean", .bool), ("number", .number), ("string", .string),
             ("array", .array), ("object", .object):
            return true
        case ("integer", .number(let number)):
            return number.isFinite && number.rounded() == number
        default:
            return false
        }
    }

    private static func typeName(_ value: JSONValue) -> String {
        switch value {
        case .null: return "null"
        case .bool: return "boolean"
        case .number: return "number"
        case .string: return "string"
        case .array: return "array"
        case .object: return "object"
        }
    }

    /// JSON equality: numbers compare by value, objects ignore key order.
    private static func equal(_ a: JSONValue, _ b: JSONValue) -> Bool { a == b }

    private static func canonical(_ value: JSONValue) -> String { render(value) }

    private static func render(_ value: JSONValue) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(value) else { return "?" }
        return String(decoding: data, as: UTF8.self)
    }

    private static func format(_ number: Double) -> String {
        number.rounded() == number && abs(number) < 1e15 ? String(Int64(number)) : String(number)
    }
}
