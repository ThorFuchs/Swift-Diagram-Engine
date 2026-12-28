// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Diagrams
import Foundation
import JSON

/// What would change if an exact payload were read as the catalogue's
/// `JSONValue`.
public enum PrecisionIssue: Hashable, Sendable, CustomStringConvertible {
    /// A number that has no exact Double: the original spelling and the
    /// nearest Double.
    case roundedNumber(path: String, original: String, nearest: Double)
    /// Keys that differ in UTF-8 but are canonically equivalent, so a Swift
    /// dictionary keeps only one of them.
    case equivalentKeys(path: String, keys: [String])
    /// A number with no finite Double at all.
    case outOfRange(path: String, original: String)

    public var path: String {
        switch self {
        case .roundedNumber(let path, _, _), .equivalentKeys(let path, _), .outOfRange(let path, _): path
        }
    }

    public var description: String {
        switch self {
        case .roundedNumber(let path, let original, let nearest):
            "\(path): \(original) has no exact binary floating-point value (nearest \(nearest))"
        case .equivalentKeys(let path, let keys):
            "\(path): keys \(keys.map { $0.unicodeScalars.map { String($0.value, radix: 16) }.joined(separator: " ") }) are canonically equivalent"
        case .outOfRange(let path, let original):
            "\(path): \(original) is outside the floating-point range"
        }
    }
}

/// Where a projection may turn an exact number into its nearest Double.
public struct PrecisionPolicy: Hashable, Sendable {
    /// Field paths, or path prefixes ending in `.` or `[`, where rounding is
    /// allowed, such as `data[` for every data value. Nothing else may round.
    public var roundingAllowed: Set<String>
    /// Whether a decimal may pass whose nearest Double reads back as the same
    /// decimal, such as 0.1. No digit is lost; 0.12345678901234567890 is
    /// still reported.
    public var acceptsRoundTrips: Bool

    public init(roundingAllowed: Set<String> = [], acceptsRoundTrips: Bool = false) {
        self.roundingAllowed = roundingAllowed
        self.acceptsRoundTrips = acceptsRoundTrips
    }

    /// Every number must survive exactly; any loss is reported.
    public static let exact = PrecisionPolicy()
    /// Every digit must survive. The policy of a ``DiagramDocument``.
    public static let everyDigit = PrecisionPolicy(acceptsRoundTrips: true)

    /// Whether `issue` stops a projection under this policy.
    func blocks(_ issue: PrecisionIssue) -> Bool {
        guard case .roundedNumber(let path, let original, let nearest) = issue else { return true }
        if allowsRounding(at: path) { return false }
        guard acceptsRoundTrips, let given = try? JSON.parse(original), let read = try? JSON.parse(String(nearest)) else {
            return true
        }
        return given != read
    }

    func allowsRounding(at path: String) -> Bool {
        roundingAllowed.contains(path) || roundingAllowed.contains { prefix in
            (prefix.hasSuffix(".") || prefix.hasSuffix("[")) && path.hasPrefix(prefix)
        }
    }
}

/// A projection request read exactly, with Swift-JSON.
///
/// Numbers keep their spelling and keys their UTF-8 until the projector
/// lowers them to the catalogue's `JSONValue`. That step either loses
/// nothing or names every field that would change, so a caller never gets a
/// rounded chart silently. Identifiers belong in schema-typed strings; they
/// pass through unchanged.
public struct ExactProjectionInput: Sendable {
    public var selector: ProfileSelector
    public var data: JSON
    public var context: JSON?
    public var parameters: JSON?
    public var theme: [String: String]
    public var precision: PrecisionPolicy
    public var qualifications: DataQualifications
    /// Arrows between two marks and lines at a value, by the fields of the contract.
    public var annotations: [JSON]
    /// The stretch of the value axis to leave out.
    public var valueBreak: JSON?
    public var dataTable: DiagramDataTable<JSON>?
    /// The member that stands for several small ones.
    public var others: DiagramOthers<JSON>?
    /// The style of the text around the diagram; see ``ProjectionInput/documentStyle``.
    public var documentStyle: DiagramStyle?

    public init(selector: ProfileSelector, data: JSON, context: JSON? = nil, parameters: JSON? = nil,
                theme: [String: String] = [:], precision: PrecisionPolicy = .exact,
                qualifications: DataQualifications = DataQualifications(),
                annotations: [JSON] = [], valueBreak: JSON? = nil, dataTable: DiagramDataTable<JSON>? = nil,
                others: DiagramOthers<JSON>? = nil) {
        self.selector = selector
        self.data = data
        self.context = context
        self.parameters = parameters
        self.theme = theme
        self.precision = precision
        self.qualifications = qualifications
        self.annotations = annotations
        self.valueBreak = valueBreak
        self.dataTable = dataTable
        self.others = others
    }

