# Handling failures

Tell a missing renderer from a mistake in the source.

## Three kinds

`render(_:resources:)` throws a ``DiagramRenderError``. It contains the request
as you passed it, so you can always show the source, and a ``DiagramFailure``:

| Failure | Meaning | What to do |
| --- | --- | --- |
| `unavailable` | No renderer for this language here | Show the source and name the renderer |
| `invalidInput` | The renderer rejected the source | Show the message at its position |
| `backendFailure` | The renderer failed or timed out | Offer to try again |

```swift
import DiagramRuntime
import Diagrams

func describe(_ request: DiagramRequest, with runtime: DiagramRuntime) async throws -> String {
    do {
        let artwork = try await runtime.render(request)
        return "\(artwork.width) × \(artwork.height) pt"
    } catch let error as DiagramRenderError {
        if let place = error.diagnostic { return "\(place.message)\n\(error.request.source)" }
        return error.failure.isTransient ? "Try again: \(error)" : "\(error)"
    }
}
```

`CancellationError` is thrown as it is: the caller asked for it.

## Ask before you draw

`availability(of:)` answers without starting a renderer. The reason in
``DiagramUnavailability`` separates three cases: the language is unknown, the
platform has no build of its renderer, or the renderer exists but this runtime's
registry leaves it out.

A ``BackendCapability`` is a declaration: where a renderer is linked, which
formats it delivers and what it approximates. It is not a promise that your
source draws.
