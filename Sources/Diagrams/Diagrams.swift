// SPDX-License-Identifier: Apache-2.0

// The engine-free core moved to Swift-DiagramKit, which sits below the
// engines so that they can depend on it without a package cycle. `Diagrams`
// re-exports it unchanged: `import Diagrams` keeps working.
@_exported import DiagramKit

extension DiagramStyle {
    /// CSS reference units (X07B). Independent of device scale and bitmap resolution.
    package static let pointsPerCSSPixel = 72.0 / 96.0
}
