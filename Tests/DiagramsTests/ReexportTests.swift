// SPDX-License-Identifier: Apache-2.0
import Testing
import Diagrams

/// `import Diagrams` still provides the core types, now from Swift-DiagramKit.
@Test @MainActor func coreTypesAreReexported() throws {
    let request = DiagramRequest(language: .mermaid, source: "graph TD; A-->B")
    #expect(request.appearance == .light)
    let registry = try DiagramRegistry([])
    #expect(registry.language(forFence: "mermaid") == nil)
}
