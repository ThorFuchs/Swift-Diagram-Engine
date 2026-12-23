// SPDX-License-Identifier: Apache-2.0
import ColorKit
import DiagramCatalog
import Diagrams
import Foundation

/// The resolved style a recipe sees as `style`: the shared roles of
/// `StyleBindings` turned into plain values an engine understands.
public struct StyleRoles: Hashable, Sendable, Codable {
    /// `#RRGGBB`, or `#RRGGBBAA` when not opaque.
    public var background: String
    public var labelColor: String
    public var stroke: String
    /// Stroke width in CSS pixels.
    public var strokeWidth: Double
    public var areaFill: String
    public var fontFamily: String
    /// Label size in CSS pixels.
    public var fontSize: Double
    public var fontWeight: Int
    /// The categorical palette in order.
    public var palette: [String]
    /// Whether the background is dark, so the engine's own chrome should be too.
    public var isDark: Bool

    /// Reads every role from `theme`. A role that the theme does not define
    /// throws, so a recipe never sees a silent fallback.
    public init(theme: Theme, bindings: StyleBindings) throws {
        func token(_ role: String) throws -> TokenValue {
            guard let path = bindings.roleBindings[role], let value = theme[path] else {
                throw ProjectionError.missingStyleRole(role)
            }
            return value
        }
        func color(_ role: String) throws -> RGBColor {
            guard case .color(let value) = try token(role) else { throw ProjectionError.missingStyleRole(role) }
            return value
        }
        guard case .dimension(let width) = try token("strokeWidth"),
              case .typography(let label) = try token("label") else {
            throw ProjectionError.missingStyleRole("strokeWidth or label")
        }
        let backgroundColor = try color("background")
        background = Self.hex(backgroundColor)
        labelColor = Self.hex(try color("labelColor"))
        stroke = Self.hex(try color("stroke"))
        strokeWidth = width
        areaFill = Self.hex(try color("areaFill"))
        fontFamily = label.fontFamily
        fontSize = label.fontSize
        fontWeight = label.fontWeight
        palette = bindings.categoricalPalette(in: theme).map(Self.hex)
        isDark = Self.luminance(backgroundColor) < 0.5
    }

    /// The roles as a recipe reads them, with two values made from them for
    /// engines whose source wins over the document style. They are what the
    /// adapters fill in themselves when a source leaves them out.
    func recipeValue() throws -> JSONValue {
        guard case .object(var roles) = try JSONValue(data: JSONEncoder().encode(self)) else {
            throw ProjectionError.missingStyleRole("style")
        }
        roles["gridColor"] = .string(gridColor)
        roles["fontStack"] = .string("\"\(fontFamily)\", system-ui, sans-serif")
        return .object(roles)
    }

    /// Faint grid lines: 35 % of ``stroke`` on the background.
    var gridColor: String {
        guard let line = DiagramColor(hex: stroke), let paper = DiagramColor(hex: background) else { return stroke }
        func channel(_ a: UInt8, _ b: UInt8) -> UInt8 { UInt8((Double(b) + (Double(a) - Double(b)) * 0.35).rounded()) }
        return DiagramColor(red: channel(line.red, paper.red), green: channel(line.green, paper.green),
                            blue: channel(line.blue, paper.blue)).hex
    }

    static func hex(_ color: RGBColor) -> String {
        var channels = [color.red, color.green, color.blue]
        if color.alpha < 1 { channels.append(color.alpha) }
        return "#" + channels.map { String(format: "%02X", Int((min(max($0, 0), 1) * 255).rounded())) }.joined()
    }

    /// WCAG relative luminance of an sRGB colour.
    static func luminance(_ color: RGBColor) -> Double {
        func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 * linear(color.blue)
    }
}
