# Drawing once for many places

How the runtime caches, shares and cancels work.

## Equal requests share one render

A request is a value: language, source, appearance, chart size and style. When
two callers ask for equal requests at the same time, the second joins the first
render. When a finished result is in the cache, no renderer starts.

```swift
import DiagramEngines
import DiagramRuntime
import Diagrams

let runtime = DiagramRuntime.standard()
let request = DiagramRequest(language: .graphviz, source: "digraph { a -> b }")

_ = try await runtime.render(request)
_ = try await runtime.render(request)
print(runtime.statistics.renders, runtime.statistics.cacheHits)   // 1 1
```

The key (``DiagramRenderKey``) also contains the engine version, so an updated
renderer never answers with old drawings. If artwork depends on something the
request does not say, such as a font file, pass its identity in `resources`.

## Set limits

The cache is bounded by entries and bytes, and the runtime starts a limited
number of renders at a time. Both are parameters of the initializer. A
`renderTimeout` turns a render that takes too long into a
``DiagramFailure/backendFailure(_:)``.

## Cancel

Cancelling a task cancels that caller only. The render goes on while anyone else
waits for it, and is cancelled when the last caller leaves.

## Never show an old drawing over a newer one

While someone types, results can arrive out of order. Give each place that shows
one diagram a ``DiagramSlot``. It returns ``DiagramSlot/Outcome/obsolete`` for a
result that a newer request has overtaken.

```swift
import DiagramRuntime
import Diagrams

@MainActor
final class Preview {
    let slot: DiagramSlot
    private(set) var artwork: DiagramArtwork?
    private(set) var problem: String?

    init(runtime: DiagramRuntime) { slot = DiagramSlot(runtime: runtime) }

    func show(_ request: DiagramRequest) async {
        switch await slot.render(request) {
        case .current(.success(let drawn)): (artwork, problem) = (drawn, nil)
        case .current(.failure(let error)): (artwork, problem) = (nil, error.description)
        default: break
        }
    }
}
```
