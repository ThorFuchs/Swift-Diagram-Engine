// SPDX-License-Identifier: Apache-2.0
import Testing
@testable import DiagramCatalog

/// What the schemas can't say about drawings of typefaces.
@Suite struct TypographyRulesTests {
    typealias Kind = SemanticDiagnostic.Kind
    let catalog: Catalog

    init() throws {
        catalog = try bundled.get()
    }

    static func say(_ text: String) -> String { #"{"kind":"text","value":"\#(text)"}"# }
    static let face = #""font":{"ref":"f","sha256":"0000000000000000000000000000000000000000000000000000000000000000","faceIndex":0}"#

    /// A type, its data without the face, its parameters, and the paths of the findings.
    static let cases: [(String, String, String?, [String])] = [
        ("identity.pangram", #""sample":\#(say("你好"))"#, nil, ["data.sample.value"]),
        ("identity.alphabet", #""scalars":["U+0041","U+00041","U+D800"]"#, nil, ["data.scalars[1]", "data.scalars[2]"]),
        ("geometry.outline-points", #""glyph":"U+D800""#, nil, ["data.glyph"]),
        ("comparison.waterfall", #""sizes":[16,24,20,20]"#, nil, ["data.sizes[2]", "data.sizes[3]"]),
        ("comparison.type-scale", #""roles":[{"role":"a","size":20,"lineHeight":18,"sample":\#(say("x"))},{"role":"a","size":20,"lineHeight":20,"sample":\#(say("x"))}]"#, nil,
         ["data.roles[1]", "data.roles[0].lineHeight"]),
        ("geometry.kerning-pairs", #""samples":[\#(say("AV")),\#(say("AVA")),\#(say("A ")),{"kind":"text","value":"AV","language":"en"}]"#, nil,
         ["data.samples[1].value", "data.samples[2].value", "data.samples[3]"]),
        ("shaping.diacritics", #""samples":[\#(say("e\u{301}")),\#(say("\u{E9}"))]"#, nil, ["data.samples[1].value"]),
        ("shaping.ligatures", #""samples":[\#(say(String(repeating: "f", count: 97)))]"#, nil, ["data.samples[0].value"]),
        ("shaping.numeral-styles", #""sample":{"kind":"preset","value":"sample.greek"}"#, nil, ["data.sample"]),
        ("shaping.numeral-styles", #""sample":{"kind":"preset","value":"sample.financial"}"#, nil, []),
        ("shaping.feature-proof", #""sample":\#(say("a")),"trials":[{"label":"a","features":[{"tag":"liga","value":1},{"tag":"smcp","value":1}]},{"label":"b","features":[{"tag":"smcp","value":1},{"tag":"liga","value":1}]},{"label":"b","features":[{"tag":"liga","value":0},{"tag":"liga","value":1}]}]"#, nil,
         ["data.trials[2]", "data.trials[1].features", "data.trials[2].features[1]"]),
        ("variation.axis-strip", #""sample":\#(say("a")),"x":{"tag":"wght","values":[300,300.1]},"fixed":[{"tag":"wght","value":400}]"#, nil, ["data.x.values[1]", "data.fixed[0].tag"]),
        ("variation.axis-matrix", #""sample":\#(say("a")),"x":{"tag":"wght","values":[300,400]},"y":{"tag":"wght","values":[300,400]}"#, nil, ["data.y.tag"]),
        ("repertoire.unicode-block", #""block":"greek-and-coptic""#, #"{"page":3}"#, ["parameters.page"]),
        ("repertoire.unicode-block", #""block":"greek-and-coptic""#, #"{"page":9,"rowsPerPage":1}"#, []),
        ("repertoire.emoji-atlas", #""emojiGroup":"flags""#, nil, ["data.font.sha256"]),
    ]

    @Test(arguments: cases)
    func theRulesFindWhatTheSchemasMiss(id: String, data: String, parameters: String?, paths: [String]) throws {
        let specimen = try #require(catalog.specimen("typography." + id))
        let check = SemanticRules.check(data: try JSONValue(json: "{\(Self.face),\(data)}"), context: nil, parameters: try parameters.map { try JSONValue(json: $0) },
                                        qualifications: .init(), for: specimen)
        #expect(check.coverage == .checked)
        #expect(check.violations.map(\.path).sorted() == paths.sorted(), "\(id): \(check.violations)")
        #expect(check.violations.allSatisfy { !$0.suggestion.isEmpty })
    }

    /// The table of block sizes covers exactly the blocks of the schema.
    @Test func everyBlockHasAFirstPageAndAnEnd() throws {
        let specimen = try #require(catalog.specimen("typography.repertoire.unicode-block"))
        let blocks = try #require(specimen.input.dataSchema["properties"]?["block"]?["enum"]?.arrayValue).compactMap(\.stringValue)
        #expect(blocks.count == 24)
        for block in blocks {
            func pages(_ page: Double) -> [SemanticDiagnostic]? {
                SemanticRules.typographyFindings(specimen.id, data: .object(["block": .string(block)]), parameters: .object(["page": .number(page), "rowsPerPage": .number(16)]))
            }
            #expect(pages(1) == [] && pages(2)?.count == 1, "\(block)")
        }
    }
}
