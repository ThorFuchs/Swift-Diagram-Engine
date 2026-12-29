// SPDX-License-Identifier: Apache-2.0
import DiagramEngines
import DiagramRuntime
import Foundation
import Testing
@testable import DiagramEngineCLI

// Swift Testing has a type of this name too, and the module's name is also that of its main type.
private typealias Status = Failure.Status

/// What a call printed and how it ended.
private struct Outcome {
    var status: Status
    var output = Data()
    var errors = ""

    var text: String { String(decoding: output, as: UTF8.self) }
    /// The lines of `--diagnostics json`.
    var messages: [[String: Any]] {
        errors.split(separator: "\n").compactMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] }
    }
}

@MainActor
private func dgc(_ arguments: String..., input: String = "", terminal: Bool = false) async -> Outcome {
    var output = Data(), errors = ""
    let streams = Streams(readInput: { Data(input.utf8) }, write: { output += $0 }, writeError: { errors += $0 }, outputIsTerminal: terminal)
    let status = await DiagramEngineCLI.run(arguments, streams: streams)
    return Outcome(status: status, output: output, errors: errors)
}

private func temporaryFile(_ name: String) -> String {
    FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "-" + name).path
}

private let type = "keyed-measures/bar/vertical-category-column"
private let sales = """
    {
      "version": 1,
      "source": {
        "columns": { "region": { "order": ["North", "South"] }, "sales": { "unit": "items" } },
        "rows": [ { "region": "North", "sales": 125 }, { "region": "South", "sales": 80 } ]
      },
      "projection": { "type": "keyed-measures/bar/vertical-category-column", "roles": { "category": "region", "value": "sales" } }
    }
    """

@MainActor
@Suite("Command line")
struct CommandLineTests {
    @Test("The program names the release that it belongs to")
    func version() async throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let released = try String(contentsOf: root.appendingPathComponent("VERSION"), encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
        #expect(await dgc("--version").text == "dgc \(released)\n")
        #expect(await dgc("--version", "--json").text == "{\"name\":\"dgc\",\"version\":\"\(released)\"}\n")
    }

    @Test("Every command has help")
    func help() async {
        for command in contract.commands {
            for call in [await dgc("help", command.name), await dgc(command.name, "--help")] {
                #expect(call.status == .success)
                #expect(call.text.contains("usage: dgc \(command.name)"))
            }
        }
        #expect(await dgc("--help").text == contract.help)
    }

    @Test("A wrong call ends with 2 and reads nothing", arguments: [
        [], ["draw"], ["render"], ["render", "a.mmd", "b.mmd"], ["render", "a.mmd", "--colour", "red"], ["render", "a.mmd", "--format", "gif"],
        ["render", "a.mmd", "--language"], ["render", "-"], ["render", "a.mmd", "--output", "a.gif"], ["render", "a.mmd", "--output", "a"],
        ["render", "a.mmd", "--embed-source"], ["project", "a.json", "--theme", "midnight"], ["project", "keyed-measures/bar/vertical-category-column"],
        ["project", "keyed-measures/bar/vertical-category-column", "--engine", "paint"], ["document", "column"],
        ["document", "keyed-measures/bar/none"], ["document", "keyed-measures/bar/vertical-category-column", "--theme", "none"],
        ["select"], ["select", "--data", "-", "--context", "-"], ["completions", "csh"], ["--version", "--yaml"],
    ])
    func usage(_ arguments: [String]) async {
        var errors = ""
        let streams = Streams(readInput: { Issue.record("read standard input"); return Data() }, write: { _ in Issue.record("wrote output") },
                              writeError: { errors += $0 }, outputIsTerminal: false)
        #expect(await DiagramEngineCLI.run(arguments, streams: streams) == .usage)
        #expect(errors.contains("see dgc "))
    }

    @Test("A PDF doesn't go to a terminal")
    func terminal() async {
        #expect(await dgc("render", "a.mmd", terminal: true).status == .usage)
    }

    @Test("Capabilities describe the call, the statuses and the languages")
    func capabilities() async throws {
        let call = await dgc("capabilities", "--json")
        let described = try #require(JSONSerialization.jsonObject(with: call.output) as? [String: Any])
        #expect(described["version"] as? Int == 1)
        #expect((described["commands"] as? [[String: Any]])?.compactMap { $0["name"] as? String } == contract.commands.map(\.name))
        #expect((described["exitStatuses"] as? [[String: Any]])?.compactMap { $0["status"] as? Int } == [0, 1, 2, 3, 4, 6, 7, 70, 130])
        let languages = try #require(described["languages"] as? [[String: Any]])
        #expect(languages.contains { $0["id"] as? String == "mermaid" })
        #expect(languages.contains { $0["isAvailable"] as? Bool == true } == !DiagramRuntime.standard().registry.languages.isEmpty)
        #expect(await dgc("capabilities").text.hasPrefix("platform: \(DiagramPlatform.current)\n"))
    }

    @Test("Completions name both programs", arguments: ["bash", "zsh", "fish"])
    func completions(_ shell: String) async {
        let text = await dgc("completions", shell).text
        #expect(text.contains("dgc") && text.contains("diagram-engine") && text.contains("types"))
    }

