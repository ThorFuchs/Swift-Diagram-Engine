# ``DiagramViews``

A SwiftUI view that shows a diagram and its source when it cannot be drawn.

## Overview

``DiagramView`` takes a request and a runtime. While the diagram draws, and when it
fails, the source stays visible; a failure adds the reason above it. When the
request changes, the result for the older request is never shown over the newer
one.

```swift
import DiagramEngines
import DiagramRuntime
import DiagramViews
import Diagrams
import SwiftUI

struct Note: View {
    let runtime: DiagramRuntime
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        DiagramView(DiagramRequest(language: .mermaid, source: "flowchart LR\n  A --> B",
                                   appearance: colorScheme == .dark ? .dark : .light),
                    runtime: runtime)
    }
}
```

Create one runtime for the app and pass it to every view, so that equal diagrams
are drawn once and share a cache.

The view needs SwiftUI and is available on macOS, iOS and visionOS. It shows the
drawing at its own size as an image for the display's scale. For zooming, for
print or for your own error design, use `DiagramSlot` from `DiagramRuntime` and
the PDF page of the artwork.

## Topics

### Views

- ``DiagramView``
