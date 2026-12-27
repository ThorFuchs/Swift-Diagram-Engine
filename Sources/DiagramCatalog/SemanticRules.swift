// SPDX-License-Identifier: Apache-2.0

/// Facts about a dataset that its values can't show, confirmed by the person
/// who owns the data. Unknown is `nil`, never a guess.
///
/// These belong to the semantic binding, not to a specimen's context: the
/// context schemas forbid additional members.
public struct DataQualifications: Hashable, Sendable, Codable {
    /// Whether the measured values can be added within a category, such as
    /// counts of disjoint groups in the same period. `nil` means not yet
    /// confirmed; ratios, averages and shares are `false`.
    public var additive: Bool?

    public init(additive: Bool? = nil) {
        self.additive = additive
    }
}

/// A finding of a semantic rule: where it is, what is wrong and what would
/// fix it.
public struct SemanticDiagnostic: Hashable, Sendable, CustomStringConvertible {
    public enum Kind: String, Hashable, Sendable, Codable {
        /// The same key pair appears in more than one row.
        case duplicatePair
        /// A declared key pair has no row. A measured zero is a row, not a gap.
        case missingPair
        /// A declared segment has no row in any category.
        case emptySegment
        /// A key is not in the declared domain.
        case outsideDomain
        /// A part of an absolute stack is negative.
        case negativeComponent
        /// The values are declared not to be additive.
        case notAdditive
        /// Additivity has not been confirmed.
        case additivityUnconfirmed
        /// The declared grid is larger than the rule checks pair by pair.
        case gridTooLarge
        /// The same name or key identifies two rows.
        case duplicateKey
        /// Values that have to increase from row to row don't.
        case outOfOrder
        /// The rows stop short of the range they have to cover.
        case incompleteRange
        /// The parts add up to more than the declared whole.
        case exceedsWhole
        /// Something names a row that isn't there.
        case unknownReference
        /// A text names no day of the calendar, or a range runs backwards.
        case invalidDate
        /// A date lies outside the declared period.
        case outsidePeriod
        /// The rows mix kinds of content that exclude each other.
        case mixedContent
        /// Data or settings contradict each other.
        case contradiction
        /// Something is above or before itself.
        case cycle
        /// No way leads there from the start.
        case unreachable
        /// The renderer has no icon of this name and draws a neutral sign.
        case unknownIcon
    }

    public enum Severity: String, Hashable, Sendable, Codable {
        /// The data contradicts the profile. Nothing is projected.
        case violation
        /// A fact is missing. Ask for it; never fill it in.
        case missingInformation
    }

    public var kind: Kind
    public var severity: Severity
    /// The location in the catalogue's notation, such as `data[6]` or
    /// `context.categoryOrder`.
    public var path: String
    /// Other locations involved, such as the first row of a duplicate pair.
    public var related: [String]
    public var message: String
    /// A correction the person can make.
    public var suggestion: String

    public init(kind: Kind, severity: Severity, path: String, related: [String] = [], message: String, suggestion: String) {
        self.kind = kind
        self.severity = severity
        self.path = path
        self.related = related
        self.message = message
        self.suggestion = suggestion
    }

    public var description: String { "\(path): \(message) \(suggestion)" }
}

/// How much of a specimen's input contract the engine checks.
public enum RuleCoverage: Hashable, Sendable {
    /// The schemas and every constraint that the data can show are
    /// executable rules. What only a person can judge is listed in
    /// ``Specimen/Input/judgements``.
    case checked
    /// Only the schemas are checked; these constraints are prose so far.
    case schemaOnly(unchecked: [String])
}

/// The result of the semantic rules for one specimen.
public struct SemanticCheck: Hashable, Sendable {
    public var coverage: RuleCoverage
    public var diagnostics: [SemanticDiagnostic]

    public var violations: [SemanticDiagnostic] { diagnostics.filter { $0.severity == .violation } }
    public var missingInformation: [SemanticDiagnostic] { diagnostics.filter { $0.severity == .missingInformation } }
}

/// Executable forms of the prose constraints in `Specimen.Input.constraints`.
///
/// Every specimen of the catalogue has rules. One without any would report
/// ``RuleCoverage/schemaOnly(unchecked:)``, so a client can say that a
/// candidate is only partly checked.
public enum SemanticRules {
    /// The largest declared grid checked pair by pair. Larger grids are
    /// reported instead of enumerated.
    public static let maximumGridCells = 1_000_000
    /// The most missing pairs listed; the rest are counted in the last one.
    public static let maximumListedGaps = 50

