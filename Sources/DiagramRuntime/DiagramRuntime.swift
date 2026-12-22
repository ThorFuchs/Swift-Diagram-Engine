// SPDX-License-Identifier: Apache-2.0
import Diagrams

/// One render path for every host: an injected `DiagramRegistry` behind a
/// bounded cache, shared work for equal requests and cancellation per
/// subscriber.
///
/// The runtime links no backend. A host composes it with the registrations
/// it wants (`DiagramRegistry.standard()` in `DiagramEngines`, or its own)
/// and, optionally, the capabilities of backends this platform leaves out, so
/// that a missing backend is reported as such and not as invalid input.
///
/// ```swift
/// let runtime = DiagramRuntime(registry: .standard(), capabilities: DiagramRegistry.standardCapabilities)
/// do {
///     let artwork = try await runtime.render(request)
/// } catch let error as DiagramRenderError {
///     show(error.request.source, error.failure)   // source kept, failure typed
/// }
/// ```
///
/// Equal requests share one render: the second caller joins the first. A
/// caller that is cancelled leaves at once; the render goes on while any
/// other caller waits for it and stops when the last one leaves.
@MainActor
public final class DiagramRuntime {
    /// What the runtime has done since it was created.
    public struct Statistics: Hashable, Sendable {
        /// Requests answered from the cache.
        public var cacheHits = 0
        /// Requests that started a render.
        public var renders = 0
        /// Requests that joined a render already in flight.
        public var joins = 0
        /// Callers that were cancelled while they waited.
        public var cancelledSubscribers = 0
        /// Renders stopped because every caller left.
        public var cancelledRenders = 0
        /// Requests for a language no backend draws here.
        public var unavailable = 0
    }

    public let registry: DiagramRegistry
    /// The capabilities the runtime was composed with.
    public let capabilities: [BackendCapability]
    public private(set) var statistics = Statistics()
    /// The most renders that run at once; further renders wait.
    public let maximumConcurrentRenders: Int
    /// How long one render may take once it runs, or nil for no limit. A
    /// render past it is cancelled and fails as a transient
    /// ``DiagramFailure/backendFailure(_:)``, so it is never cached. A
    /// backend that ignores cancellation keeps its render slot until it
    /// returns.
    public let renderTimeout: Duration?

    private var cache: ArtworkCache
    private var flights: [DiagramRenderKey: Flight] = [:]
    private var nextWaiter = 0
    private var running = 0
    private var queue: [CheckedContinuation<Void, Never>] = []

    public init(registry: DiagramRegistry, capabilities: [BackendCapability] = [],
                cacheLimits: ArtworkCache.Limits = .standard, maximumConcurrentRenders: Int = 2,
                renderTimeout: Duration? = nil) {
        self.renderTimeout = renderTimeout
        self.registry = registry
        self.capabilities = capabilities
        self.cache = ArtworkCache(limits: cacheLimits)
        self.maximumConcurrentRenders = max(1, maximumConcurrentRenders)
    }

    // MARK: - Capabilities

    /// Whether `language` can be drawn here, and if not, why.
    public func availability(of language: DiagramLanguage) -> BackendAvailability {
        if let descriptor = registry.descriptor(for: language) { return .available(descriptor) }
        guard let capability = capabilities.first(where: { $0.language == language }) else {
            return .unavailable(.notRegistered)
        }
        if capability.isLinked() { return .unavailable(.notLinked(package: capability.package)) }
        return .unavailable(.unsupportedPlatform(current: .current, supported: capability.platforms))
    }

    /// The key a request is cached under; nil if no backend draws it.
    public func key(for request: DiagramRequest, resources: [String: String] = [:]) -> DiagramRenderKey? {
        registry.descriptor(for: request.language).map {
            DiagramRenderKey(request: request, engineVersion: $0.engineVersion, resources: resources)
        }
    }

    // MARK: - Rendering

    /// The finished result of an equal earlier render, without drawing.
    public func cached(_ request: DiagramRequest,
                       resources: [String: String] = [:]) -> Result<DiagramArtwork, DiagramRenderError>? {
        guard let key = key(for: request, resources: resources) else { return nil }
        return cache.value(for: key)?.mapError { DiagramRenderError(request: request, failure: $0) }
    }

