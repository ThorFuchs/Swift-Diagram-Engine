// SPDX-License-Identifier: Apache-2.0
#if canImport(DiagramKitUI) && canImport(Typography) && canImport(CoreText)
import DiagramKitUI
import Typography

extension SceneFonts {
    /// The fonts of Swift-Fonts, with which charts are measured. A font that isn't there comes from the system.
    ///
    /// ```swift
    /// if let scene = artwork.scene { DiagramSceneView(scene, selection: $selection, fonts: .catalogue) }
    /// ```
    public static let catalogue: SceneFonts = {
        let resolver = try? FaceResolver.bundled()
        return SceneFonts { font, size in
            guard let resolver, let name = font.family, let query = resolver.query(familyNamed: name) else { return nil }
            return try? resolver.nearestFace(query, weight: font.weight, slope: font.isItalic ? .italic : .upright).coreTextFont(size: size)
        }
    }()
}
#endif
