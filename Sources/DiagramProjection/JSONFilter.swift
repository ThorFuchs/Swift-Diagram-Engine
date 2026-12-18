// SPDX-License-Identifier: Apache-2.0
import Foundation
import Liquid

/// The `to_json` filter: writes any value as JSON text, so a recipe never
/// quotes or escapes by hand. Swift-Liquid's standard profile follows
/// Shopify's open-source core, which has no JSON filter.
enum JSONFilter {
    static let filter = LiquidFilter("to_json") { value, _, _ in
        .string(encode(value))
    }

    static func encode(_ value: LiquidValue) -> String {
        switch value {
        case .null: "null"
        case .bool(let flag): flag ? "true" : "false"
        case .integer(let number): String(number)
        case .number(let number):
            number.rounded() == number && abs(number) < 1e15 ? String(Int64(number)) : String(describing: number)
        case .string(let text): quote(text)
        case .array(let items): "[" + items.map(encode).joined(separator: ",") + "]"
        case .object(let object):
            "{" + object.entries.map { quote($0.key) + ":" + encode($0.value) }.joined(separator: ",") + "}"
        }
    }

    static func quote(_ text: String) -> String {
        var out = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            case _ where scalar.value < 0x20 || scalar == "\u{2028}" || scalar == "\u{2029}":
                out += String(format: "\\u%04X", scalar.value)
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out + "\""
    }
}
