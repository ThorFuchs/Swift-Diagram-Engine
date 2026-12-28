// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
import Testing
@testable import ProfileCoverage

private let projector = Result { try Projector.bundled() }
private let key = "keyed-measures/bar/grouped-column", points = "role-structured/argument/equal-points"

/// A backend that answers every request with one drawing.
@MainActor private final class Stub: DiagramEngine {
    let make: (DiagramRequest) throws -> DiagramArtwork
    init(_ make: @escaping (DiagramRequest) throws -> DiagramArtwork) { self.make = make }
    func render(_ request: DiagramRequest) async throws -> DiagramArtwork { try make(request) }
}

/// The probe says what happened, also where a backend, a recipe or a drawing is wrong.
@MainActor @Suite struct ProfileProbeTests {
    static let sound = #"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 640 360"><rect x="0" y="0" width="9" height="9"/><text x="1" y="1">North</text></svg>"#

    private func probe(_ registrations: [DiagramRegistry.Registration] = [], capabilities: [BackendCapability] = [], projector own: Projector? = nil,
                       fixtures: [OptionFixture] = []) throws -> ProfileProbe {
        try ProfileProbe(projector: own ?? projector.get(), runtime: DiagramRuntime(registry: DiagramRegistry(registrations), capabilities: capabilities),
                         catalogue: .bundled(), fixtures: FixtureFile(fixtures: fixtures))
    }

    private func capability(_ platforms: [DiagramPlatform], _ outputs: [DiagramOutput] = [.pdf, .svg]) -> BackendCapability {
        BackendCapability(language: .vegaLite, displayName: "Vega-Lite", package: "Swift-Vega-Lite", platforms: platforms, outputs: outputs,
                          supportsDarkAppearance: true, sourceFormat: .json)
    }

    private func vega(_ make: @escaping @MainActor @Sendable (DiagramRequest) throws -> DiagramArtwork) -> DiagramRegistry.Registration {
        .init(descriptor: .init(language: .vegaLite, displayName: "Vega-Lite", engineVersion: "stub.1", upstreamVersion: "1", package: "Stub",
                                fenceNames: ["vega-lite"], fileExtensions: ["vl.json"], sourceFormat: .json, maximumSourceLength: 1 << 20)) { Stub(make) }
    }

    private func svg(_ text: String, version: String = "stub.1", language: DiagramLanguage = .vegaLite) -> @MainActor @Sendable (DiagramRequest) throws -> DiagramArtwork {
        { _ in DiagramArtwork(language: language, pdf: Data(), svg: text, width: 640, height: 360, engineVersion: version) }
    }

    private func drawing(_ make: @escaping @MainActor @Sendable (DiagramRequest) throws -> DiagramArtwork) async throws -> Output {
        let found = try await probe([vega(make)], capabilities: [capability([.current])]).observe(.init(type: key, engine: "vega-lite", fixture: "example"))
        return try #require(found.outputs.first { $0.format == "svg" })
    }

    // MARK: Cases

    @Test func theCasesHaveEachRouteOnce() throws {
        let cases = try probe().cases()
        #expect(Set(cases).count == cases.count)
        let own = try probe(), types = Set(own.catalogue.types.map(\.description))
        let routes = own.projector.catalog.realizations.filter { types.contains($0.type.description) }.map { "\($0.type) \($0.engine)" }
        #expect(Set(cases.map { "\($0.type) \($0.engine)" }) == Set(routes))
        #expect(cases.count { $0.fixture == "computation" } >= 39)
    }

    @Test func aWrongFixtureIsAnError() throws {
        let icon = OptionFixture(id: "a", type: points, uses: [], set: [:])
        #expect(throws: FixtureError.self) { try probe(fixtures: [icon, icon]) }
        #expect(throws: FixtureError.self) { try probe(fixtures: [OptionFixture(id: "a", type: "no/such/type", uses: [], set: [:])]) }
    }

