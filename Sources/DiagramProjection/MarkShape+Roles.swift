// SPDX-License-Identifier: Apache-2.0
import Diagrams

extension MarkShaping {
    /// The source in the shape of the theme, or nil when nothing changes.
    static func source(_ source: String, language: DiagramLanguage, roles: StyleRoles) -> String? {
        Self.source(source, language: language, shape: MarkShape(
            radius: roles.markRadius, gap: roles.markGap, lift: roles.markGradient,
            palette: roles.palette, background: roles.background))
    }
}
