// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramPreparation
import DiagramProfiles
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
import JSON

/// Sends documents along the routes of a composition and writes down what each step did.
///
/// It decides nothing itself: every state comes from a call that a host makes too. The registry is injected, so the
/// tests can leave a backend out or put a wrong one in.
@MainActor
public final class ProfileProbe {
    /// One fixture on one engine, before anything ran.
    public struct Case: Hashable, Sendable {
        public var type: String
        public var engine: String
        public var fixture: String
    }

    let projector: Projector
    let runtime: DiagramRuntime
    let catalogue: DiagramCatalogue
    let options: [String: [OptionFixture]]
    /// The words that the example of a type has to show.
    let exampleShows: [String: [String]]
    /// Source digests of the examples, to tell whether an option changed anything.
    private var plain: [String: String] = [:]

    /// The formats a drawing is read in. PNG is made from the PDF.
    public static let formats = ["pdf", "png", "svg"]
    /// Languages whose engines draw glyphs as shapes.
    static let outlined: Set<String> = ["temporal", "typography"]

    public init(projector: Projector, runtime: DiagramRuntime, catalogue: DiagramCatalogue, fixtures: FixtureFile) throws {
        self.projector = projector
        self.runtime = runtime
        self.catalogue = catalogue
        options = Dictionary(grouping: fixtures.fixtures, by: \.type)
        exampleShows = Dictionary(fixtures.controls.compactMap { control in control.exampleShows.map { (control.type, $0) } }, uniquingKeysWith: +)
        var seen: Set<Case> = []
        for fixture in fixtures.fixtures {
            guard catalogue.types.contains(where: { $0.description == fixture.type }) else { throw FixtureError("\(fixture.id): the catalogue has no type \(fixture.type)") }
            guard seen.insert(Case(type: fixture.type, engine: "", fixture: fixture.id)).inserted else { throw FixtureError("\(fixture.type) has \(fixture.id) twice") }
            // Values are never declared additive without a reason.
            guard fixture.set[OptionFixture.additive] != .bool(true) || fixture.basis?.isEmpty == false else { throw FixtureError("\(fixture.id) of \(fixture.type) adds up without a basis") }
        }
        for control in fixtures.controls {
            for member in control.cases where member.fixture != Fixture.example && !seen.contains(Case(type: control.type, engine: "", fixture: member.fixture)) {
                throw FixtureError("\(control.id) has no case \(member.fixture)")
            }
        }
    }

    /// Every case, in one order on every platform: the example on each engine that draws or shows the type, and the
    /// computation and the options on each engine with a recipe.
    public func cases() -> [Case] {
        catalogue.types.sorted { $0.description < $1.description }.flatMap { type -> [Case] in
            let key = type.description
            let recipes = ProfileSelector(key).map(projector.engines(for:)) ?? []
            let shown = projector.catalog.realizations.filter { $0.type.description == key }.map(\.engine)
            let fixtures = [Fixture.example] + (catalogue.computations[type] == nil ? [] : [Fixture.computation]) + (options[key] ?? []).map(\.id).sorted()
            return Set(recipes + shown).sorted().flatMap { engine in
                (recipes.contains(engine) ? fixtures : [Fixture.example]).map { Case(type: key, engine: engine, fixture: $0) }
            }
        }
    }

