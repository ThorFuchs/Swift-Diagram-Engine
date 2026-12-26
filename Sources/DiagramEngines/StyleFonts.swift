// SPDX-License-Identifier: Apache-2.0
#if canImport(VectorKit)
import CoreText
import Diagrams
import Foundation
import Synchronization
import VectorKit

/// The fonts of document styles for PDFs. VectorKit loads the system font and a few common families by itself, so a
/// PDF would fall back to the system font for any other family that the SVG names.
enum StyleFonts {
    /// Few documents use more than one or two fonts, so a few sets stay loaded.
    private static let loaded = Mutex<[[String]: VectorFontSet]>([:])

    /// A renderer with the fonts of `style` and `more`, or nil when the default one has them or none is installed.
    static func renderer(for style: DiagramStyle?, more: [String] = []) -> VectorRenderer? {
        let named = [style?.fontFamily] + (style.map { $0.parts.values.map(\.fontFamily) } ?? [])
        let families = Set(named.compactMap(\.self) + more).subtracting(VectorFontSet.commonFamilies).filter(isInstalled).sorted()
        guard !families.isEmpty else { return nil }
        return loaded.withLock { sets in
            if let set = sets[families] { return VectorRenderer(fonts: set) }
            if sets.count >= 4 { sets.removeAll() }
            let set = VectorFontSet.coreText(families: VectorFontSet.commonFamilies + families)
            sets[families] = set
            return VectorRenderer(fonts: set)
        }
    }

    /// Whether the system has the family, or the app has registered it.
    private static func isInstalled(_ family: String) -> Bool {
        let descriptor = CTFontDescriptorCreateWithAttributes([kCTFontFamilyNameAttribute: family] as CFDictionary)
        return CTFontDescriptorCreateMatchingFontDescriptor(descriptor, [kCTFontFamilyNameAttribute] as NSSet) != nil
    }
}
#endif
