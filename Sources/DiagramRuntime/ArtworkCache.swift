// SPDX-License-Identifier: Apache-2.0
import Diagrams

/// The identity of a render: everything that can change the artwork.
///
/// The request carries language, source, appearance, chart size and ID
/// prefix. The backend's engine version changes whenever its output for an
/// equal request can change. ``resources`` names whatever else the result
/// depends on and the request doesn't say: an effective style, font or
/// resource set, output requirements. Projected requests carry their resolved
/// style inside the source, so a theme change is already a different key.
public struct DiagramRenderKey: Hashable, Sendable {
    public let request: DiagramRequest
    public let engineVersion: String
    public let resources: [String: String]

    public init(request: DiagramRequest, engineVersion: String, resources: [String: String] = [:]) {
        self.request = request
        self.engineVersion = engineVersion
        self.resources = resources
    }
}

/// A bounded least-recently-used store of finished renders: artwork and
/// failures that depend on the request alone. Transient failures are never
/// stored.
public struct ArtworkCache: Sendable {
    /// How much the cache may hold.
    public struct Limits: Hashable, Sendable {
        /// The most entries.
        public var count: Int
        /// The most bytes of PDF and SVG together.
        public var cost: Int

        public init(count: Int, cost: Int) {
            self.count = count
            self.cost = cost
        }

        /// 256 entries and 64 MB.
        public static let standard = Limits(count: 256, cost: 64 << 20)
    }

    public typealias Entry = Result<DiagramArtwork, DiagramFailure>

    public let limits: Limits
    private var entries: [DiagramRenderKey: (entry: Entry, cost: Int, stamp: UInt64)] = [:]
    private var clock: UInt64 = 0
    /// The bytes held.
    public private(set) var cost = 0

    public init(limits: Limits = .standard) {
        self.limits = limits
    }

    public var count: Int { entries.count }

    /// The entry for `key`, marking it as recently used.
    public mutating func value(for key: DiagramRenderKey) -> Entry? {
        guard let found = entries[key] else { return nil }
        clock += 1
        entries[key] = (found.entry, found.cost, clock)
        return found.entry
    }

    /// Stores `entry` and evicts the least recently used entries beyond the
    /// limits. Transient failures and entries larger than the cost limit
    /// are not stored.
    public mutating func insert(_ entry: Entry, for key: DiagramRenderKey) {
        if case .failure(let failure) = entry, failure.isTransient { return }
        let size = Self.cost(of: entry)
        guard size <= limits.cost, limits.count > 0 else { return }
        if let old = entries.removeValue(forKey: key) { cost -= old.cost }
        clock += 1
        entries[key] = (entry, size, clock)
        cost += size
        while entries.count > limits.count || cost > limits.cost {
            guard let oldest = entries.min(by: { $0.value.stamp < $1.value.stamp }) else { break }
            entries.removeValue(forKey: oldest.key)
            cost -= oldest.value.cost
        }
    }

    public mutating func removeAll() {
        entries.removeAll()
        cost = 0
    }

    static func cost(of entry: Entry) -> Int {
        switch entry {
        case .success(let artwork): artwork.pdf.count + (artwork.svg?.utf8.count ?? 0) + 256
        case .failure: 256
        }
    }
}
