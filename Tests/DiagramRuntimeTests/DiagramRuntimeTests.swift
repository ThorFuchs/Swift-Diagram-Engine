// SPDX-License-Identifier: Apache-2.0
import Diagrams
import DiagramRuntime
import Foundation
import Testing

/// A backend that the test controls: it counts renders, can hold them until
/// released, and fails on request.
@MainActor
final class ScriptedEngine: DiagramEngine {
    static let language = DiagramLanguage(id: "scripted")!
    static let descriptor = DiagramEngineDescriptor(
        language: language, displayName: "Scripted", engineVersion: "scripted-1", upstreamVersion: "1",
        package: "Tests", fenceNames: ["scripted"], fileExtensions: ["scripted"], sourceFormat: .text,
        maximumSourceLength: 1000)

    var renders = 0
    var cancelled = 0
    var held = false

    func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        renders += 1
        do {
            while held { try await Task.sleep(for: .milliseconds(2)) }
        } catch {
            cancelled += 1
            throw error
        }
        if request.source.hasPrefix("parse-error") {
            throw DiagramError.parse(DiagramDiagnostic(message: "unexpected token", line: 1, column: 12))
        }
        if request.source.hasPrefix("flaky") { throw DiagramError.engine("backend crashed") }
        let svg = "<svg>\(request.source) \(request.appearance.rawValue)</svg>"
        return DiagramArtwork(language: request.language, pdf: Data(repeating: 1, count: request.source.utf8.count * 10),
                              svg: svg, width: 100, height: 50, engineVersion: Self.descriptor.engineVersion)
    }
}

@MainActor
struct DiagramRuntimeTests {
    let engine = ScriptedEngine()

    func runtime(capabilities: [BackendCapability] = [], limits: ArtworkCache.Limits = .standard) -> DiagramRuntime {
        let engine = self.engine
        let registry = try! DiagramRegistry([
            DiagramRegistry.Registration(descriptor: ScriptedEngine.descriptor) { engine },
        ])
        return DiagramRuntime(registry: registry, capabilities: capabilities, cacheLimits: limits)
    }

    func request(_ source: String, _ appearance: DiagramAppearance = .light) -> DiagramRequest {
        DiagramRequest(language: ScriptedEngine.language, source: source, appearance: appearance)
    }

    @Test func repeatedInputHitsTheCache() async throws {
        let runtime = runtime()
        let first = try await runtime.render(request("A --> B"))
        let second = try await runtime.render(request("A --> B"))
        #expect(first == second)
        #expect(engine.renders == 1)
        #expect(runtime.statistics.cacheHits == 1)
        #expect(runtime.cached(request("A --> B")) != nil)
    }

    @Test func relevantChangesMissTheCache() async throws {
        let runtime = runtime()
        _ = try await runtime.render(request("A --> B"))
        _ = try await runtime.render(request("A --> B", .dark))
        _ = try await runtime.render(request("A --> B"), resources: ["style": "midnight"])
        #expect(engine.renders == 3)
        #expect(runtime.statistics.cacheHits == 0)
        #expect(runtime.key(for: request("A")) != runtime.key(for: request("A"), resources: ["font": "Source Sans 3"]))
    }

    @Test func equalRequestsShareOneRender() async throws {
        let runtime = runtime()
        engine.held = true
        async let first = runtime.render(request("shared"))
        async let second = runtime.render(request("shared"))
        try await Task.sleep(for: .milliseconds(20))
        engine.held = false
        let (a, b) = try await (first, second)
        #expect(a == b)
        #expect(engine.renders == 1)
        #expect(runtime.statistics.renders == 1 && runtime.statistics.joins == 1)
    }

    @Test func cancellingOneSubscriberKeepsTheOther() async throws {
        let runtime = runtime()
        engine.held = true
        let leaving = Task { try await runtime.render(request("shared")) }
        let staying = Task { try await runtime.render(request("shared")) }
        try await Task.sleep(for: .milliseconds(20))
        leaving.cancel()
        await #expect(throws: CancellationError.self) { try await leaving.value }
        #expect(runtime.statistics.cancelledSubscribers == 1)
        engine.held = false
        let artwork = try await staying.value
        #expect(artwork.svg?.contains("shared") == true)
        #expect(engine.renders == 1 && engine.cancelled == 0)
        #expect(runtime.statistics.cancelledRenders == 0)
        #expect(runtime.cached(request("shared")) != nil)
    }

    @Test func cancellingEverySubscriberStopsTheRender() async throws {
        let runtime = runtime()
        engine.held = true
        let one = Task { try await runtime.render(request("abandoned")) }
        let two = Task { try await runtime.render(request("abandoned")) }
        try await Task.sleep(for: .milliseconds(20))
        one.cancel()
        two.cancel()
        _ = await (one.result, two.result)
        try await Task.sleep(for: .milliseconds(20))
        #expect(runtime.statistics.cancelledRenders == 1)
        #expect(engine.cancelled == 1)
        #expect(runtime.cached(request("abandoned")) == nil)
        engine.held = false
        _ = try await runtime.render(request("abandoned"))
        #expect(engine.renders == 2)
    }

