// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Diagrams
import Foundation

/// The DTCG theme of a projection as the document style of Swift-DiagramKit
/// (`DiagramStyle`), so that raw sources (a Mermaid or Graphviz fence) and
/// projected catalogue specimens take on the same theme.
///
/// `DiagramStyle` is the resolved form: one family name, sizes in points
/// and plain colors. The mapping takes the resolved ``StyleRoles``:
///
/// | `DiagramStyle`    | ``StyleRoles`` (role binding)          |
/// |---------------------|----------------------------------------|
/// | `fontFamily`        | `fontFamily` (`label` typography)      |
/// | `fontSize`          | `fontSize`, CSS pixels × 72/96         |
/// | `ink`               | `labelColor`                           |
/// | `background`        | `background`                           |
/// | `lineColor`         | `stroke`                               |
/// | `accent`            | the palette's first color              |
/// | `palette`           | `palette`, at most 16 colors           |
/// | `look`              | `look`; a notebook has no `fontFamily`, so engines take their handwriting |
/// | `parts`: node, edge, group | `nodeFill`, `nodeRadius` and shades of `labelColor` and the accent, only when the theme shapes nodes |
///
/// Recipes keep the original CSS pixels. Convert only the document style,
/// then validate in points. Omit unsupported values without losing other roles.
extension DiagramStyle {
    public init(roles: StyleRoles) {
        let family = roles.fontFamily.trimmingCharacters(in: .whitespaces)
        let points = roles.fontSize * Self.pointsPerCSSPixel
        let validSize = (try? DiagramStyle(fontSize: points).validate()) != nil
        let colors = roles.palette.compactMap(DiagramColor.init(hex:))
        let palette = Array(colors.prefix(Self.paletteSizes.upperBound))
        self.init(
            fontFamily: Self.isValid(family: family) ? family : nil,
            fontSize: validSize ? points : nil,
            ink: DiagramColor(hex: roles.labelColor),
            background: DiagramColor(hex: roles.background),
            lineColor: DiagramColor(hex: roles.stroke),
            accent: colors.first,
            palette: Self.paletteSizes.contains(palette.count) ? palette : []
        )
        if let look = roles.look { self.look = look }
        // Without a font of its own the style leaves the notebook look its handwriting.
        if look == .notebook { fontFamily = nil }
        addNodeParts(roles)
    }

    /// The boxes and lines of a profile that shapes nodes. Without one the engines keep their own.
    ///
    /// Mermaid, PlantUML and Graphviz draw more with the border of a node than its outline: the rows of a table,
    /// stick figures, the lines of a tree. So a profile without borders gets a fine one here, between the fill
    /// and the accent. ``borderlessNodes(_:)`` takes it away for engines that can do without.
    private mutating func addNodeParts(_ roles: StyleRoles) {
        guard let radius = roles.nodeRadius, let width = roles.nodeBorderWidth, let fill = roles.nodeFill.flatMap(DiagramColor.init(hex:)),
              let paper = background, let ink, let accent else { return }
        let hairline = Self.pointsPerCSSPixel
        parts[.node] = DiagramPartStyle(ink: ink, fill: fill, lineColor: width > 0 ? accent : Self.blend(accent, into: fill, 0.5),
                                        lineWidth: width > 0 ? width * Self.pointsPerCSSPixel : hairline,
                                        radius: radius * Self.pointsPerCSSPixel)
        // The theme's line colour is that of grid lines. A connection has to be seen.
        parts[.edge] = DiagramPartStyle(lineColor: Self.blend(ink, into: paper, 0.5))
        parts[.group] = DiagramPartStyle(ink: ink, fill: Self.blend(ink, into: paper, 0.04), lineColor: Self.blend(ink, into: paper, 0.2),
                                         lineWidth: hairline, radius: radius * Self.pointsPerCSSPixel)
    }

    /// The style with the border that `roles` gives to nodes, also none. Groups follow, and
    /// lines are lighter.
    func borderlessNodes(_ roles: StyleRoles) -> DiagramStyle {
        guard roles.nodeBorderWidth == 0 else { return self }
        var style = self
        style.parts[.node]?.lineWidth = 0
        style.parts[.node]?.lineColor = nil
        // Without a border a group is seen by its fill alone, and its name and those of the lines step back.
        if let ink, let paper = background {
            let quiet = Self.blend(ink, into: paper, 0.65)
            style.parts[.group] = DiagramPartStyle(ink: quiet, fill: Self.blend(ink, into: paper, 0.06), lineWidth: 0, radius: parts[.group]?.radius)
            style.parts[.edgeLabel] = DiagramPartStyle(ink: quiet)
            style.parts[.edge]?.lineColor = Self.blend(ink, into: paper, 0.36)
        }
        return style
    }

    private static func blend(_ color: DiagramColor, into ground: DiagramColor, _ amount: Double) -> DiagramColor {
        func channel(_ a: UInt8, _ b: UInt8) -> UInt8 { UInt8((Double(b) + (Double(a) - Double(b)) * amount).rounded()) }
        return DiagramColor(red: channel(color.red, ground.red), green: channel(color.green, ground.green), blue: channel(color.blue, ground.blue))
    }

    private static func isValid(family: String) -> Bool {
        (try? DiagramStyle(fontFamily: family).validate()) != nil
    }
}

extension Projector {
    /// The document style of a theme, for raw sources rendered next to
    /// projected specimens.
    ///
    /// - Parameter theme: DTCG modifier contexts, as in ``ProjectionInput/theme``.
    /// - Throws: ``ProjectionError/missingStyleRole(_:)`` when the theme does
    ///   not define a role.
    public func documentStyle(theme: [String: String] = [:]) throws -> DiagramStyle {
        DiagramStyle(roles: try roles(theme: theme))
    }
}
