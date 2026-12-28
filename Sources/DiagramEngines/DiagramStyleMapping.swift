// SPDX-License-Identifier: Apache-2.0
import Diagrams

/// How the adapters turn a request's `DiagramStyle` into engine options.
extension DiagramStyle {
    /// The font family as a CSS list with a generic fallback, such as
    /// `"Source Serif 4", system-ui, sans-serif`.
    var cssFontFamily: String? {
        fontFamily.map { "\"\($0)\", system-ui, sans-serif" }
    }

    /// Only adapters that accept CSS pixels need to convert the point size back.
    var cssFontSize: Double? {
        fontSize.map { $0 / Self.pointsPerCSSPixel }
    }

    /// Whether the style changes nothing but the look, so that an engine keeps its default theme.
    var isEmptyApartFromLook: Bool {
        var style = self
        style.look = .normal
        return style.isEmpty
    }

    /// The font in which the engines set the notebook look, for the PDF: VectorKit doesn't load it by itself.
    var notebookFonts: [String] { look == .notebook ? ["Noteworthy"] : [] }

    /// The background the diagram is drawn on, for mixing tints: the style's,
    /// or white or black for the appearance.
    func paper(for appearance: DiagramAppearance) -> DiagramColor {
        background ?? (appearance == .dark ? DiagramColor(red: 0, green: 0, blue: 0)
                                           : DiagramColor(red: 255, green: 255, blue: 255))
    }

    /// `color` mixed into `base` by `amount` (0 = base, 1 = color), opaque.
    static func mix(_ color: DiagramColor, into base: DiagramColor, amount: Double) -> DiagramColor {
        func channel(_ a: UInt8, _ b: UInt8) -> UInt8 {
            UInt8((Double(b) + (Double(a) - Double(b)) * amount).rounded())
        }
        return DiagramColor(red: channel(color.red, base.red), green: channel(color.green, base.green),
                            blue: channel(color.blue, base.blue))
    }
}