    /// Reads data, context and parameters from JSON text.
    public init(selector: ProfileSelector, data: String, context: String? = nil, parameters: String? = nil,
                theme: [String: String] = [:], precision: PrecisionPolicy = .exact,
                qualifications: DataQualifications = DataQualifications()) throws {
        try self.init(selector: selector, data: JSON.parse(data), context: context.map { try JSON.parse($0) },
                      parameters: parameters.map { try JSON.parse($0) }, theme: theme, precision: precision,
                      qualifications: qualifications)
    }
}

/// A payload that the projection can't carry exactly under its policy.
public struct ExactPayloadError: Error, Equatable, Sendable, CustomStringConvertible {
    public var issues: [PrecisionIssue]

    public var description: String { issues.map(\.description).joined(separator: "\n") }
}

/// Lowers Swift-JSON values to `JSONValue` and reports what changes.
public enum ExactPayload {
    /// The `JSONValue` for `value` and every issue on the way, with paths
    /// rooted at `path` in the catalogue's notation (`data[0].value`).
    public static func lower(_ value: JSON, at path: String) -> (value: JSONValue, issues: [PrecisionIssue]) {
        var issues: [PrecisionIssue] = []
        let lowered = lower(value, at: path, issues: &issues)
        return (lowered, issues)
    }

    static func lower(_ value: JSON, at path: String, issues: inout [PrecisionIssue]) -> JSONValue {
        switch value {
        case .null: return .null
        case .boolean(let flag): return .bool(flag)
        case .string(let text): return .string(text)
        case .number(let number):
            let original = (try? number.numericText(style: .preserved)) ?? number.originalLexeme ?? "?"
            if let exact = try? number.doubleValue(policy: .exact) { return .number(exact) }
            if let nearest = try? number.doubleValue(policy: .rounded) {
                issues.append(.roundedNumber(path: path, original: original, nearest: nearest))
                return .number(nearest)
            }
            issues.append(.outOfRange(path: path, original: original))
            return .null
        case .array(let items):
            return .array(items.enumerated().map { index, item in lower(item, at: "\(path)[\(index)]", issues: &issues) })
        case .object(let object):
            var members: [String: JSONValue] = [:]
            var seen: [String: [String]] = [:]
            for member in object {
                let key = member.key.string
                seen[key, default: []].append(key)
                members[key] = lower(member.value, at: "\(path).\(key)", issues: &issues)
            }
            for (key, spellings) in seen.sorted(by: { $0.key < $1.key }) where spellings.count > 1 {
                issues.append(.equivalentKeys(path: "\(path).\(key)", keys: spellings))
            }
            return .object(members)
        }
    }
}

extension Projector {
    /// Projects an exactly read payload. Lowering to the catalogue's values
    /// must lose nothing outside the policy's allowed paths; otherwise
    /// ``ExactPayloadError`` names every affected field and nothing is
    /// projected.
    public func project(_ input: ExactProjectionInput, engine: String) async throws -> Projection {
        var issues: [PrecisionIssue] = []
        func lower(_ value: JSON?, _ root: String) -> JSONValue? {
            guard let value else { return nil }
            let (result, found) = ExactPayload.lower(value, at: root)
            issues += found
            return result
        }
        let data = lower(input.data, "data") ?? .null
        let context = lower(input.context, "context")
        let parameters = lower(input.parameters, "parameters")
        let annotations = input.annotations.enumerated().compactMap { lower($1, "annotations[\($0)]") }
        let valueBreak = lower(input.valueBreak, "presentation.valueBreak")
        let dataTable = input.dataTable?.map { lower($0, $1) ?? .null }
        let others = input.others?.map { lower($0, $1) ?? .null }
        let blocking = issues.filter(input.precision.blocks)
        guard blocking.isEmpty else { throw ExactPayloadError(issues: blocking) }
        var lowered = ProjectionInput(selector: input.selector, data: data, context: context,
                                      parameters: parameters, theme: input.theme,
                                      qualifications: input.qualifications, annotations: annotations,
                                      valueBreak: valueBreak, dataTable: dataTable, others: others)
        lowered.documentStyle = input.documentStyle
        return try await project(lowered, engine: engine)
    }
}
