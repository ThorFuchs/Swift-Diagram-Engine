// SPDX-License-Identifier: Apache-2.0
import DiagramEngines
import Diagrams
import Foundation

@MainActor
func run() async throws {
    let registry = DiagramRegistry.standard()
    let artwork = try await registry.render(DiagramRequest(language: .mermaid, source: "flowchart LR\n  A --> B"))
    print("raw-mermaid: \(artwork.engineVersion) \(artwork.width)x\(artwork.height) pt, pdf \(artwork.pdf.count) B")
    print("languages: \(registry.languages.map(\.id).joined(separator: ","))")
}

try await run()