    /// Draws `request`, from the cache when it can.
    ///
    /// - Parameters:
    ///   - request: what to draw.
    ///   - resources: what else the artwork depends on (see
    ///     ``DiagramRenderKey/resources``).
    /// - Returns: the artwork, drawn now, joined or from the cache.
    /// - Throws: ``DiagramRenderError`` with the original request, or
    ///   `CancellationError` when this caller is cancelled.
    public func render(_ request: DiagramRequest, resources: [String: String] = [:]) async throws -> DiagramArtwork {
        try Task.checkCancellation()
        guard let key = key(for: request, resources: resources) else {
            statistics.unavailable += 1
            guard case .unavailable(let reason) = availability(of: request.language) else { preconditionFailure() }
            throw DiagramRenderError(request: request, failure: .unavailable(request.language, reason))
        }
        if let entry = cache.value(for: key) {
            statistics.cacheHits += 1
            return try entry.mapError { DiagramRenderError(request: request, failure: $0) }.get()
        }
        let flight: Flight
        if let existing = flights[key] {
            statistics.joins += 1
            flight = existing
        } else {
            statistics.renders += 1
            flight = Flight()
            flights[key] = flight
            flight.task = Task { @MainActor [weak self] in
                guard let self else { return }
                let result = await self.draw(request)
                self.finish(key, flight, result)
            }
        }
        let waiter = nextWaiter
        nextWaiter += 1
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<DiagramArtwork, any Error>) in
                if Task.isCancelled {
                    continuation.resume(throwing: CancellationError())
                    self.leave(key, flight, waiter: nil)
                } else {
                    flight.waiters[waiter] = continuation
                }
            }
        } onCancel: {
            Task { @MainActor in self.leave(key, flight, waiter: waiter) }
        }
    }

    /// Empties the cache. Renders in flight finish and are stored.
    public func removeCachedArtwork() {
        cache.removeAll()
    }

    /// The number of finished renders the cache holds, and their bytes.
    public var cacheUsage: (count: Int, cost: Int) { (cache.count, cache.cost) }

    // MARK: - Internals

    @MainActor private final class TimeoutFlag {
        var fired = false
    }

    @MainActor private final class Flight {
        var task: Task<Void, Never>?
        var waiters: [Int: CheckedContinuation<DiagramArtwork, any Error>] = [:]
        var finished = false
    }

    private func draw(_ request: DiagramRequest) async -> Result<DiagramArtwork, any Error> {
        await acquire()
        defer { release() }
        do {
            try Task.checkCancellation()
            guard let timeout = renderTimeout else { return .success(try await registry.render(request)) }
            let registry = self.registry
            let work = Task { @MainActor in try await registry.render(request) }
            let clock = TimeoutFlag()
            let timer = Task { @MainActor in
                try await Task.sleep(for: timeout)
                clock.fired = true
                work.cancel()
            }
            defer { timer.cancel() }
            do {
                return .success(try await withTaskCancellationHandler { try await work.value } onCancel: { work.cancel() })
            } catch is CancellationError where clock.fired {
                throw DiagramError.engine("the render took longer than \(timeout)")
            }
        } catch {
            return .failure(error)
        }
    }

    private func finish(_ key: DiagramRenderKey, _ flight: Flight, _ result: Result<DiagramArtwork, any Error>) {
        flight.finished = true
        if flights[key] === flight { flights[key] = nil }
        let request = key.request
        let outcome: Result<DiagramArtwork, any Error>
        switch result {
        case .success(let artwork):
            cache.insert(.success(artwork), for: key)
            outcome = .success(artwork)
        case .failure(let error as DiagramError):
            let failure = DiagramFailure(error)
            cache.insert(.failure(failure), for: key)
            outcome = .failure(DiagramRenderError(request: request, failure: failure))
        case .failure(is CancellationError):
            outcome = .failure(CancellationError())
        case .failure(let error):
            outcome = .failure(DiagramRenderError(request: request, failure: .backendFailure(String(describing: error))))
        }
        let waiters = flight.waiters
        flight.waiters.removeAll()
        for continuation in waiters.values { continuation.resume(with: outcome) }
    }

    /// A caller leaves. The render stops when nobody waits for it any more.
    private func leave(_ key: DiagramRenderKey, _ flight: Flight, waiter: Int?) {
        if let waiter {
            guard let continuation = flight.waiters.removeValue(forKey: waiter) else { return }
            continuation.resume(throwing: CancellationError())
        }
        statistics.cancelledSubscribers += 1
        if flight.waiters.isEmpty, !flight.finished {
            flight.finished = true
            if flights[key] === flight { flights[key] = nil }
            flight.task?.cancel()
            statistics.cancelledRenders += 1
        }
    }

    private func acquire() async {
        if running < maximumConcurrentRenders {
            running += 1
            return
        }
        await withCheckedContinuation { queue.append($0) }
    }

    private func release() {
        if queue.isEmpty {
            running -= 1
        } else {
            queue.removeFirst().resume()
        }
    }
}
