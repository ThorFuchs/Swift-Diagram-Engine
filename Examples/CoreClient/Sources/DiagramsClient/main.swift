// SPDX-License-Identifier: Apache-2.0
import Diagrams
import Foundation

// Only `Diagrams`: a request with a document style, stored and read back, and
// an empty registry that says it has no backend for it.
let request = DiagramRequest(language: .mermaid, source: "flowchart LR\n  A --> B",
                             style: DiagramStyle(fontFamily: "Source Sans 3", fontSize: 12))
try request.style?.validate()
let stored = try JSONDecoder().decode(DiagramStyle.self, from: JSONEncoder().encode(request.style))
precondition(stored == request.style, "the document style changed in a round trip")

let registry = try DiagramRegistry([])
do {
    _ = try await registry.render(request)
    fatalError("an empty registry drew a diagram")
} catch let error as DiagramError {
    print("diagrams client: \(stored.fontSize ?? 0) pt kept; no backend -> \(error)")
}
