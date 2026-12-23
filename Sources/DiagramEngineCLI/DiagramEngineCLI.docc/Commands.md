# Commands

The options of each command, with an example.

## render

```bash
diagram-engine render flow.mmd --appearance dark --output flow.pdf
diagram-engine render - --language mermaid --format svg < flow.mmd > flow.svg
```

The language comes from the file extension; `--language` names it for standard
input or another extension. The format is `--format pdf|svg|png`, or the extension
of `--output`, or PDF. PNG needs an Apple platform. The renderer's version and the
size go to standard error, so standard output is the drawing alone.

## select

```bash
diagram-engine select --data rows.json --context context.json --additive yes
```

Lists profiles, best first: `suitable`, `needsInformation` or `unsuitable`, with the
violations, the missing facts and the engines that have a recipe. `--profile` limits
the list. `--additive yes|no` says whether the values may be summed; leave it out
and the question is reported.

## project

```bash
diagram-engine project keyed-measures/bar/grouped-column --engine vega-lite \
    --data rows.json --context context.json --theme midnight --output chart.pdf
```

`--source-only` writes the engine's specification instead of a drawing.
`--parameters` takes a file with the profile's parameters, such as width and height.
Without `--data` the profile's own example is used, and a note says so.

A number that would lose digits is an error. `--allow-rounding` accepts it for the
fields you name.

A diagram document takes the place of the profile and its files, and needs only the
engine:

```bash
diagram-engine project sales.json --engine vega-lite --output sales.pdf
```

## document

```bash
diagram-engine document keyed-measures/bar/grouped-column --theme editorial > sales.json
```

Writes the example of a diagram type as a document with its data, projection,
presentation and style.

## capabilities

```bash
diagram-engine capabilities
```

Prints one line per language: identifier, outputs, dark appearance and the version
of the linked renderer, or why it is missing.
