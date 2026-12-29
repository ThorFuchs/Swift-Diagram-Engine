// SPDX-License-Identifier: Apache-2.0
import DiagramProjection
import Foundation

/// Where a run reads and writes, so that tests can run commands in their own process.
struct Streams {
    var readInput: () throws -> Data
    var write: (Data) throws -> Void
    var writeError: (String) -> Void
    var outputIsTerminal: Bool

    static var process: Streams {
        Streams(
            readInput: { try FileHandle.standardInput.readToEnd() ?? Data() },
            write: { try FileHandle.standardOutput.write(contentsOf: $0) },
            writeError: { try? FileHandle.standardError.write(contentsOf: Data($0.utf8)) },
            outputIsTerminal: isatty(STDOUT_FILENO) == 1)
    }
}

/// One thing to say on standard error.
struct Message: Encodable {
    /// `diagnostic` for a problem, `report` for what the run did or left open.
    var kind = "diagnostic"
    let version = 1
    /// What a script can tell messages apart by, such as `duplicateKey`, `usage` or `engine`.
    var code: String
    var severity: String?
    /// The place in the document or the data, such as `source.rows[2].sales`.
    var path: String?
    var message: String
    var suggestion: String?
    /// The place in a source text, counted from 1; the column in UTF-16 units.
    var line: Int?
    var column: Int?
    /// The exit status, on a problem that ends the run.
    var status: Int32?

    static func report(_ code: String, path: String? = nil, _ message: String, suggestion: String? = nil) -> Message {
        Message(kind: "report", code: code, path: path, message: message, suggestion: suggestion)
    }

    /// `path: message` with the correction below.
    var text: String {
        let place = switch (line, column) {
        case let (line?, column?): "Line \(line), column \(column): "
        case let (line?, nil): "Line \(line): "
        default: path.map { "\($0): " } ?? ""
        }
        return place + message + (suggestion.map { "\n  fix: \($0)" } ?? "")
    }
}

/// Messages go to standard error only, as text or as one JSON object per line.
struct Reporter {
    var isJSON: Bool
    var write: (String) -> Void

    /// `label` starts the text; the JSON has the code instead.
    func report(_ message: Message, label: String? = nil) {
        guard isJSON else { return write((label.map { "\($0): " } ?? "") + message.text + "\n") }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        if let data = try? encoder.encode(message) { write(String(decoding: data, as: UTF8.self) + "\n") }
    }
}

/// Ends a run with a status and what to say about it.
struct Failure: Error {
    typealias Status = ExitStatus

    var status: ExitStatus
    var problems: [Message]

    init(_ status: ExitStatus, _ message: String, suggestion: String? = nil) {
        self.init(status, [Message(code: status.code, message: message, suggestion: suggestion)])
    }

    init(_ status: ExitStatus, _ problems: [Message]) {
        self.status = status
        self.problems = problems.map { problem in
            var problem = problem
            problem.severity = "error"
            problem.status = status.rawValue
            return problem
        }
    }

    init(_ findings: [SelectionFinding]) {
        self.init(.negative, findings.map { Message(code: $0.rule, path: $0.path, message: $0.message, suggestion: $0.suggestion) })
    }
}
