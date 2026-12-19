// SPDX-License-Identifier: Apache-2.0
import DiagramRuntime
import Diagrams
import Foundation

/// A backend of the host's own: draws the source as one line of SVG text.
@MainActor
final class EchoEngine: DiagramEngine {
    static let descriptor = DiagramEngineDescriptor(
        language: DiagramLanguage(id: "echo")!, displayName: "Echo", engineVersion: "echo-1", upstreamVersion: "1",
        package: "CoreClient", fenceNames: ["echo"], fileExtensions: ["echo"], sourceFormat: .text,
        maximumSourceLength: 1000)

    func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        DiagramArtwork(language: request.language, pdf: Data("%PDF-1.7".utf8), svg: "<svg><text>\(request.source)</text></svg>",
                       width: 120, height: 20, engineVersion: Self.descriptor.engineVersion)
    }
}

@MainActor
func run() async throws {
    let registry = try DiagramRegistry([DiagramRegistry.Registration(descriptor: EchoEngine.descriptor) { EchoEngine() }])
    let runtime = DiagramRuntime(registry: registry)
    let echo = try await runtime.render(DiagramRequest(language: EchoEngine.descriptor.language, source: "hello"))
    print("core client: \(echo.engineVersion) \(echo.svg ?? "")")
    do {
        _ = try await runtime.render(DiagramRequest(language: .mermaid, source: "flowchart LR\n  A --> B"))
    } catch let error as DiagramRenderError {
        print("core client: mermaid -> \(error.failure); source kept: \(error.request.source.count) characters")
    }
}

try await run()
