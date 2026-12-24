// SPDX-License-Identifier: Apache-2.0

/// The rules of the drawings about typefaces. They mirror what
/// Swift-Typography-Graphics refuses beyond its schemas; what only the font
/// file knows, such as its axes, stays with the engine. A value the schemas
/// already reject is skipped here, so nothing is reported twice.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func typographyFindings(_ id: String, data: JSONValue, parameters: JSONValue?) -> [SemanticDiagnostic]? {
        let prefix = "typography."
        guard id.hasPrefix(prefix) else { return nil }
        switch String(id.dropFirst(prefix.count)) {
        case "identity.font-card", "comparison.family-grid":
            return words(data["sample"], at: "data.sample", bytes: 512) + codes(data)
        case "identity.alphabet", "identity.numerals", "geometry.outline-points", "geometry.proportions", "geometry.spacing":
            return codes(data)
        case "identity.pangram", "comparison.face-grid", "comparison.superfamily":
            return words(data["sample"], at: "data.sample", bytes: 512)
        case "comparison.waterfall":
            return words(data["sample"], at: "data.sample", bytes: 512) + growing(data["sizes"]?.arrayValue ?? [])
        case "comparison.type-scale":
            return typeRoles(data["roles"]?.arrayValue ?? [])
        case "geometry.kerning-pairs", "shaping.ligatures", "shaping.diacritics":
            return samples(data["samples"]?.arrayValue ?? [], for: id)
        case "repertoire.unicode-block":
            return blockPage(data["block"]?.stringValue, parameters)
        case "repertoire.emoji-atlas":
            guard let sha = data["font"]?["sha256"]?.stringValue, sha != openMoji else { return [] }
            return [contradiction(at: "data.font.sha256", "This is not the file of OpenMoji Color 17.", "Give the face \(openMoji).")]
        // What these need, the font file decides.
        case "repertoire.coverage-matrix", "repertoire.glyph-grid", "geometry.glyph-anatomy":
            return []
        case "shaping.numeral-styles":
            let found = words(data["sample"], at: "data.sample", bytes: 96)
            guard let text = resolved(data["sample"])?.text, !text.unicodeScalars.contains(where: { ("0"..."9").contains($0) }) else { return found }
            return found + [contradiction(at: "data.sample", "The words have no figure.", "Add one from 0 to 9.")]
        case "shaping.feature-proof":
            return words(data["sample"], at: "data.sample", bytes: 96) + trials(data["trials"]?.arrayValue ?? [])
        case "variation.axis-strip", "variation.axis-matrix":
            return words(data["sample"], at: "data.sample", bytes: 96) + axes(data)
        case "variation.named-instances":
            return words(data["sample"], at: "data.sample", bytes: 96)
        default:
            return nil
        }
    }

    /// The one emoji face whose list the engine knows.
    private static let openMoji = "8376fee074649ece235faba0d157d851f3d93632f0540ad1165feba1aba9ba37"

    /// The preset words of the engine, with their language and script.
    private static let presets: [String: (text: String, language: String, script: String)] = [
        "sample.pangram.en": ("The quick brown fox jumps over the lazy dog.", "en", "Latn"),
        "sample.pangram.de": ("Victor jagt zwölf Boxkämpfer quer über den großen Sylter Deich.", "de", "Latn"),
        "sample.mixed-case": ("Aa Bb Gg Qq Rr", "en", "Latn"),
        "sample.confusables": ("Il1 O0 S5 B8", "en", "Latn"),
        "sample.financial": ("€ 12.345,67 · $ 890.50", "en", "Latn"),
        "sample.greek": ("ΑΒΓΔΩ αβγδω", "el", "Grek"),
        "sample.math-inline": ("± × ÷ ≠ ≤ ≥ ∞ ≈", "en", "Latn"),
        "sample.kerning": ("AV WA To Ta Yo", "en", "Latn"),
    ]

    private static func resolved(_ sample: JSONValue?) -> (text: String, language: String, script: String)? {
        guard let kind = sample?["kind"]?.stringValue, let value = sample?["value"]?.stringValue,
              let base = kind == "preset" ? presets[value] : (value, "en", "Latn") else { return nil }
        return (base.text, sample?["language"]?.stringValue ?? base.language, sample?["script"]?.stringValue ?? base.script)
    }

    /// Characters the engine sets from left to right.
    private static let settable: [ClosedRange<UInt32>] = [
        0x20...0x7E, 0xA0...0x24F, 0x300...0x3FF, 0x1E00...0x1FFF, 0x2010...0x2027, 0x2030...0x205E,
        0x2070...0x209F, 0x20A0...0x20CF, 0x2100...0x22FF, 0x2500...0x25FF,
    ]

    private static func words(_ sample: JSONValue?, at path: String, bytes: Int) -> [SemanticDiagnostic] {
        guard let text = resolved(sample)?.text else { return [] }
        var found: [SemanticDiagnostic] = []
        if text.utf8.count > bytes {
            found.append(contradiction(at: "\(path).value", "The words take \(text.utf8.count) bytes.", "Shorten them to \(bytes)."))
        }
        if let other = text.unicodeScalars.first(where: { scalar in
            scalar.properties.generalCategory == .format || !settable.contains { $0.contains(scalar.value) }
        }) {
            found.append(contradiction(at: "\(path).value", "\(code(other.value)) can't be set.", "Use Latin or Greek characters, numbers and signs."))
        }
        return found
    }

    private static func code(_ value: UInt32) -> String {
        let hex = String(value, radix: 16, uppercase: true)
        return "U+" + String(repeating: "0", count: max(0, 4 - hex.count)) + hex
    }

    private static func codes(_ data: JSONValue) -> [SemanticDiagnostic] {
        var listed = (data["scalars"]?.arrayValue ?? []).enumerated().map { ("data.scalars[\($0)]", $1.stringValue) }
        if let glyph = data["glyph"]?.stringValue { listed.append(("data.glyph", glyph)) }
        return listed.compactMap { path, text in
            guard let text, text.hasPrefix("U+"), let value = UInt32(text.dropFirst(2), radix: 16) else { return nil }
            guard Unicode.Scalar(value) != nil else {
                return contradiction(at: path, "\(text) names no character.", "Give the code point of a character, such as U+0041.")
            }
            return code(value) == text ? nil : contradiction(at: path, "\(text) is not the short way to write it.", "Write \(code(value)).")
        }
    }

    private static func growing(_ sizes: [JSONValue]) -> [SemanticDiagnostic] {
        sizes.indices.dropFirst().compactMap { index in
            guard let size = sizes[index].numberValue, let before = sizes[index - 1].numberValue, size <= before else { return nil }
            return contradiction(at: "data.sizes[\(index)]", related: ["data.sizes[\(index - 1)]"],
                                 "\(format(size)) follows \(format(before)).", "List the sizes from small to large.")
        }
    }

    private static func typeRoles(_ roles: [JSONValue]) -> [SemanticDiagnostic] {
        repeats(roles, by: ["role"], at: "data.roles") + roles.enumerated().flatMap { index, role -> [SemanticDiagnostic] in
            let path = "data.roles[\(index)]"
            var found = words(role["sample"], at: "\(path).sample", bytes: 512)
            if let size = role["size"]?.numberValue, let line = role["lineHeight"]?.numberValue, line < size {
                found.append(contradiction(at: "\(path).lineHeight", related: ["\(path).size"],
                                           "Lines of \(format(line)) are lower than letters of \(format(size)).", "Give the lines at least \(format(size))."))
            }
            return found
        }
    }

    private static func samples(_ samples: [JSONValue], for id: String) -> [SemanticDiagnostic] {
        var first: [[String]: Int] = [:], found: [SemanticDiagnostic] = []
        for (index, sample) in samples.enumerated() {
            let path = "data.samples[\(index)]"
            found += words(sample, at: path, bytes: 96)
            guard let (text, language, script) = resolved(sample) else { continue }
            // Compared by scalars: a letter with its mark is not the composed letter.
            let key = [text.unicodeScalars.map { code($0.value) }.joined(separator: " "), language, script]
            if let earlier = first[key] {
                found.append(SemanticDiagnostic(kind: .duplicateKey, severity: .violation, path: path, related: ["data.samples[\(earlier)]"],
                                                message: "The words \(text) occur twice.", suggestion: "Remove one."))
            } else {
                first[key] = index
            }
            let categories = text.unicodeScalars.map(\.properties.generalCategory)
            let marks: Set<Unicode.GeneralCategory> = [.nonspacingMark, .spacingMark, .enclosingMark]
            if id.hasSuffix("kerning-pairs"), categories.count != 2 || categories.contains(where: { marks.contains($0) || $0 == .spaceSeparator }) {
                found.append(contradiction(at: "\(path).value", "\(text) is not a pair of characters.", "Give two characters, without a space or a combining mark."))
            }
            if id.hasSuffix("diacritics"), !categories.contains(where: marks.contains) {
                found.append(contradiction(at: "\(path).value", "\(text) has no combining mark.", "Write the mark after its letter, such as e and U+0301."))
            }
        }
        return found
    }

    /// How many rows of 16 characters each block has.
    /// The schema lists the same blocks.
    private static let blockRows: [String: Int] = [
        "basic-latin": 8, "latin-1-supplement": 8, "latin-extended-a": 8, "latin-extended-b": 13, "combining-diacritical-marks": 7,
        "greek-and-coptic": 9, "latin-extended-additional": 16, "greek-extended": 16, "general-punctuation": 7,
        "superscripts-and-subscripts": 3, "currency-symbols": 3, "letterlike-symbols": 5, "number-forms": 4, "arrows": 7,
        "mathematical-operators": 16, "miscellaneous-technical": 16, "box-drawing": 8, "block-elements": 2, "geometric-shapes": 6,
        "miscellaneous-symbols": 16, "dingbats": 12, "supplemental-arrows-a": 1, "supplemental-mathematical-operators": 16,
        "geometric-shapes-extended": 8,
    ]

    private static func blockPage(_ block: String?, _ parameters: JSONValue?) -> [SemanticDiagnostic] {
        guard let block, let rows = blockRows[block] else { return [] }
        let page = parameters?["page"]?.numberValue ?? 1, each = parameters?["rowsPerPage"]?.numberValue ?? 8
        guard each >= 1, (page - 1) * each >= Double(rows) else { return [] }
        let pages = (Double(rows) / each).rounded(.up)
        return [contradiction(at: "parameters.page", related: ["data.block"], "\(block) has \(format(pages)) \(pages == 1 ? "page" : "pages").", "Choose a page up to \(format(pages)).")]
    }

    private static func trials(_ trials: [JSONValue]) -> [SemanticDiagnostic] {
        var first: [[String]: Int] = [:], found = repeats(trials, by: ["label"], at: "data.trials")
        for (index, trial) in trials.enumerated() {
            let path = "data.trials[\(index)]", features = trial["features"]?.arrayValue ?? []
            found += repeats(features, by: ["tag"], at: "\(path).features")
            let key = features.map { "\($0["tag"]?.stringValue ?? "")=\($0["value"]?.numberValue.map(format) ?? "")" }.sorted()
            if let earlier = first[key] {
                found.append(contradiction(at: "\(path).features", related: ["data.trials[\(earlier)].features"],
                                           "Two settings have the same features.", "Change one, or remove it."))
            } else {
                first[key] = index
            }
        }
        return found
    }

    private static func axes(_ data: JSONValue) -> [SemanticDiagnostic] {
        var first: [String: String] = [:], found: [SemanticDiagnostic] = []
        let fixed = (data["fixed"]?.arrayValue ?? []).enumerated().map { ("data.fixed[\($0)]", $1) }
        for (path, axis) in [("data.x", data["x"]), ("data.y", data["y"])].compactMap({ path, axis in axis.map { (path, $0) } }) + fixed {
            if let tag = axis["tag"]?.stringValue {
                if let earlier = first[tag] {
                    found.append(contradiction(at: "\(path).tag", related: ["\(earlier).tag"], "The axis \(tag) is named twice.", "Name every axis once."))
                } else {
                    first[tag] = path
                }
            }
            let values = (axis["values"]?.arrayValue ?? []).enumerated().map { ("\(path).values[\($0)]", $1.numberValue) } + [("\(path).value", axis["value"]?.numberValue)]
            for (place, value) in values {
                guard let value, Double(Float(value)) != value else { continue }
                found.append(contradiction(at: place, "\(format(value)) is not exact in the 32 bits of a font.", "Choose a near value, such as \(format((value * 8).rounded() / 8))."))
            }
        }
        return found
    }
}
