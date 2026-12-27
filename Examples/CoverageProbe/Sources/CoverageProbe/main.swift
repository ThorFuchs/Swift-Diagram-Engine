// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramEngines
import DiagramProfiles
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
import ProfileCoverage

// CoverageProbe --fixtures <file> --output <file.jsonl> [--shard 2/8] [--type <model/family/profile>,…] [--engine <id>,…]
//               [--no-render] [--render-timeout <seconds>] [--time-limit <seconds>]
// One line for the run, one for each fixture on each engine, and a last one with their number. A file without its last
// line, or a run that reached its time limit, is incomplete; what is missing counts as not run.

var values: [String: String] = [:], renders = true
var arguments = CommandLine.arguments.dropFirst()
func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    exit(2)
}
while let argument = arguments.popFirst() {
    if argument == "--no-render" { renders = false; continue }
    guard ["--fixtures", "--output", "--shard", "--type", "--engine", "--render-timeout", "--time-limit"].contains(argument), let value = arguments.popFirst() else {
        fail("unknown or incomplete argument \(argument)")
    }
    values[argument] = value
}
guard let fixtures = values["--fixtures"], let output = values["--output"] else { fail("give --fixtures and --output") }
let part = (values["--shard"] ?? "1/1").split(separator: "/").compactMap { Int($0) }
guard part.count == 2, part[1] > 0, (1...part[1]).contains(part[0]) else { fail("--shard takes K/N with K from 1 to N") }

let runtime = DiagramRuntime(registry: .standard(), capabilities: DiagramRegistry.standardCapabilities,
                             cacheLimits: .init(count: 1, cost: 1 << 20), maximumConcurrentRenders: 1,
                             renderTimeout: .seconds(Int(values["--render-timeout"] ?? "") ?? 60))
let probe = try ProfileProbe(projector: .bundled(), runtime: runtime, catalogue: .bundled(),
                             fixtures: JSONDecoder().decode(FixtureFile.self, from: Data(contentsOf: URL(filePath: fixtures))))
let types = values["--type"].map { Set($0.split(separator: ",").map(String.init)) }
let engines = values["--engine"].map { Set($0.split(separator: ",").map(String.init)) }
// Every Nth case goes into the same part, whatever else is chosen, so parts of one set never overlap.
let cases = probe.cases().enumerated().filter { $0.offset % part[1] == part[0] - 1 }.map(\.element)
    .filter { types?.contains($0.type) ?? true && engines?.contains($0.engine) ?? true }

guard FileManager.default.createFile(atPath: output, contents: nil), let file = FileHandle(forWritingAtPath: output) else { fail("can't write \(output)") }
let encoder = JSONEncoder()
encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
func write(_ value: some Encodable) throws {
    try file.write(contentsOf: encoder.encode(value) + Data("\n".utf8))
}
let clock = ContinuousClock(), start = clock.now
let limit = values["--time-limit"].flatMap(Double.init).map { Duration.seconds($0) }
try write(probe.header(shard: part[0], shards: part[1], renders: renders))
var count = 0
for test in cases {
    if let limit, clock.now - start > limit {
        print("time limit reached: \(count) of \(cases.count) cases in part \(part[0]) of \(part[1])")
        exit(3)
    }
    try write(await probe.observe(test, renders: renders))
    count += 1
}
let spent = clock.now - start
try write(RunEnd(observations: count, seconds: Double(spent.components.seconds)))
print("\(count) cases in part \(part[0]) of \(part[1]), \(DiagramPlatform.current)")
