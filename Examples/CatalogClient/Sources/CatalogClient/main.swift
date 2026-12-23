// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Foundation

// Token values that a client stored with Swift-DesignTokens 0.3.0 (`Prior/`)
// must still decode, encode to the same bytes and equal what the bundled
// themes resolve to. Exits with 1 on the first difference.

struct Mismatch: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

func prior(_ name: String) throws -> Data {
    guard let url = Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Prior") else {
        throw Mismatch("no resource Prior/\(name)")
    }
    return try Data(contentsOf: url)
}

func run() throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let decoder = JSONDecoder()

    // One value per case, `name<TAB>json`. `.font` comes from Swift-Typography, which this client never imports.
    let lines = String(decoding: try prior("token-values.tsv"), as: UTF8.self).split(separator: "\n")
    for line in lines {
        let fields = line.split(separator: "\t", maxSplits: 1).map(String.init)
        guard fields.count == 2 else { throw Mismatch("malformed line \(line)") }
        let value = try decoder.decode(TokenValue.self, from: Data(fields[1].utf8))
        let encoded = String(decoding: try encoder.encode(value), as: UTF8.self)
        guard encoded == fields[1] else { throw Mismatch("\(fields[0]): \(encoded) is not \(fields[1])") }
    }
    print("token values: \(lines.count) decoded and encoded to the same bytes")

    let resolver = try DTCGResolver.candidate()
    let bindings = try StyleBindings.candidate()
    for name in ["editorial", "midnight"] {
        let theme: Theme = try resolver.resolve(context: ["theme": name])
        let stored = try decoder.decode(Theme.self, from: prior("theme-\(name).json"))
        guard stored == theme else { throw Mismatch("\(name) resolves differently than in 0.3.0") }
        guard try decoder.decode(Theme.self, from: encoder.encode(theme)) == theme else {
            throw Mismatch("\(name) does not survive a round trip")
        }
        guard case .typography(let label)? = bindings.value(of: "label", in: theme) else {
            throw Mismatch("\(name) has no label typography")
        }
        print("\(name): \(theme.values.count) tokens, label \(label.fontFamily) \(label.fontSize) px, "
            + "\(bindings.categoricalPalette(in: theme).count) palette colours")
    }

    let catalog = try Catalog.bundled()
    print("catalogue: \(catalog.specimens.count) specimens")
}

do {
    try run()
} catch {
    FileHandle.standardError.write(Data("catalog client: \(error)\n".utf8))
    exit(1)
}
