// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramProjection
import JSON
import Pivot
import PivotStatistics

/// A document whose preparation has been computed.
public struct PreparedDocument: Sendable {
    /// The same diagram over the computed rows, without a preparation and with its smallest members gathered. Project this one.
    public var document: DiagramDocument
    /// The computed table, whose rows name the rows of the original source,
    /// and what each step found. `nil` if the document has no preparation.
    public var computation: PipelineResult?
}

extension Projector {
    /// Computes `DiagramDocument.prepare` with Swift-Pivot and returns the document over the computed rows.
    ///
    /// The computed columns carry their kind and unit. What the document
    /// declares about a column that only exists after the computation, such
    /// as the unit of a count, is kept. If the document doesn't say whether
    /// its measures add up, the computation answers where it can.
    ///
    /// A division that doesn't come out even is rounded to 15 significant
    /// digits, as many as every engine's numbers keep, unless the
    /// preparation sets `digits`.
    ///
    /// Then the smallest members are gathered, if `projection.others` asks for it. The document names them in
    /// `projection.others.entries`. A document with neither comes back unchanged.
    ///
    /// - Throws: `DiagramDocumentError` with the place in the document,
    ///   such as `prepare.steps[0].pivot.measures[0].column`, or `CancellationError` in a cancelled task.
    public func prepare(_ document: DiagramDocument, limits: PivotLimits = PivotLimits()) throws -> PreparedDocument {
        do {
            return try computed(document, limits: limits)
        } catch let failure as JSONFailure where failure.category == .cancellation {
            throw CancellationError()
        }
    }

    private func computed(_ document: DiagramDocument, limits: PivotLimits) throws -> PreparedDocument {
        guard document.prepare != nil || document.projection.others != nil else { return PreparedDocument(document: document) }
        guard let specimen = catalog.specimens(for: document.projection.type).first else {
            throw ProjectionError.unknownSelector(document.projection.type.description)
        }
        let gathering = Gathering(specimen: specimen)
        guard let preparation = document.prepare else {
            return PreparedDocument(document: try gathering.apply(to: document, limits: limits))
        }
        guard case .rows(let rows) = document.source.content else {
            throw DiagramDocumentError(findings: [SelectionFinding(
                rule: "prepare", path: "prepare", related: ["source.value"], message: "The source isn't a table, so nothing can be computed from it.",
                suggestion: "Give the source rows, or leave the preparation out.")])
        }

        let given = Set(rows.flatMap { $0.objectValue?.map(\.key.string) ?? [] })
        let computation: PipelineResult
        do {
            var pipeline = try PivotPipeline(json: preparation)
            pipeline.digits = pipeline.digits ?? Self.engineDigits
            // A column that only exists afterwards may be declared too; it isn't part of the source.
            let columns = document.source.columns.filter { given.contains($0.key) }.sorted { $0.key < $1.key }
            computation = try pipeline.evaluate(
                PivotSource(columns: columns.map { .init($0.key, unit: $0.value.unit) }, json: .array(rows)), limits: limits)
        } catch let error as PivotError {
            throw DiagramDocumentError(findings: [SelectionFinding(
                rule: "prepare", path: error.path.isEmpty ? "prepare" : "prepare.\(error.path)",
                related: error.row.map { ["source.rows[\($0)]"] } ?? [], message: error.message,
                suggestion: error.row == nil ? "Change the step." : "Change the step or the row.")])
        }
        let result = computation.table

        // A declaration about a column of the rows holds for that column. The
        // computation may reuse its name for something else, such as a count.
        var columns = document.source.columns.filter { !given.contains($0.key) }
        for column in result.columns {
            let declared = document.source.columns[column.name]
            let isComputed = !given.contains(column.name)
            columns[column.name] = DiagramDocument.Column(
                kind: (isComputed ? declared?.kind : nil) ?? (column.role == .measure ? .measure : .dimension),
                unit: isComputed ? declared?.unit ?? column.unit : column.unit,
                order: declared?.order)
        }

        var prepared = document
        prepared.prepare = nil
        prepared.source.columns = columns
        prepared.source.content = .rows(try result.objects().map(JSON.object))
        if prepared.projection.additive == nil {
            prepared.projection.additive = additivity(of: result, roles: document.projection.roles, in: specimen)
        }
        return PreparedDocument(document: try gathering.apply(to: prepared, limits: limits), computation: computation)
    }

    /// The significant digits an ordinary number of an engine keeps.
    private static var engineDigits: Int { 15 }

    /// Whether the drawn measures add up, if the computation knows it for
    /// each of them and the answer is the same.
    private func additivity(of table: PivotResult, roles: [String: String], in specimen: Specimen) -> Bool? {
        let names = specimen.input.roles.filter { $0.kind == .measure }.map { roles[$0.name] ?? $0.name }
        let answers = Set(table.columns.filter { names.contains($0.name) }.map(\.isAdditive))
        return answers.count == 1 ? answers.first! : nil
    }
}