    @Test("Types are found by their words, by purpose and as JSON")
    func types() async throws {
        #expect(await dgc("types").text.split(separator: "\n").count > 300)
        let found = await dgc("types", "Stacked column")
        #expect(found.text.contains("keyed-measures/bar/stacked-absolute-column\t"))
        #expect(!found.text.contains("trees/tree/tidy-tree"))
        let entries = try #require(JSONSerialization.jsonObject(with: await dgc("types", "tidy tree", "--json").output) as? [[String: Any]])
        #expect(entries.first?["type"] as? String == "trees/tree/tidy-tree")
        #expect((entries.first?["engines"] as? [String])?.contains("graph-graphics") == true)
        #expect(await dgc("types", "nothing of this kind").status == .negative)
    }

    @Test("The example of a type is a document that passes the check")
    func document() async {
        let file = temporaryFile("example.json")
        defer { try? FileManager.default.removeItem(atPath: file) }
        #expect(await dgc("document", type, "--theme", "midnight", "-o", file).status == .success)
        let check = await dgc("check", file)
        #expect(check.status == .success, "\(check.errors)")
        #expect(check.output.isEmpty)
        #if os(Linux)
        #expect(check.errors.contains("checked without drawing"))
        #endif
    }

    @Test("A mistake in a document is found on every platform, with its place")
    func findings() async {
        let wrong = sales.replacingOccurrences(of: "[\"North\", \"South\"]", with: "[\"North\"]")
        let text = await dgc("check", "-", "--language", "diagram", input: wrong)
        #expect(text.status == .negative)
        #expect(text.errors.contains("source.rows[1].region: "))
        let messages = await dgc("check", "-", "--language", "diagram", "--diagnostics", "json", input: wrong).messages
        #expect(messages.contains { $0["path"] as? String == "source.rows[1].region" && $0["status"] as? Int == 1 && $0["kind"] as? String == "diagnostic" })
    }

    @Test("Text that isn't JSON is reported with line and column")
    func syntax() async {
        let messages = await dgc("check", "-", "--language=diagram", "--diagnostics=json", input: "{\n  \"version\": 1,,\n}").messages
        #expect(messages.first?["line"] as? Int == 2)
        #expect(messages.first?["column"] != nil)
    }

    @Test("A document is projected to the source of an engine")
    func source() async throws {
        let call = await dgc("project", "-", "--engine", "vega-lite", "--source-only", input: sales)
        #expect(call.status == .success, "\(call.errors)")
        #expect(try JSONSerialization.jsonObject(with: call.output) is [String: Any])
        // The extension of a source is no drawing format.
        let file = temporaryFile("sales.vl.json")
        defer { try? FileManager.default.removeItem(atPath: file) }
        #expect(await dgc("project", "-", "--engine", "vega-lite", "--source-only", "--output", file, input: sales).status == .success)
        #expect(try Data(contentsOf: URL(fileURLWithPath: file)) == call.output)
    }

    @Test("Files that can't be read or written end with 7")
    func files() async {
        #expect(await dgc("check", "/none/sales.json").status == .inputOutput)
        #expect(await dgc("document", type, "-o", "/none/sales.json").errors == "/none/sales.json: no such file or directory\n")
        #expect(await dgc("document", type, "-o", "/dev/null").status == .success)
        #expect((try? FileManager.default.attributesOfItem(atPath: "/dev/null")[.type] as? FileAttributeType) == .typeCharacterSpecial)
    }

    @Test("A failed run leaves an existing file as it was")
    func failure() async throws {
        let file = temporaryFile("kept.svg")
        defer { try? FileManager.default.removeItem(atPath: file) }
        try Data("kept".utf8).write(to: URL(fileURLWithPath: file))
        #expect(await dgc("project", "-", "--output", file, input: sales.replacingOccurrences(of: "\"region\", \"value\"", with: "\"none\", \"value\"")).status == .negative)
        #expect(try String(contentsOf: URL(fileURLWithPath: file), encoding: .utf8) == "kept")
    }

    #if os(Linux)
    @Test("Without a renderer a drawing ends with 3")
    func unavailable() async {
        let file = temporaryFile("flow.mmd")
        defer { try? FileManager.default.removeItem(atPath: file) }
        try? Data("flowchart LR\n  A --> B\n".utf8).write(to: URL(fileURLWithPath: file))
        for call in [await dgc("render", file), await dgc("check", file), await dgc("render", "-", "--language", "mermaid", input: "flowchart LR"),
                     await dgc("project", "-", input: sales)] {
            #expect(call.status == .unavailable, "\(call.errors)")
        }
    }
    #else
    @Test("A drawing carries its source, and the source comes back")
    func drawing() async throws {
        let drawn = await dgc("render", "-", "--language", "mermaid", "--format", "svg", "--embed-source", input: "flowchart LR\n  A --> B\n")
        #expect(drawn.status == .success, "\(drawn.errors)")
        #expect(await dgc("source", "-", input: drawn.text).text == "flowchart LR\n  A --> B\n")
        #expect(await dgc("check", "-", "--language", "mermaid", input: "flowchart LR\n  A --> B\n").output.isEmpty)
        #expect(await dgc("check", "-", "--language", "mermaid", input: "flowchart LR\n  A --").status == .negative)
        #expect(await dgc("project", "-", input: sales).output.starts(with: Data("%PDF-".utf8)))
    }
    #endif
}
