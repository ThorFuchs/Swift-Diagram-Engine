// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramEngines
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation

// usage: StyleAudit <examples folder> <output folder>

/// The rounded profile with values that no engine has by itself. What an engine draws in another
/// colour, font or size did not come from the style.
func sentinel() throws -> (DTCGResolver, StyleBindings) {
    let colors = [
        "accent": 0xC8005A, "accentSoft": 0xFFD9A8, "ink": 0x5A0F6E, "missing": 0xB9C48A, "muted": 0x7A6A00,
        "paper": 0xFFFBE0, "rule": 0x00A3A3, "secondary": 0x00704A, "warm": 0xE07B00,
        "c4": 0x2E3FA8, "c5": 0x8C3B1A, "c6": 0x4FB3E8, "c7": 0x9AAE12, "c8": 0xE58BC4,
    ]
    func token(_ hex: Int) -> JSONValue {
        let parts = [hex >> 16 & 255, hex >> 8 & 255, hex & 255].map { JSONValue.number(Double($0) / 255) }
        return .object(["$type": .string("color"), "$value": .object([
            "alpha": .number(1), "colorSpace": .string("srgb"), "components": .array(parts)])])
    }
    let resolver = try DiagramProfile.rounded.resolver()
    var text = String(decoding: try JSONEncoder().encode(resolver.document), as: UTF8.self)
    text = text.replacingOccurrences(of: "\"Inter\"", with: "\"Courier New\"")
    guard case .object(var root) = try JSONValue(json: text), case .object(var modifiers)? = root["modifiers"] else { fatalError() }
    let context = JSONValue.array([.object(["primitive": .object([
        "color": .object(colors.mapValues(token)),
        "font": .object(["size": .object(["$type": .string("dimension"),
                                          "$value": .object(["unit": .string("px"), "value": .number(20)])])]),
    ])])])
    modifiers["theme"] = .object(["default": .string("editorial"), "contexts": .object(["editorial": context, "midnight": context])])
    root["modifiers"] = .object(modifiers)
    var bindings = try DiagramProfile.rounded.styleBindings()
    bindings.palette.categorical += (4...8).map { TokenPath("primitive.color.c\($0)") }
    return (DTCGResolver(document: .object(root)), bindings)
}

let arguments = CommandLine.arguments
guard arguments.count == 3 || arguments.count == 5 else { fatalError("usage: StyleAudit <examples> <output>") }
let examples = URL(filePath: arguments[1], directoryHint: .isDirectory)
let output = URL(filePath: arguments[2], directoryHint: .isDirectory)
let rounded = try Projector.bundled(), classic = try Projector.bundled(profile: .v1)
let marked = try sentinel()
let custom = Projector(catalog: rounded.catalog, recipes: rounded.recipes, resolver: marked.0, bindings: marked.1)
let variants: [(name: String, projector: Projector, theme: [String: String])] = [
    ("light", rounded, ["theme": "editorial"]), ("dark", rounded, ["theme": "midnight"]),
    ("classic", classic, ["theme": "editorial"]), ("sentinel", custom, ["theme": "editorial"]),
]
/// `--only antv,echarts` draws only the examples of these folders.
let only = arguments.count == 5 && arguments[3] == "--only" ? Set(arguments[4].split(separator: ",").map(String.init)) : nil
let runtime = DiagramRuntime.standard()
var log = "kind\tengine\tname\tvariant\tresult\n"

@MainActor func draw(_ request: DiagramRequest, kind: String, engine: String, name: String, variant: String, png: Bool) async {
    let folder = output.appending(path: "\(kind)/\(engine)")
    let base = folder.appending(path: "\(name).\(variant)").path(percentEncoded: false)
    do {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let artwork = try await runtime.render(request)
        if let svg = artwork.svg { try Data(svg.utf8).write(to: URL(filePath: base + ".svg")) }
        if png || artwork.svg == nil { try artwork.png(scale: 1).write(to: URL(filePath: base + ".png")) }
        log += "\(kind)\t\(engine)\t\(name)\t\(variant)\tok\n"
    } catch {
        let message = String(describing: error).replacingOccurrences(of: "\n", with: " ").prefix(400)
        log += "\(kind)\t\(engine)\t\(name)\t\(variant)\t\(message)\n"
    }
}

for recipe in only == nil ? rounded.recipes.recipes : [] {
    guard let specimen = rounded.catalog.specimens.first(where: { $0.id == recipe.specimen }) else { continue }
    let name = specimen.selector.description.replacingOccurrences(of: "/", with: "~")
    for variant in variants {
        do {
            let input = ProjectionInput(selector: specimen.selector, data: specimen.example.data, context: specimen.example.context,
                                        parameters: specimen.example.parameters, theme: variant.theme)
            let projection = try await variant.projector.project(input, engine: recipe.engine)
            await draw(projection.request, kind: "types", engine: recipe.engine, name: name, variant: variant.name, png: true)
        } catch {
            log += "types\t\(recipe.engine)\t\(name)\t\(variant.name)\tprojection: \(String(describing: error).prefix(400))\n"
        }
    }
}
print("types done")
for folder in try FileManager.default.contentsOfDirectory(at: examples, includingPropertiesForKeys: nil).sorted(by: { $0.path < $1.path }) where only?.contains(folder.lastPathComponent) ?? true {
    let files = (FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? []).sorted { $0.path < $1.path }
    for file in files {
        // The folders of the JSON engines have files without the engine's own extension.
        let folders: [String: DiagramLanguage] = ["antv": .g2, "echarts": .echarts, "vegalite": .vegaLite]
        let isManifest = ["SOURCE.json", "catalog.json", "sections.json", "assets.json"].contains(file.lastPathComponent)
        guard !isManifest, let language = runtime.registry.language(forFileName: file.lastPathComponent)
                ?? (file.pathExtension == "json" ? folders[folder.lastPathComponent] : nil),
              let source = try? String(contentsOf: file, encoding: .utf8) else { continue }
        let name = file.path.replacingOccurrences(of: folder.path + "/", with: "").replacingOccurrences(of: "/", with: "~")
        let request = DiagramRequest(language: language, source: source, appearance: .light)
        for variant in variants where ["light", "sentinel"].contains(variant.name) {
            guard let themed = try? variant.projector.themedRequest(request, theme: variant.theme) else { continue }
            await draw(themed, kind: "examples", engine: folder.lastPathComponent, name: name, variant: variant.name, png: false)
        }
    }
    print(folder.lastPathComponent, "done")
}
try Data(log.utf8).write(to: output.appending(path: "log.tsv"))
