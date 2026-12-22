import DiagramCatalog
import DiagramEngines
import DiagramProjection
import DiagramRuntime
import Foundation

let rows = try String(contentsOfFile: "data.json", encoding: .utf8)
let context = try String(contentsOfFile: "context.json", encoding: .utf8)

// The engine cannot see from the numbers that they may be summed. You say so.
let dataset = try Dataset(data: rows, context: context,
                          qualifications: DataQualifications(additive: true))
let projector = try Projector.bundled()
let runtime = DiagramRuntime.standard()

for view in ["grouped-column", "stacked-absolute-column"] {
    let profile = ProfileSelector("keyed-measures/bar/\(view)")!
    // Validates the rows, then writes a Vega-Lite specification in a theme.
    let projection = try await projector.project(dataset, as: profile, engine: "vega-lite",
                                                 theme: ["theme": "editorial"])
    let artwork = try await runtime.render(projection.request)

    try artwork.pdf.write(to: URL(fileURLWithPath: "\(view).pdf"))
    if let svg = artwork.svg {
        try Data(svg.utf8).write(to: URL(fileURLWithPath: "\(view).svg"))
    }
    print("\(view): \(artwork.width) × \(artwork.height) pt, drawn by \(artwork.engineVersion)")
}
