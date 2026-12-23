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

/// The `srgb` filter: `#1F5287` as a colour value with its space and three
/// components from 0 to 1, for engines that take no hex text. Anything else
/// becomes null, which such an engine reports.
enum ColorFilter {
    static let filter = LiquidFilter("srgb") { value, _, _ in
        guard case .string(let text) = value, let color = components(text) else { return .null }
        // Sorted, so that equal rows give equal sources.
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try LiquidValue(parsing: encoder.encode(Value(space: "srgb", components: color)))
    }

    private struct Value: Encodable {
        var space: String
        var components: [Double]
    }

    static func components(_ hex: String) -> [Double]? {
        guard hex.utf8.count == 7, hex.hasPrefix("#"), let number = UInt32(hex.dropFirst(), radix: 16) else { return nil }
        return [16, 8, 0].map { Double((number >> $0) & 0xFF) / 255 }
    }
}
