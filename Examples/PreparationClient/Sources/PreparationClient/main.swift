// SPDX-License-Identifier: Apache-2.0
import DiagramEngines
import DiagramPreparation
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
#if canImport(PDFKit)
import PDFKit
#endif

// PreparationClient <document.json> [output folder]
// Computes the document's rows, says where each comes from, and draws them with every engine that has a recipe.
// Exit status 1 if an engine that is linked here doesn't draw, draws blank, or loses a name of a region.

let arguments = CommandLine.arguments.dropFirst()
guard let path = arguments.first else { fatalError("usage: PreparationClient <document.json> [output folder]") }
let folder = arguments.dropFirst().first.map { URL(filePath: $0, directoryHint: .isDirectory) }
if let folder { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }

let projector = try Projector.bundled(), runtime = DiagramRuntime.standard()
let document = try DiagramDocument(parsing: String(contentsOfFile: path, encoding: .utf8))
do {
    _ = try projector.resolve(document)
    fatalError("raw rows were accepted")
} catch let error as DiagramDocumentError {
    print("without preparation: \(error.findings.map { "\($0.path): \($0.message)" }.joined(separator: " "))")
}

let prepared = try projector.prepare(document)
for row in prepared.computation?.table.rows ?? [] {
    let values = row.values.map { $0?.description ?? "no value" }.joined(separator: " ")
    print("row \(values) from source rows \(row.sourceRows)")
}

/// The words in the drawing's page, where the platform can read a PDF.
@MainActor func words(_ artwork: DiagramArtwork) -> String? {
    #if canImport(PDFKit)
    PDFDocument(data: artwork.pdf)?.page(at: 0)?.string
    #else
    nil
    #endif
}

var failures = 0
for engine in projector.engines(for: document.projection.type) {
    for profile in ["diagram-rounded-v1", "diagram-v1"] {
        var styled = prepared.document
        styled.style["profile"] = profile
        let request = try await projector.project(styled, engine: engine).request
        guard case .available(let backend) = runtime.availability(of: request.language) else {
            print("\(engine) \(profile): request ready, \(request.language) isn't available on \(DiagramPlatform.current)")
            continue
        }
        do {
            let artwork = try await runtime.render(request)
            let again = try await runtime.render(request)
            let page = words(artwork)
            let named = page.map { $0.contains("Nord") && $0.contains("Süd") } ?? true
            let labelled = artwork.svg.map { $0.contains("Nord") && $0.contains("Süd") } ?? true
            let sound = !artwork.pdf.isEmpty && artwork.width > 0 && artwork.height > 0 && again == artwork && named && labelled
            if !sound { failures += 1 }
            print("\(engine) \(profile): \(sound ? "drawn" : "WRONG") \(Int(artwork.width)) × \(Int(artwork.height)) pt, "
                  + "PDF \(artwork.pdf.count) B, SVG \(artwork.svg.map { "\($0.utf8.count) B" } ?? "none"), \(backend.engineVersion)")
            if let folder {
                let file = folder.appending(path: "\(engine)-\(profile)")
                try artwork.pdf.write(to: file.appendingPathExtension("pdf"))
                if let svg = artwork.svg { try Data(svg.utf8).write(to: file.appendingPathExtension("svg")) }
            }
        } catch {
            failures += 1
            print("\(engine) \(profile): FAILED \(error)")
        }
    }
}
print("cache: \(runtime.statistics.renders) drawn, \(runtime.statistics.cacheHits) from the cache; \(failures) failures")
exit(failures == 0 ? 0 : 1)