    public func header(shard: Int = 1, shards: Int = 1, renders: Bool = true) -> RunHeader {
        #if arch(arm64)
        let architecture = "arm64"
        #else
        let architecture = "x86_64"
        #endif
        let backends = projector.catalog.engines.compactMap { engine -> RunHeader.Backend? in
            guard let language = engine.language else { return nil }
            let capability = runtime.capabilities.first { $0.language == language }
            var backend = RunHeader.Backend(
                engine: engine.id, language: language.id, package: capability?.package ?? "",
                platforms: capability?.platforms.map(\.rawValue).sorted() ?? [],
                formats: capability.map { $0.outputs.map(\.rawValue) + ($0.outputs.contains(.pdf) ? ["png"] : []) }?.sorted() ?? [])
            switch runtime.availability(of: language) {
            case .available(let descriptor): backend.version = descriptor.engineVersion
            case .unavailable(let reason): backend.unavailable = Self.step(reason).code
            }
            return backend
        }
        return RunHeader(platform: DiagramPlatform.current.rawValue, architecture: architecture,
                         catalogueTypes: catalogue.types.map(\.description).sorted(), backends: backends.sorted { $0.engine < $1.engine },
                         labels: Dictionary(projector.catalog.engines.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a }),
                         shard: shard, shards: shards, renders: renders)
    }

    // MARK: - One case

    public func observe(_ test: Case, renders: Bool = true) async -> Observation {
        var found = Observation(type: test.type, engine: test.engine, fixture: test.fixture)
        /// Steps after one that didn't pass.
        func stop(after step: String) -> Observation {
            let blocked = Step(.blocked, step)
            for path in [\Observation.contract, \.preparation, \.selection, \.projection, \.backend] where found[keyPath: path].state == .notRun {
                found[keyPath: path] = blocked
            }
            if found.outputs.isEmpty { found.outputs = Self.formats.map { Output(format: $0, step: blocked) } }
            return found
        }

        // Contract
        guard let selector = ProfileSelector(test.type), let specimen = projector.catalog.specimens(for: selector).first else {
            found.contract = Step(.unsupported, "unknownSelector", "This version doesn't have the type.")
            return stop(after: "contract")
        }
        var fixture: Fixture
        do {
            switch test.fixture {
            case Fixture.example:
                fixture = try .example(specimen)
                fixture.shows = exampleShows[test.type] ?? []
            case Fixture.computation:
                guard let type = DiagramType(test.type), let computation = catalogue.computations[type] else { throw FixtureError("\(test.type) has no computation") }
                fixture = try .computation(computation)
            default:
                guard let option = options[test.type]?.first(where: { $0.id == test.fixture }) else { throw FixtureError("\(test.type) has no fixture \(test.fixture)") }
                fixture = try .option(option, of: specimen)
            }
            found.fixtureDigest = digest(try fixture.document.text(indentation: nil))
        } catch {
            found.contract = Self.step(error)
            return stop(after: "contract")
        }

        // Preparation comes before the rest of the contract can be checked: raw rows aren't the rows of the contract.
        var document = fixture.document
        // Neither are the entries behind "Other", which only the preparation gathers.
        if document.prepare == nil && document.projection.others == nil {
            found.preparation = Step(.notNeeded)
        } else {
            do {
                let prepared = try projector.prepare(document)
                document = prepared.document
                let isTraced = fixture.document.prepare == nil || prepared.computation?.table.rows.contains { !$0.sourceRows.isEmpty } == true
                found.preparation = isTraced && document.prepare == nil ? Step(.passed) : Step(.failed, "untracedRows", "The computed rows name no rows of the source.")
            } catch {
                found.preparation = Self.step(error)
            }
            guard found.preparation.state == .passed else { return stop(after: "preparation") }
        }
        let resolved: ResolvedDocument
        do {
            resolved = try projector.resolve(document)
            found.unresolvedInputs = resolved.unused.map { Note(code: $0.rule, path: $0.path, message: $0.message) }
            found.additive = resolved.input.qualifications.additive
            (found.contract, found.violations) = check(resolved.input, specimen: specimen)
        } catch {
            found.contract = Self.step(error)
        }
        guard found.contract.state == .passed, let input = (try? projector.resolve(document))?.input else { return stop(after: "contract") }

        // Selection: what a host is offered for these data.
        let dataset = Dataset(data: input.data, context: input.context, qualifications: input.qualifications, precision: input.precision)
        let candidate = projector.select(dataset, among: [selector], support: RenderSupport(runtime: runtime)).candidate(selector)
        found.suitability = candidate?.suitability.rawValue
        let isOffered = candidate?.routes.contains { $0.engine == test.engine } == true
        found.selection = switch (candidate?.suitability, isOffered) {
        case (nil, _): Step(.failed, "noCandidate", "The selection leaves the type out.")
        case (_, false): Step(.unsupported, "noRecipe", "No recipe turns the contract into a source of this engine.")
        case (.unsuitable?, _): Step(.refused, "unsuitable", candidate?.violations.map(\.description).joined(separator: " "))
        default: Step(.passed)
        }

        // Projection
        let projection: Projection
        do {
            projection = try await projector.project(input, engine: test.engine)
        } catch {
            found.projection = Self.step(error)
            found.omittedOptions = Self.refusedOptions(error)
            return stop(after: "projection")
        }
        let language = projection.request.language
        found.usedEngine = projector.catalog.engine(for: language)?.id
        found.sourceDigest = Self.sourceDigest(projection)
        found.defaults = projection.defaultedParameters
        found.unresolvedInputs += projection.openQuestions.map { Note(code: $0.kind.rawValue, path: $0.path, message: $0.message) }
        found.omittedOptions = projection.leftOut.map(Self.omitted)
        guard found.usedEngine == test.engine, projection.engine == test.engine else {
            found.projection = Step(.failed, "wrongEngine", "The request is for \(language), which is \(found.usedEngine ?? "no engine of the catalogue").")
            return stop(after: "projection")
        }
        found.projection = Step(.passed)
        if !fixture.uses.isEmpty {
            // An option that changes nothing has to be named. So has one that the engine doesn't know.
            let named = found.omittedOptions.map(\.option) + found.unresolvedInputs.map { $0.path.replacing(/\[\d+\]/, with: "/*").replacing(".", with: "/") }
            let lost = fixture.uses.filter { use in !named.contains { $0 == use || $0.hasPrefix(use + "=") || use.hasPrefix($0 + "/") } }
            if !lost.isEmpty, let example = await plainDigest(specimen, engine: test.engine), example == found.sourceDigest {
                found.projection = Step(.failed, "optionLost", "The source is the same without \(lost.joined(separator: ", ")), and nothing says so.")
                return stop(after: "projection")
            }
        }

        // Backend
        let descriptor: DiagramEngineDescriptor
        switch runtime.availability(of: language) {
        case .available(let linked):
            descriptor = linked
            found.backend = Step(.passed)
            found.backendVersion = linked.engineVersion
        case .unavailable(let reason):
            found.backend = Self.step(reason)
            return stop(after: "backend")
        }
        let offered = runtime.capabilities.first { $0.language == language }?.outputs ?? [.pdf]
        func makes(_ format: String) -> Bool { offered.contains { $0.rawValue == (format == "png" ? "pdf" : format) } }
        func outputs(_ step: Step) -> [Output] {
            Self.formats.map { Output(format: $0, step: makes($0) ? step : Step(.unsupported, "formatNotOffered", "\(descriptor.displayName) makes no \($0.uppercased()).")) }
        }
        guard renders else {
            found.outputs = outputs(Step(.notRun))
            return found
        }

        // Output
        do {
            let artwork = try await runtime.render(projection.request)
            guard artwork.language == language, Self.release(artwork.engineVersion) == Self.release(descriptor.engineVersion) else {
                found.usedEngine = projector.catalog.engine(for: artwork.language)?.id
                found.outputs = outputs(Step(.failed, "wrongEngine", "\(artwork.engineVersion) drew it, not \(descriptor.engineVersion)."))
                return found
            }
            found.backendVersion = artwork.engineVersion
            let check = DrawingCheck(labels: Self.labels(input, specimen: specimen), shows: fixture.shows, hides: fixture.hides,
                                     isNamed: !found.omittedOptions.isEmpty, isOutlined: Self.outlined.contains(language.id))
            found.outputs = outputs(Step(.passed)).map { $0.step.state == .passed ? check.output($0.format, of: artwork) : $0 }
        } catch let error as DiagramRenderError {
            let step = switch error.failure {
            case .unavailable(_, let reason): Self.step(reason)
            case .invalidInput(let error): Step(.refused, "backendRefused", error.description)
            case .backendFailure(let message): Step(.failed, "backendFailure", message)
            }
            found.outputs = outputs(step)
        } catch {
            found.outputs = outputs(Step(.failed, "backendFailure", "\(error)"))
        }
        return found
    }

    // MARK: - Steps

    /// The version without what follows a `+`, where a backend may name the engines that it can nest. A drawing without
    /// nested diagrams doesn't have that part, and it is the same engine all the same.
    static func release(_ version: String) -> Substring { version.prefix { $0 != "+" } }

    private func check(_ input: ExactProjectionInput, specimen: Specimen) -> (Step, [Note]) {
        func lowered(_ value: JSON?, _ name: String) -> JSONValue? { value.map { ExactPayload.lower($0, at: name).value } }
        let data = lowered(input.data, "data") ?? .null, context = lowered(input.context, "context"), parameters = lowered(input.parameters, "parameters")
        let schema = projector.catalog.validate(data: data, context: context, parameters: parameters, for: specimen)
        guard schema.isEmpty else {
            return (Step(.refused, "invalidPayload", schema.map(\.description).joined(separator: " ")), schema.map { Note(code: "schema", path: $0.path, message: $0.message) })
        }
        let rules = projector.catalog.checkSemantics(data: data, context: context, parameters: parameters, qualifications: input.qualifications, for: specimen).violations
        guard !rules.isEmpty else { return (Step(.passed), []) }
        return (Step(.refused, "semanticViolations", rules.map(\.description).joined(separator: " ")), rules.map { Note(code: $0.kind.rawValue, path: $0.path, message: $0.message) })
    }

    private func plainDigest(_ specimen: Specimen, engine: String) async -> String? {
        let key = "\(specimen.selector) \(engine)"
        if let known = plain[key] { return known }
        guard let document = try? Fixture.example(specimen).document, let projection = try? await projector.project(document, engine: engine) else { return nil }
        plain[key] = Self.sourceDigest(projection)
        return plain[key]
    }

    static func sourceDigest(_ projection: Projection) -> String {
        let size = projection.request.chartSize.map { "\($0.width) \($0.height)" } ?? ""
        return digest("\(projection.request.language.id)\n\(size)\n\(projection.request.source)")
    }

    /// Up to twelve names from the rows. A drawing may shorten or skip some of them, but not all.
    static func labels(_ input: ExactProjectionInput, specimen: Specimen) -> [String] {
        let names = specimen.input.roles.filter { $0.kind == .dimension }.map(\.name)
        var found: [String] = []
        for row in input.data.arrayValue ?? [] {
            for name in names {
                guard let text = row[name]?.stringValue, text.count > 1, text.contains(where: \.isLetter), !found.contains(text) else { continue }
                found.append(text)
                if found.count == 12 { return found }
            }
        }
        return found
    }

    static func step(_ reason: DiagramUnavailability) -> Step {
        switch reason {
        case .unsupportedPlatform: Step(.unsupported, "unsupportedPlatform", reason.description)
        case .notRegistered: Step(.unsupported, "notRegistered", reason.description)
        case .notLinked: Step(.blocked, "notLinked", reason.description)
        }
    }

    /// The case of an error is its code, so a case that a later version adds has one too.
    static func step(_ error: any Error) -> Step {
        let text = "\(error)"
        switch error {
        case is ProjectionError:
            let code = String(text.prefix { $0 != "(" })
            return switch code {
            case "noRecipe": Step(.unsupported, code, "No recipe turns the contract into a source of this engine.")
            case "unknownSelector", "engineHasNoLanguage": Step(.unsupported, code, text)
            case "template", "missingResource", "missingStyleRole", "unknownProfile": Step(.failed, code, text)
            default: Step(.refused, code, message(of: error) ?? text)
            }
        case let error as DiagramDocumentError: return Step(.refused, error.findings.first?.rule ?? "document", error.description)
        case is ExactPayloadError: return Step(.refused, "precision", text)
        default: return Step(.failed, error is FixtureError ? "fixture" : "error", text)
        }
    }

    private static func message(of error: any Error) -> String? {
        guard let error = error as? ProjectionError else { return nil }
        return switch error {
        case .invalidPayload(let found): found.map(\.description).joined(separator: " ")
        case .semanticViolations(let found): found.map(\.description).joined(separator: " ")
        case .optionsNotDrawn(let found): found.map(\.description).joined(separator: " ")
        case .additionNotDrawn(let name, let engine, let engines): "\(engine) can't draw \(name)." + (engines.isEmpty ? "" : " \(engines.joined(separator: " or ")) can.")
        case .additionNotAccepted(let name, let specimen): "\(specimen) takes no \(name)."
        default: nil
        }
    }

    static func omitted(_ finding: OptionFinding) -> OmittedOption {
        OmittedOption(option: finding.option, path: finding.path, effect: finding.effect.rawValue, message: finding.message, engines: finding.engines)
    }

    static func refusedOptions(_ error: any Error) -> [OmittedOption] {
        switch error {
        case ProjectionError.optionsNotDrawn(let found): found.map(omitted)
        case ProjectionError.additionNotDrawn(let name, _, let engines):
            [OmittedOption(option: name, path: name, effect: "refused", message: "This engine can't draw it.", engines: engines)]
        default: []
        }
    }
}
