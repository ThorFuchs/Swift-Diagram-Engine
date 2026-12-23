# Checking data

Find duplicate, missing and doubtful values before a chart hides them.

## Two kinds of check

`Catalog.validate` compares a payload with the profile's JSON Schemas: types,
required fields, ranges. The semantic check looks at the meaning of the rows
together: does each category and segment occur once, are all values in the
declared orders, may the values be summed.

```swift
import DiagramCatalog
import DiagramProjection

func problems(in dataset: Dataset) throws -> [String] {
    let selection = try Projector.bundled().select(
        dataset, among: [ProfileSelector("keyed-measures/bar/stacked-absolute-column")!])
    return selection.candidates.flatMap { candidate in
        candidate.violations.map { "wrong: \($0.message) \($0.suggestion)" }
            + candidate.missing.map { "unknown: \($0.message) \($0.suggestion)" }
    }
}
```

A violation, such as the same category and segment twice, stops a projection.
There is no rule that would silently add the two values or keep the last one.

## State what the numbers cannot say

A stacked bar shows a sum. Whether a sum means anything depends on what was
counted: units sold add up, percentages of different totals or distinct visitors
do not. The numbers look the same in both cases, so the check reports the
question until you answer it with ``DataQualifications``:

- `additive: true`: the values may be summed; the question is closed.
- `additive: false`: a stacked profile is a violation.
- `nil`: the check reports missing information. A projection still works and
  carries the open question with it.

## Know how much was checked

``SemanticCheck/coverage`` tells whether semantic rules exist for the profile.
Without them only the schemas were compared.

The colour and calendar types are checked completely: a calendar's rows must lie
in its period, a gradient's stops must cover it in order, and a share can't be
larger than the whole. Pass the view's parameters too, because some rules relate
them to the data, such as a picture region and the picture.
