// SPDX-License-Identifier: Apache-2.0
import ColorKit
import DiagramCatalog
import Diagrams

/// A diagram in the style of the text around it. Recipes write colours, font and sizes into the source, where they
/// win over the style of the request. So the style has to reach the roles before a recipe reads them. Recipes calculate
/// with opaque colours; the request keeps the transparency.
extension StyleRoles {
    /// The roles with everything that `style` sets. They no longer belong to a profile, because an engine that
    /// draws a profile by its name would leave the style out.
    func taking(_ style: DiagramStyle) -> StyleRoles {
        var roles = self
        roles.profile = nil
        if let ink = style.ink { roles.labelColor = ink.opaqueHex }
        if let paper = style.background {
            roles.background = paper.opaqueHex
            // The lightness decides, as for the background of a theme.
            if let parts = ColorFilter.components(paper.opaqueHex) {
                roles.isDark = Self.luminance(RGBColor(red: parts[0], green: parts[1], blue: parts[2])) < 0.5
            }
        }
        if let line = style.lineColor { roles.stroke = line.opaqueHex }
        if let family = style.fontFamily { roles.fontFamily = family }
        if let size = style.fontSize { roles.fontSize = size / DiagramStyle.pointsPerCSSPixel }
        if !style.palette.isEmpty {
            roles.palette = style.palette.map(\.opaqueHex)
        } else if let accent = style.accent, !roles.palette.isEmpty {
            roles.palette[0] = accent.opaqueHex
        }
        roles.markRadius = style.marks.radius ?? roles.markRadius
        roles.markGap = style.marks.gap ?? roles.markGap
        roles.markGradient = style.marks.lift ?? roles.markGradient
        if let node = style.parts[.node] {
            if let fill = node.fill { roles.nodeFill = fill.opaqueHex }
            if let radius = node.radius { roles.nodeRadius = radius / DiagramStyle.pointsPerCSSPixel }
            if let width = node.lineWidth { roles.nodeBorderWidth = width / DiagramStyle.pointsPerCSSPixel }
        }
        if style.look != .normal { roles.look = style.look }
        return roles
    }
}

extension DiagramStyle {
    /// This style, with the values of `other` where it sets none. The shape of marks comes from `roles`, which
    /// have it from this style or from the theme.
    func completed(by other: DiagramStyle, roles: StyleRoles) -> DiagramStyle {
        var style = self
        style.look = other.look
        // The handwriting of the notebook look belongs to its engine.
        style.fontFamily = other.look == .notebook ? nil : fontFamily ?? other.fontFamily
        style.fontSize = fontSize ?? other.fontSize
        style.ink = ink ?? other.ink
        style.background = background ?? other.background
        style.lineColor = lineColor ?? other.lineColor
        style.accent = accent ?? other.accent
        if palette.isEmpty { style.palette = other.palette }
        for (part, value) in other.parts {
            var own = parts[part] ?? DiagramPartStyle()
            own.ink = own.ink ?? value.ink
            // A gradient or pattern of its own is a fill too.
            if own.fillStyle == nil { own.fill = own.fill ?? value.fill }
            own.lineColor = own.lineColor ?? value.lineColor
            own.lineWidth = own.lineWidth ?? value.lineWidth
            own.radius = own.radius ?? value.radius
            style.parts[part] = own
        }
        style.marks.radius = roles.markRadius
        style.marks.gap = roles.markGap
        style.marks.lift = roles.markGradient
        return style
    }
}