    struct KeyedGrid {
        var nonnegative: Bool
        var additive: Bool
    }

    static func grid(for specimen: Specimen) -> KeyedGrid? {
        switch specimen.id {
        case "grouped-column": KeyedGrid(nonnegative: false, additive: false)
        case "stacked-absolute-column": KeyedGrid(nonnegative: true, additive: true)
        default: nil
        }
    }

    /// `parameters` are the view's, for rules that relate them to the data;
    /// nil while no view is chosen.
    public static func check(data: JSONValue, context: JSONValue?, parameters: JSONValue? = nil,
                             qualifications: DataQualifications, for specimen: Specimen) -> SemanticCheck {
        let id = specimen.id, rows = data.arrayValue ?? []
        // One long chain would take the compiler too long.
        var found = colorFindings(id, data: data, context: context, parameters: parameters)
            ?? calendarFindings(id, data: data, context: context)
            ?? graphFindings(id, data: data, context: context)
            ?? histogramFindings(id, data: data)
            ?? mapFindings(id, rows: rows, context: context)
        found = found ?? sampleFindings(id, rows: rows, context: context, parameters: parameters)
            ?? flowFindings(id, rows: rows, context: context)
            ?? assessmentFindings(id, rows: rows, context: context)
            ?? argumentFindings(id, rows: rows, context: context, parameters: parameters)
            ?? outlineFindings(id, rows: rows, context: context)
            ?? figureFindings(id, rows: rows, context: context)
            ?? chartFindings(id, rows: rows, context: context)
            ?? notationFindings(id, rows: rows, context: context)
            ?? gaugeFindings(id, rows: rows, context: context)
        found = found ?? compositionFindings(id, rows: rows, context: context, parameters: parameters)
            ?? typographyFindings(id, data: data, parameters: parameters)
            ?? calendarFigureFindings(id, rows: rows, context: context, parameters: parameters)
        found = found ?? comparisonFindings(id, rows: rows, context: context, parameters: parameters, qualifications: qualifications)
            ?? seriesFindings(id, rows: rows, context: context, parameters: parameters, qualifications: qualifications)
            ?? structureFindings(id, rows: rows, context: context, parameters: parameters)
        if let found {
            return SemanticCheck(coverage: .checked, diagnostics: found)
        }
        guard let rule = grid(for: specimen) else {
            return SemanticCheck(coverage: .schemaOnly(unchecked: specimen.input.constraints), diagnostics: [])
        }
        return SemanticCheck(coverage: .checked,
                             diagnostics: checkGrid(rule, data: data, context: context, qualifications: qualifications))
    }

    private struct Pair: Hashable {
        var category: String
        var segment: String
    }

    static func checkGrid(_ rule: KeyedGrid, data: JSONValue, context: JSONValue?,
                          qualifications: DataQualifications) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        if rule.additive {
            switch qualifications.additive {
            case .some(true): break
            case .some(false):
                found.append(SemanticDiagnostic(
                    kind: .notAdditive, severity: .violation, path: "qualifications.additive",
                    message: "The values are declared not to be additive, so their stacked total means nothing.",
                    suggestion: "Compare the parts side by side (grouped columns), or stack additive values such as counts instead of ratios or averages."))
            case .none:
                found.append(SemanticDiagnostic(
                    kind: .additivityUnconfirmed, severity: .missingInformation, path: "qualifications.additive",
                    message: "A stacked column adds the parts of each category; it is not confirmed that these values add up.",
                    suggestion: "Confirm that the segments are disjoint parts measured in the same unit and period, or choose grouped columns."))
            }
        }
        let rows = data.arrayValue ?? []
        let categories = context?["categoryOrder"]?.arrayValue?.compactMap(\.stringValue)
        let segments = context?["segmentOrder"]?.arrayValue?.compactMap(\.stringValue)
        let categorySet = categories.map(Set.init)
        let segmentSet = segments.map(Set.init)

