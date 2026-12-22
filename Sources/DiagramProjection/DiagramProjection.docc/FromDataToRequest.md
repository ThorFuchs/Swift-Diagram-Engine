# From data to a request

One dataset, the views that fit it, and a chart from one of them.

## Describe the data

The rows carry the values. The context carries what the rows do not say: the
unit and the order of categories and segments.

```json
[{"category": "Berlin", "segment": "Direkt", "value": 125}]
```

```json
{"unit": "Stück", "categoryOrder": ["Berlin"], "segmentOrder": ["Direkt"]}
```

If your fields have other names, bind them with ``Dataset/roles``.

## Ask which views fit

``Projector/select(_:among:support:)`` compares the dataset with the catalogue
and starts no renderer. Suitability, missing facts, available recipes and local
rendering are separate answers:

```swift
import DiagramCatalog
import DiagramEngines
import DiagramProjection
import DiagramRuntime

func listViews(of dataset: Dataset, with runtime: DiagramRuntime) throws {
    let selection = try Projector.bundled().select(dataset, support: RenderSupport(runtime: runtime))
    for candidate in selection.candidates where candidate.suitability != .unsuitable {
        print(candidate.selector, candidate.routes.map(\.engine))
        for question in candidate.missing { print("  open:", question.message) }
    }
}
```

## Project one view

`project` applies the same rules. A violation throws
``ProjectionError/semanticViolations(_:)`` with the path of the rows involved and
a possible correction, and nothing is written. A missing fact does not stop the
projection: read ``Projection/openQuestions`` and
``Projection/defaultedParameters`` before you publish the chart.

## Change the view, not the data

Grouped and stacked columns share a model, so the same dataset makes both. Change
the profile to change the form, the engine to change the renderer and the
theme to change the look. The rows stay the same.
