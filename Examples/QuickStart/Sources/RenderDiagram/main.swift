import DiagramEngines
import DiagramRuntime
import Diagrams
import Foundation

let source = """
    flowchart TD
        draft[Draft] --> review{Review}
        review -->|approved| publish([Publish])
        review -->|changes| draft
    """

// One runtime for the whole app: it picks the renderer and caches artwork.
let runtime = DiagramRuntime.standard()
let request = DiagramRequest(language: .mermaid, source: source)
let artwork = try await runtime.render(request)

try artwork.pdf.write(to: URL(fileURLWithPath: "flow.pdf"))
if let svg = artwork.svg {
    try Data(svg.utf8).write(to: URL(fileURLWithPath: "flow.svg"))
}
print("flow: \(artwork.width) × \(artwork.height) pt, drawn by \(artwork.engineVersion)")