        var firstRow: [Pair: Int] = [:]
        var segmentsSeen: Set<String> = []
        for (index, row) in rows.enumerated() {
            guard let category = row["category"]?.stringValue, let segment = row["segment"]?.stringValue else { continue }
            if let categorySet, !categorySet.contains(category) {
                found.append(outside(value: category, role: "category", path: "data[\(index)].category",
                                     declared: categories ?? [], domainPath: "context.categoryOrder"))
            }
            if let segmentSet, !segmentSet.contains(segment) {
                found.append(outside(value: segment, role: "segment", path: "data[\(index)].segment",
                                     declared: segments ?? [], domainPath: "context.segmentOrder"))
            }
            let pair = Pair(category: category, segment: segment)
            if let first = firstRow[pair] {
                found.append(SemanticDiagnostic(
                    kind: .duplicatePair, severity: .violation, path: "data[\(index)]", related: ["data[\(first)]"],
                    message: "\(category) / \(segment) appears in data[\(first)] and data[\(index)]; each pair needs exactly one value.",
                    suggestion: "Keep the row with the right value and remove the other, or aggregate the rows explicitly before projecting; no row is chosen automatically."))
            } else {
                firstRow[pair] = index
            }
            segmentsSeen.insert(segment)
            if rule.nonnegative, let value = row["value"]?.numberValue, value < 0 {
                found.append(SemanticDiagnostic(
                    kind: .negativeComponent, severity: .violation, path: "data[\(index)].value",
                    message: "\(category) / \(segment) is \(format(value)); a part of an absolute stack can't be negative.",
                    suggestion: "Correct the value, or compare the parts side by side (grouped columns) where a negative bar is shown below the baseline."))
            }
        }

        guard let categories, let segments else { return found }
        let cells = categories.count.multipliedReportingOverflow(by: segments.count)
        guard !cells.overflow, cells.partialValue <= maximumGridCells else {
            found.append(SemanticDiagnostic(
                kind: .gridTooLarge, severity: .violation, path: "context",
                message: "The declared grid has more than \(maximumGridCells) cells; completeness is not checked pair by pair.",
                suggestion: "Reduce the declared categories or segments, or split the data into several views."))
            return found
        }
        var gaps = 0
        for segment in segments {
            if !segmentsSeen.contains(segment) {
                found.append(SemanticDiagnostic(
                    kind: .emptySegment, severity: .violation, path: "context.segmentOrder",
                    message: "Segment \(segment) is declared but has no row in any category.",
                    suggestion: "Add its measured values (0 where zero was measured), or remove \(segment) from context.segmentOrder."))
                continue
            }
            for category in categories where firstRow[Pair(category: category, segment: segment)] == nil {
                gaps += 1
                guard gaps <= maximumListedGaps else { continue }
                found.append(SemanticDiagnostic(
                    kind: .missingPair, severity: .violation, path: "data",
                    message: "\(category) / \(segment) has no row; a gap is not the same as a measured zero.",
                    suggestion: "Add a row for \(category) / \(segment) with its measured value (0 if zero was measured), or remove \(category) from context.categoryOrder."))
            }
        }
        if gaps > maximumListedGaps {
            found.append(SemanticDiagnostic(
                kind: .missingPair, severity: .violation, path: "data",
                message: "\(gaps - maximumListedGaps) more declared pairs have no row.",
                suggestion: "Complete the grid or narrow the declared orders."))
        }
        return found
    }

    static func outside(value: String, role: String, path: String, declared: [String],
                                domainPath: String) -> SemanticDiagnostic {
        let close = declared.filter { distance($0.lowercased(), value.lowercased()) <= 2 }
        let hint = close.first.map { " Did you mean \($0)?" } ?? ""
        return SemanticDiagnostic(
            kind: .outsideDomain, severity: .violation, path: path, related: [domainPath],
            message: "\(role.capitalized) \(value) is not in \(domainPath).",
            suggestion: "Correct the value or add \(value) to \(domainPath).\(hint)")
    }

    static func format(_ value: Double) -> String {
        value == value.rounded() && abs(value) < 1e15 ? String(Int64(value)) : String(value)
    }

    /// Levenshtein distance, for suggestions only.
    static func distance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        guard !a.isEmpty else { return b.count }
        guard !b.isEmpty else { return a.count }
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            previous = current
        }
        return previous[b.count]
    }
}

extension Catalog {
    /// Runs the executable semantic rules of `specimen`. Schema violations
    /// are ``validate(data:context:parameters:for:)``'s; this adds what the
    /// schemas can't say, such as unique and complete key pairs. `parameters`
    /// are the view's, for rules that relate them to the data.
    public func checkSemantics(data: JSONValue, context: JSONValue?, parameters: JSONValue? = nil,
                               qualifications: DataQualifications = DataQualifications(),
                               for specimen: Specimen) -> SemanticCheck {
        var check = SemanticRules.check(data: data, context: context, parameters: parameters, qualifications: qualifications, for: specimen)
        check.diagnostics += nestedFindings(in: data, qualifications: qualifications, for: specimen)
        return check
    }
}
