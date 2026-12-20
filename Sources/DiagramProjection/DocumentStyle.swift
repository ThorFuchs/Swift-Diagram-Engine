// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Diagrams
import Foundation

/// The DTCG theme of a projection as the document style of Swift-DiagramKit
/// (``DiagramStyle``), so that raw sources (a Mermaid or Graphviz fence) and
/// projected catalogue specimens take on the same theme.
///
/// ``DiagramStyle`` is the resolved form: one family name, sizes in points
/// and plain colors. The mapping takes the resolved ``StyleRoles``:
///
/// | ``DiagramStyle``    | ``StyleRoles`` (role binding)          |
/// |---------------------|----------------------------------------|
/// | `fontFamily`        | `fontFamily` (`label` typography)      |
/// | `fontSize`          | `fontSize`, CSS pixels × 72/96         |
/// | `ink`               | `labelColor`                           |
/// | `background`        | `background`                           |
/// | `lineColor`         | `stroke`                               |
/// | `accent`            | the palette's first color              |
/// | `palette`           | `palette`, at most 16 colors           |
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
        DiagramStyle(roles: try StyleRoles(theme: resolver.resolve(context: theme), bindings: bindings))
    }
}
