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
    /// The corner radius of bars, cells and sectors in CSS pixels; 0 in a profile without shapes.
    public var markRadius: Double
    /// The gap between marks that touch, in CSS pixels.
    public var markGap: Double
    /// How far the upper end of a filled mark moves towards white, from 0 to 1.
    public var markGradient: Double
    /// The corner radius of nodes in CSS pixels. Nil, as the next two, leaves nodes to the engine.
    public var nodeRadius: Double?
    /// The border width of nodes in CSS pixels; 0 draws none.
    public var nodeBorderWidth: Double?
    public var nodeFill: String?
    /// The `DiagramProfile` the roles come from, for engines that draw a profile themselves.
    public internal(set) var profile: String?
    /// Whether lines and areas are exact or drawn as in a notebook; nil for the normal look.
    public internal(set) var look: DiagramLook?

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
        let shape = try bindings.shape(in: theme)
        markRadius = shape.markRadius
        markGap = shape.markGap
        markGradient = shape.markGradient
        nodeRadius = shape.node?.radius
        nodeBorderWidth = shape.node?.borderWidth
        nodeFill = (shape.node?.fill).map(Self.hex)
    }

    /// Roles that were stored before the shape existed decode as a plain profile.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        background = try values.decode(String.self, forKey: .background)
        labelColor = try values.decode(String.self, forKey: .labelColor)
        stroke = try values.decode(String.self, forKey: .stroke)
        strokeWidth = try values.decode(Double.self, forKey: .strokeWidth)
        areaFill = try values.decode(String.self, forKey: .areaFill)
        fontFamily = try values.decode(String.self, forKey: .fontFamily)
        fontSize = try values.decode(Double.self, forKey: .fontSize)
        fontWeight = try values.decode(Int.self, forKey: .fontWeight)
        palette = try values.decode([String].self, forKey: .palette)
        isDark = try values.decode(Bool.self, forKey: .isDark)
        markRadius = try values.decodeIfPresent(Double.self, forKey: .markRadius) ?? 0
        markGap = try values.decodeIfPresent(Double.self, forKey: .markGap) ?? 0
        markGradient = try values.decodeIfPresent(Double.self, forKey: .markGradient) ?? 0
        nodeRadius = try values.decodeIfPresent(Double.self, forKey: .nodeRadius)
        nodeBorderWidth = try values.decodeIfPresent(Double.self, forKey: .nodeBorderWidth)
        nodeFill = try values.decodeIfPresent(String.self, forKey: .nodeFill)
        profile = try values.decodeIfPresent(String.self, forKey: .profile)
        look = try values.decodeIfPresent(DiagramLook.self, forKey: .look)
    }

    /// The font of the notebook look, the handwriting font that macOS and iOS include.
    static let notebookFont = "Noteworthy"

    /// The roles as `language` can draw them. The notebook look brings its handwriting font, and no gradients,
    /// because only plain colours are hatched. Bars of Vega-Lite have no round corners. For a language without that look, these are the normal roles.
    func drawn(in language: DiagramLanguage) -> StyleRoles {
        guard look == .notebook else { return self }
        var roles = self
        guard ThemedSource.drawsNotebook(language) else {
            roles.look = nil
            return roles
        }
        roles.fontFamily = Self.notebookFont
        roles.markGradient = 0
        // Their gap is a line in the colour of the background, which would take the place of the drawn outline.
        if [.vegaLite, .echarts].contains(language) { roles.markGap = 0 }
        // Vega-Lite rounds bars by clipping them, which cuts off the drawn outline as well.
        if language == .vegaLite { roles.markRadius = 0 }
        return roles
    }

    /// The roles as a recipe reads them, with values made from them. `gridColor` and `fontStack` are for
    /// engines whose source wins over the document style. They are what the
    /// adapters fill in themselves when a source leaves them out. `separator` is the
    /// width of the lines between cells and sectors: the gap, or a stroke where there is none. `gathered` is the
    /// grey of a member that stands for several small ones.
    func recipeValue() throws -> JSONValue {
        guard case .object(var roles) = try JSONValue(data: JSONEncoder().encode(self)) else {
            throw ProjectionError.missingStyleRole("style")
        }
        roles["gridColor"] = .string(gridColor)
        roles["fontStack"] = .string("\"\(fontFamily)\", system-ui, sans-serif")
        roles["gathered"] = .string(gathered)
        roles["separator"] = .number(markGap > 0 ? markGap : strokeWidth)
        return .object(roles)
    }

    /// Faint grid lines: 35 % of ``stroke`` on the background.
    var gridColor: String {
        guard let line = DiagramColor(hex: stroke), let paper = DiagramColor(hex: background) else { return stroke }
        func channel(_ a: UInt8, _ b: UInt8) -> UInt8 { UInt8((Double(b) + (Double(a) - Double(b)) * 0.35).rounded()) }
        return DiagramColor(red: channel(line.red, paper.red), green: channel(line.green, paper.green),
                            blue: channel(line.blue, paper.blue)).hex
    }

    /// The palest step from the background to ``labelColor`` that a mark can have, with a contrast of 3.
    var gathered: String {
        guard let paper = Self.mix(background, background, 0) else { return labelColor }
        let ground = Self.luminance(paper)
        for step in 1..<20 {
            guard let color = Self.mix(background, labelColor, Double(step) / 20) else { return labelColor }
            let light = Self.luminance(color)
            if (max(light, ground) + 0.05) / (min(light, ground) + 0.05) >= 3 { return Self.hex(color) }
        }
        return labelColor
    }

    /// The colour of the member at `place`. After the last palette colour, the next round is mixed with the text colour.
    func color(at place: Int) -> String {
        let color = palette[place % palette.count], round = place / palette.count
        guard round > 0 else { return color }
        return Self.mix(color, labelColor, min(0.4 * Double(round), 0.8)).map(Self.hex) ?? color
    }

    /// The colour of `inks` with the highest contrast to the colour that is `share` of the way from one end of `ramp` to the other.
    static func mostReadable(_ inks: [String], on ramp: (String, String), at share: Double) -> String {
        // The first of equal ones.
        inks.dropFirst().reduce(inks[0]) { contrast($1, on: ramp, at: share) > contrast($0, on: ramp, at: share) ? $1 : $0 }
    }

    /// WCAG contrast of `ink` to that colour; 0 where a colour can't be read.
    static func contrast(_ ink: String, on ramp: (String, String), at share: Double) -> Double {
        guard let ground = mix(ramp.0, ramp.1, share).map(luminance), let light = mix(ink, ink, 0).map(luminance) else { return 0 }
        return (max(light, ground) + 0.05) / (min(light, ground) + 0.05)
    }

    private static func mix(_ first: String, _ second: String, _ share: Double) -> RGBColor? {
        guard let from = ColorFilter.components(first), let to = ColorFilter.components(second) else { return nil }
        let parts = zip(from, to).map { $0 + ($1 - $0) * share }
        return RGBColor(red: parts[0], green: parts[1], blue: parts[2])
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