    @Test func slotRejectsObsoleteResults() async throws {
        let runtime = runtime()
        let slot = DiagramSlot(runtime: runtime)
        engine.held = true
        let old = Task { await slot.render(request("old")) }
        try await Task.sleep(for: .milliseconds(20))
        let new = Task { await slot.render(request("new")) }
        try await Task.sleep(for: .milliseconds(5))
        engine.held = false
        guard case .obsolete = await old.value else { Issue.record("old result was not rejected"); return }
        guard case .current(.success(let artwork)) = await new.value else { Issue.record("no new result"); return }
        #expect(artwork.svg?.contains("new") == true)
        #expect(slot.rejectedResults == 1)
        // The rejected render was still finished and cached for other hosts.
        #expect(runtime.cached(request("old")) != nil)
    }

    @Test func invalidInputIsTypedCachedAndKeepsTheSource() async throws {
        let runtime = runtime()
        let source = "parse-error: A -->"
        for _ in 0..<2 {
            do {
                _ = try await runtime.render(request(source))
                Issue.record("expected a parse error")
            } catch let error as DiagramRenderError {
                #expect(error.request.source == source)
                #expect(error.diagnostic?.column == 12)
                guard case .invalidInput(.parse) = error.failure else { Issue.record("\(error.failure)"); return }
            }
        }
        #expect(engine.renders == 1)
    }

    @Test func transientFailuresAreNotCached() async throws {
        let runtime = runtime()
        for _ in 0..<2 {
            await #expect(throws: DiagramRenderError(request: request("flaky"), failure: .backendFailure("backend crashed"))) {
                try await runtime.render(request("flaky"))
            }
        }
        #expect(engine.renders == 2)
    }

    @Test func unavailableBackendsAreReportedApartFromInvalidInput() async throws {
        let mermaid = BackendCapability(language: .mermaid, displayName: "Mermaid", package: "Swift-Mermaid",
                                        platforms: DiagramPlatform.allCases, outputs: [.pdf, .svg],
                                        supportsDarkAppearance: true, sourceFormat: .text)
        let elsewhere = BackendCapability(language: .graphviz, displayName: "Graphviz", package: "Swift-GraphViz",
                                          platforms: DiagramPlatform.allCases.filter { $0 != .current },
                                          outputs: [.pdf, .svg], supportsDarkAppearance: false, sourceFormat: .text)
        let runtime = runtime(capabilities: [mermaid, elsewhere])
        let source = "flowchart LR\n  A --> B"
        let cases: [(DiagramLanguage, DiagramUnavailability)] = [
            (.mermaid, .notLinked(package: "Swift-Mermaid")),
            (.graphviz, .unsupportedPlatform(current: .current, supported: elsewhere.platforms)),
            (.g2, .notRegistered),
        ]
        for (language, reason) in cases {
            let request = DiagramRequest(language: language, source: source)
            await #expect(throws: DiagramRenderError(request: request, failure: .unavailable(language, reason))) {
                try await runtime.render(request)
            }
        }
        #expect(runtime.statistics.unavailable == 3)
        #expect(engine.renders == 0)
    }

    @Test func cacheStaysWithinItsLimits() async throws {
        let runtime = runtime(limits: .init(count: 2, cost: 1 << 20))
        for source in ["one", "two", "three"] { _ = try await runtime.render(request(source)) }
        #expect(runtime.cacheUsage.count == 2)
        #expect(runtime.cached(request("one")) == nil)
        #expect(runtime.cached(request("three")) != nil)

        var cache = ArtworkCache(limits: .init(count: 10, cost: 2000))
        let big = DiagramArtwork(language: .mermaid, pdf: Data(count: 1500), svg: nil, width: 1, height: 1, engineVersion: "x")
        let key = { DiagramRenderKey(request: DiagramRequest(language: .mermaid, source: $0), engineVersion: "x") }
        cache.insert(.success(big), for: key("a"))
        cache.insert(.success(big), for: key("b"))
        #expect(cache.count == 1 && cache.cost <= 2000)
        #expect(cache.value(for: key("b")) != nil)
    }

    @Test func concurrencyIsBounded() async throws {
        let runtime = DiagramRuntime(registry: try DiagramRegistry([
            DiagramRegistry.Registration(descriptor: ScriptedEngine.descriptor) { [engine] in engine },
        ]), maximumConcurrentRenders: 1)
        engine.held = true
        let tasks = (0..<3).map { index in Task { try await runtime.render(request("job \(index)")) } }
        try await Task.sleep(for: .milliseconds(30))
        #expect(engine.renders == 1)
        engine.held = false
        for task in tasks { _ = try await task.value }
        #expect(engine.renders == 3)
    }

    @Test func slowRendersTimeOutAndStayUncached() async throws {
        let runtime = DiagramRuntime(registry: try DiagramRegistry([
            DiagramRegistry.Registration(descriptor: ScriptedEngine.descriptor) { [engine] in engine },
        ]), renderTimeout: .milliseconds(30))
        engine.held = true
        do {
            _ = try await runtime.render(request("slow"))
            Issue.record("no timeout")
        } catch let error as DiagramRenderError {
            #expect(error.failure.isTransient)
            #expect(error.request.source == "slow")
        }
        #expect(engine.cancelled == 1, "the backend's render was cancelled")
        #expect(runtime.cached(request("slow")) == nil)
        engine.held = false
        _ = try await runtime.render(request("slow"))
        #expect(engine.renders == 2)
    }
}