    @Test func aFixtureThatFitsNowhereFails() async throws {
        let found = try await probe(fixtures: [OptionFixture(id: "a", type: points, uses: [], set: ["/source/rows/99/icon": .string("users")])])
            .observe(.init(type: points, engine: "composition-graphics", fixture: "a"))
        #expect(found.contract.state == .failed && found.contract.code == "fixture")
    }

    // MARK: Control groups

    @Test func aSumNeedsAReason() throws {
        let sum = OptionFixture(id: "sum", type: key, uses: [], set: [OptionFixture.additive: .bool(true)])
        #expect(throws: FixtureError.self) { try probe(fixtures: [sum]) }
        var reasoned = sum
        reasoned.basis = "Each sale is counted once."
        _ = try probe(fixtures: [reasoned])
        let group = Control(id: "a", type: key, input: "qualifications.additive", judgement: "", cases: [.init(fixture: "gone", role: "positive")])
        #expect(throws: FixtureError.self) { try ProfileProbe(projector: projector.get(), runtime: DiagramRuntime(registry: DiagramRegistry([]), capabilities: []),
                                                              catalogue: .bundled(), fixtures: FixtureFile(fixtures: [], controls: [group])) }
    }

    /// Nobody said it, somebody denied it, somebody confirmed it.
    @Test func eachAnswerAboutTheSumHasItsOwnResult() async throws {
        let type = "keyed-measures/bar/stacked-absolute-column"
        let own = try probe(fixtures: [OptionFixture(id: "yes", type: type, uses: [], set: [OptionFixture.additive: .bool(true)], basis: "One supply each."),
                                       OptionFixture(id: "no", type: type, uses: [], set: [OptionFixture.additive: .bool(false)])])
        let path = "qualifications.additive"
        let open = await own.observe(.init(type: type, engine: "vega-lite", fixture: "example"))
        #expect(open.additive == nil && open.suitability == "needsInformation" && open.projection.state == .passed && open.unresolvedInputs.map(\.path).contains(path))
        let yes = await own.observe(.init(type: type, engine: "vega-lite", fixture: "yes"))
        #expect(yes.additive == true && yes.suitability == "suitable" && yes.projection.state == .passed && !yes.unresolvedInputs.map(\.path).contains(path))
        #expect(yes.sourceDigest == open.sourceDigest)
        let no = await own.observe(.init(type: type, engine: "vega-lite", fixture: "no"))
        #expect(no.additive == false && no.contract.state == .refused && no.violations.map(\.path) == [path] && no.violations.first?.code == "notAdditive")
    }

    /// The entries behind "Other" aren't in the contract before the preparation, though the document computes nothing else.
    @Test func smallMembersAreGatheredFirst() async throws {
        let type = "keyed-measures/composition/radial-part-to-whole"
        let own = try probe(fixtures: [OptionFixture(id: "others", type: type, uses: [], set: ["/projection/others": .object(["max": .number(2)]), OptionFixture.additive: .bool(true)],
                                                     basis: "Each vote was cast for one party.")])
        let whole = await own.observe(.init(type: type, engine: "vega-lite", fixture: "example"))
        let gathered = await own.observe(.init(type: type, engine: "vega-lite", fixture: "others"))
        #expect(whole.preparation.state == .notNeeded)
        #expect(gathered.preparation.state == .passed && gathered.contract.state == .passed && gathered.additive == true)
        #expect(gathered.projection.state == .passed && gathered.sourceDigest != whole.sourceDigest)
    }

    @Test func aMemberCanBeLeftOut() async throws {
        let type = "indexed-series/timeline/ordered-event-timeline"
        let bare = OptionFixture(id: "bare", type: type, uses: [], set: [:], remove: (0..<6).map { "/source/rows/\($0)/section" })
        let own = try probe(fixtures: [bare, OptionFixture(id: "gone", type: type, uses: [], set: [:], remove: ["/source/rows/0/no-such-member"])])
        let without = await own.observe(.init(type: type, engine: "mermaid", fixture: "bare")), with = await own.observe(.init(type: type, engine: "mermaid", fixture: "example"))
        #expect(without.projection.state == .passed && without.sourceDigest != with.sourceDigest)
        #expect(await own.observe(.init(type: type, engine: "mermaid", fixture: "gone")).contract.code == "fixture")
    }

    @Test func wordsAndLayersAreCounted() {
        let text = #"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 640 360"><g data-layer="land"><path d="M0 0"/></g><g data-layer="outlines"><path d="M0 0"/><g><path d="M1 1"/></g></g><text>North Harvest</text></svg>"#
        func read(_ shows: [String], _ hides: [String] = [], isNamed: Bool = false) -> Output {
            DrawingCheck(labels: ["North"], shows: shows, hides: hides, isNamed: isNamed, isOutlined: false)
                .svg(DiagramArtwork(language: .vegaLite, pdf: Data(), svg: text, width: 640, height: 360, engineVersion: "1"))
        }
        #expect(read([]).layers == ["land": 1, "outlines": 2] && read([]).elements == 4)
        #expect(read(["Harvest"]).wordsFound == 1 && read(["Harvest"]).step.state == .passed)
        #expect(read(["Harvest", "Sowing"]).step.code == "optionNotVisible")
        // What the projection has named as left out may be missing. A value that was replaced may never be there.
        #expect(read(["Sowing"], isNamed: true).step.state == .passed && read(["Sowing"], isNamed: true).wordsFound == 0)
        #expect(read([], ["Harvest"], isNamed: true).step.code == "staleValue")
    }

    // MARK: Missing routes and backends

    @Test func anEngineWithoutARecipeIsNotReplaced() async throws {
        let found = try await probe().observe(.init(type: key, engine: "antv-g2", fixture: "example"))
        #expect(found.contract.state == .passed && found.preparation.state == .notNeeded)
        #expect(found.selection.code == "noRecipe" && found.projection == Step(.unsupported, "noRecipe", found.projection.message))
        #expect(found.usedEngine == nil && found.outputs.allSatisfy { $0.step == Step(.blocked, "projection") })
    }

    @Test func aMissingBackendIsNamed() async throws {
        let test = ProfileProbe.Case(type: key, engine: "vega-lite", fixture: "example")
        let elsewhere = try await probe(capabilities: [capability(DiagramPlatform.allCases.filter { $0 != .current })]).observe(test)
        #expect(elsewhere.projection.state == .passed && elsewhere.backend.state == .unsupported && elsewhere.backend.code == "unsupportedPlatform")
        let left = try await probe(capabilities: [capability([.current])]).observe(test)
        #expect(left.backend.state == .blocked && left.backend.code == "notLinked")
        let unknown = try await probe().observe(test)
        #expect(unknown.backend.state == .unsupported && unknown.backend.code == "notRegistered")
        for found in [elsewhere, left, unknown] { #expect(found.outputs.map(\.step) == Array(repeating: Step(.blocked, "backend"), count: 3)) }
    }

    @Test func withoutDrawingNothingIsClaimed() async throws {
        let found = try await probe([vega(svg(Self.sound))], capabilities: [capability([.current], [.pdf])])
            .observe(.init(type: key, engine: "vega-lite", fixture: "example"), renders: false)
        #expect(found.backend.state == .passed)
        #expect(found.outputs.map(\.step.state) == [.notRun, .notRun, .unsupported])
    }

    // MARK: Preparation

    @Test func rawRowsAreComputedFirst() async throws {
        let type = "graphs/network/weighted-adjacency-matrix"
        let engine = try #require(projector.get().engines(for: ProfileSelector(type)!).first)
        let found = try await probe().observe(.init(type: type, engine: engine, fixture: "computation"))
        #expect(found.preparation.state == .passed && found.contract.state == .passed && found.projection.state == .passed)
    }

    // MARK: Options

    @Test func anOptionThatNobodyDrawsFails() async throws {
        let ranked = OptionFixture(id: "ranked", type: points, uses: ["context/ranked"], set: ["/source/context/ranked": .bool(true)])
        let test = ProfileProbe.Case(type: points, engine: "composition-graphics", fixture: "ranked")
        // The bundled recipe draws it, or names it.
        let own = try await probe(fixtures: [ranked]).observe(test)
        #expect(own.projection.state == .passed || own.omittedOptions.map(\.option) == ["context/ranked"])
        // Nobody checks a recipe of one's own, so only the source shows that it says nothing of the option.
        var forgetful = try projector.get()
        forgetful.recipes.add(try Recipe(specimen: "equal-points", engine: "composition-graphics", source: "{{ data | to_json }}"))
        let lost = try await probe(projector: forgetful, fixtures: [ranked]).observe(test)
        #expect(lost.projection.state == .failed && lost.projection.code == "optionLost")
    }

    @Test func aRefusedAdditionNamesTheEnginesThatDrawIt() async throws {
        let line = OptionFixture(id: "break", type: key, uses: ["presentation/valueBreak"], set: ["/presentation/valueBreak": .object(["from": .number(5.5), "to": .number(8)])])
        let found = try await probe(fixtures: [line]).observe(.init(type: key, engine: "vega-lite", fixture: "break"))
        #expect(found.projection.state == .refused && found.projection.code == "additionNotDrawn")
        #expect(found.omittedOptions.first?.engines == ["chart-graphics"] && found.usedEngine == nil)
    }

    // MARK: Drawings

    @Test func aSoundDrawingPasses() async throws {
        let output = try await drawing(svg(Self.sound))
        #expect(output.step.state == .passed && output.labelsFound == 1 && output.elements == 2 && output.width == 640)
    }

    @Test func anotherEngineIsNotCredited() async throws {
        let other = try await probe([vega(svg(Self.sound, language: .echarts))], capabilities: [capability([.current])])
            .observe(.init(type: key, engine: "vega-lite", fixture: "example"))
        #expect(other.usedEngine == "echarts" && other.outputs.allSatisfy { $0.step.state == .failed && $0.step.code == "wrongEngine" })
        #expect(try await drawing(svg(Self.sound, version: "stub.2")).step.code == "wrongEngine")
        // What a version says after a plus sign is no other engine.
        #expect(try await drawing(svg(Self.sound, version: "stub.1+engines.1")).step.state == .passed)
    }

    @Test(arguments: [
        ("<svg", "undecodable", StepState.failed), ("<html/>", "undecodable", .failed),
        (#"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 640 360"><defs><path d="M0 0"/><rect/></defs></svg>"#, "blank", .failed),
        (#"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 640 360"><path d="M0 NaN"/><text>North</text></svg>"#, "invalidNumber", .failed),
        (#"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 640 640"><path d="M0 0"/><text>North</text></svg>"#, "wrongSize", .failed),
        (#"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 640 360"><path d="M0 0"/><title>North</title><text>Zq9</text></svg>"#, "noLabelFound", .unknown),
    ])
    func aPoorDrawingDoesNotPass(source: String, code: String, state: StepState) async throws {
        let output = try await drawing(svg(source))
        #expect(output.step.code == code && output.step.state == state)
    }

    @Test func aRefusingBackendAndAFailingOneDiffer() async throws {
        #expect(try await drawing { _ in throw DiagramError.invalidOptions("no") }.step.state == .refused)
        #expect(try await drawing { _ in throw DiagramError.engine("no") }.step.code == "backendFailure")
    }

    @Test func aPictureOfOneColourIsBlank() {
        #expect(DrawingCheck.ink(Data(repeating: 255, count: 4000)) == 0)
        #expect(DrawingCheck.ink(Data(repeating: 255, count: 3600) + Data(repeating: 0, count: 400)) == 0.1)
    }
}
