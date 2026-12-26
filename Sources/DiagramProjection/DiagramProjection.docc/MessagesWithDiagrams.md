# Messages with diagrams

Say what a diagram means, next to it.

## Overview

The type `composition/editorial/composition.message-figure` shows a message with one to four diagrams and up to eight numbers,
remarks and quotes. A diagram is a row like the others. It names a type of the catalogue and has the input of that type:

```json
[
  { "part": "diagram", "text": "Loans per day, highest on Saturday",
    "diagram": { "type": "keyed-measures/bar/vertical-category-column",
                 "data": [ { "category": "Fri", "value": 560 }, { "category": "Sat", "value": 731 } ],
                 "context": { "categoryOrder": ["Fri", "Sat"], "unit": "Loans" } } },
  { "part": "number", "value": "731", "text": "loans on Saturday" }
]
```

The `text` of a diagram isn't drawn. It says what the diagram shows for people who can't see it.

### What is checked

Each diagram is held to the schemas and rules of its own type. A finding has a path that leads into the diagram, such as
`data[0].diagram.data[1].value`. The qualifications of the input, such as additivity, count for all diagrams in it. A message
figure can't stand in another one.

### Which engine draws a diagram

The first engine of ``Projector/nestedEngines`` with a recipe for the type. Native engines come first. If
one would refuse an option of the diagram and another draws it, that one is taken. If none draws it, the projection stops with
``ProjectionError/optionsNotDrawn(_:)``. Set the list if your
host registers fewer engines or prefers others:

```swift
import DiagramProjection

func projector() throws -> Projector {
    var projector = try Projector.bundled()
    projector.nestedEngines = ["composition-graphics", "graph-graphics", "echarts"]
    return projector
}
```

### Size

A diagram is projected at the width at which it will be shown, so that its text is as large as the words beside it. If its
parameters have a `width`, that one stays, and a wider drawing is made smaller.
