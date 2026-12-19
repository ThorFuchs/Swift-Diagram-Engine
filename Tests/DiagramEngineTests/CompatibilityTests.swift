// SPDX-License-Identifier: Apache-2.0
import DiagramEngines
import DiagramRuntime
import Diagrams
import Testing

/// The Swift-Diagrams 0.3 surface that hosts use, as its README documents
/// it, still works through the migrated products; and the runtime reports
/// the same errors in its typed form.
@MainActor
@Suite(.serialized)
struct CompatibilityTests {
    @Test func routingByFenceAndFileNameIsUnchanged() {
        let registry = DiagramRegistry.standard()
        let mermaid: DiagramLanguage? = registry.descriptor(for: .mermaid) == nil ? nil : .mermaid
        #expect(registry.language(forFence: " mermaid\t") == mermaid)
        #expect(registry.language(forFence: "Mermaid") == nil, "no case folding")
        #expect(registry.language(forFence: "mermaid js") == nil, "no extra words")
        #expect(registry.language(forFileName: "flow.MMD") == (registry.descriptor(for: .mermaid) == nil ? nil : .mermaid))
        #expect(registry.language(forFileName: "chart.vl.json") == (registry.descriptor(for: .vegaLite) == nil ? nil : .vegaLite))
        #expect(!registry.isLoaded(.mermaid), "no engine created before the first diagram")
    }

    #if canImport(Darwin)
    @Test func registryBatchAndCacheBehaveAsBefore() async throws {
        let registry = DiagramRegistry.standard()
        let good = DiagramRequest(language: .mermaid, source: "flowchart LR\n  A --> B")
        let broken = DiagramRequest(language: .mermaid, source: "flowchart LR\n  A --> -->")
        let missing = DiagramRequest(language: DiagramLanguage(id: "nope")!, source: "x")
        let results = try await registry.render(batch: [good, broken, missing])
        guard case .success = results[0] else { Issue.record("\(results[0])"); return }
        guard case .failure(.parse(let diagnostic)) = results[1] else { Issue.record("\(results[1])"); return }
        #expect(diagnostic.line != nil)
        #expect(results[2] == .failure(.unsupportedLanguage(missing.language)))
        #expect(registry.cached(good) != nil, "the engine's own cache still answers")
        registry.unload()
        #expect(!registry.isLoaded(.mermaid))
    }

    @Test func runtimeTypesTheSameParseError() async throws {
        let runtime = DiagramRuntime.standard()
        let broken = DiagramRequest(language: .mermaid, source: "flowchart LR\n  A --> -->")
        do {
            _ = try await runtime.render(broken)
            Issue.record("rendered a broken source")
        } catch let error as DiagramRenderError {
            guard case .invalidInput(.parse) = error.failure else { Issue.record("\(error.failure)"); return }
            #expect(error.diagnostic?.line != nil)
            #expect(error.request == broken)
        }
        // Parse errors depend on the request alone: the second call is a cache hit.
        _ = try? await runtime.render(broken)
        #expect(runtime.statistics.cacheHits == 1)
    }
    #endif
}
