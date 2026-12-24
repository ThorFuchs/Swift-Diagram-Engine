// SPDX-License-Identifier: Apache-2.0

/// The rules of the prepared frequency histogram. A row the schemas already
/// reject is skipped here, so nothing is reported twice.
extension SemanticRules {
    /// The findings for a histogram of supplied bins, or nil for any other specimen.
    static func histogramFindings(_ id: String, data: JSONValue) -> [SemanticDiagnostic]? {
        guard id == "prebinned-frequency" else { return nil }
        let rows = (data.arrayValue ?? []).enumerated().compactMap { index, row -> (index: Int, lower: Double, upper: Double)? in
            guard let lower = row["lower"]?.numberValue, let upper = row["upper"]?.numberValue else { return nil }
            return (index, lower, upper)
        }
        return bins(rows)
    }

    private struct Bin {
        var place: Int
        var index: Int
        var lower: Double
        var upper: Double
        var width: Double { upper - lower }
        var range: String { "\(SemanticRules.format(lower)) to \(SemanticRules.format(upper))" }
    }

    /// Bins with a positive, equal width that follow each other without a gap
    /// or an overlap.
    ///
    /// Edges are often computed, as in `0.1 + 0.2`, so they may differ by a
    /// billionth of the bin width or by the rounding of a `Double`.
    ///
    /// `rows` are the bins of one histogram in their order, each with its
    /// index in the data; `fields` are the names of the two edges there.
    static func bins(_ rows: [(index: Int, lower: Double, upper: Double)], fields: (lower: String, upper: String) = ("lower", "upper")) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        var bins: [Bin] = []
        for (place, row) in rows.enumerated() {
            let bin = Bin(place: place, index: row.index, lower: row.lower, upper: row.upper)
            guard row.lower < row.upper else {
                found.append(SemanticDiagnostic(
                    kind: .contradiction, severity: .violation, path: "data[\(row.index)]",
                    message: "The bin runs from \(bin.range); its lower edge has to be below its upper edge.",
                    suggestion: "Correct the edges."))
                continue
            }
            bins.append(bin)
        }
        guard let first = bins.first else { return found }
        let largest = bins.reduce(0) { max($0, abs($1.lower), abs($1.upper)) }
        let tolerance = max(first.width * 1e-9, largest.ulp * 4)

        for (previous, bin) in zip(bins, bins.dropFirst()) {
            let related = ["data[\(previous.index)]"]
            // A row between them was reported above; the neighbours are unknown.
            guard bin.place == previous.place + 1 else { continue }
            if bin.lower < previous.upper - tolerance {
                found.append(SemanticDiagnostic(
                    kind: .outOfOrder, severity: .violation, path: "data[\(bin.index)].\(fields.lower)", related: related,
                    message: "The bin \(bin.range) starts before the bin \(previous.range) ends.",
                    suggestion: "Sort the bins by their lower edge, and remove overlaps by counting the records again."))
            } else if bin.lower > previous.upper + tolerance {
                found.append(SemanticDiagnostic(
                    kind: .incompleteRange, severity: .violation, path: "data[\(bin.index)].\(fields.lower)", related: related,
                    message: "No bin covers \(format(previous.upper)) to \(format(bin.lower)); a gap is not the same as a count of zero.",
                    suggestion: "Add the missing bins, with the count 0 where no record was measured."))
            }
        }
        for bin in bins.dropFirst() where abs(bin.width - first.width) > tolerance {
            found.append(SemanticDiagnostic(
                kind: .contradiction, severity: .violation, path: "data[\(bin.index)]", related: ["data[\(first.index)]"],
                message: "The bin \(bin.range) is \(format(bin.width)) wide, the bin \(first.range) is \(format(first.width)); counts compare only over equal widths.",
                suggestion: "Count the records again in bins of one width, or show density over bins of different width."))
        }
        return found
    }
}
