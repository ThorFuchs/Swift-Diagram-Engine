# Commands

The options of each command, with an example.

## render

```bash
dgc render flow.mmd --appearance dark --output flow.pdf
dgc render - --language mermaid --format svg < flow.mmd > flow.svg
```

The language comes from the file extension; `--language` names it for standard
input or another extension. A `.json` file that no other language claims is a diagram document. The format is `--format pdf|svg|png`, or the extension
of `--output`, or PDF. PNG needs an Apple platform. The renderer's version and the
size go to standard error, so standard output is the drawing alone.

With `--embed-source` an SVG carries its source, so that it can be edited again. Everyone who gets the
file can read that source, with all of its data.

## check

```bash
dgc check flow.mmd
dgc check sales.json --diagnostics json
```

Draws and drops the drawing. Without a problem it says nothing and ends with 0, otherwise with 1. A diagram
document is also checked where nothing draws it, such as on Linux; a note says so.

## types

```bash
dgc types "stacked column"
dgc types flow --json
```

Lists the diagram types of the catalogue, or those with all of the words in their name, another name or their purpose.
With `--json` each has its purpose, other names and the engines that draw it.

## source

```bash
dgc render sales.diagram.json --format svg --embed-source --output sales.svg
dgc source sales.svg > sales.diagram.json
```

Writes the source that an SVG carries.

## select

```bash
dgc select --data rows.json --context context.json --additive yes
```

Lists profiles, best first: `suitable`, `needsInformation` or `unsuitable`, with the
violations, the missing facts and the engines that have a recipe. `--profile` limits
the list. `--additive yes|no` says whether the values may be summed; leave it out
and the question is reported.

## project

```bash
dgc project keyed-measures/bar/grouped-column --engine vega-lite \
    --data rows.json --context context.json --theme midnight --output chart.pdf
```

`--source-only` writes the engine's specification instead of a drawing.
`--parameters` takes a file with the profile's parameters, such as width and height.
Without `--data` the profile's own example is used, and a note says so.

A number that would lose digits is an error. `--allow-rounding` accepts it for the
fields you name.

A diagram document takes the place of the profile and its files. Without `--engine` the
command chooses one that draws all of the document here, and names it on standard error:

```bash
dgc project sales.json --output sales.pdf
dgc project sales.json --engine vega-lite --source-only
```

`render` draws a document like any other source, `dgc render sales.json`, or with `--language diagram`.

## document

```bash
dgc document keyed-measures/bar/grouped-column --theme editorial > sales.json
```

Writes the example of a diagram type as a document with its data, projection,
presentation and style.

## capabilities

```bash
dgc capabilities
```

Prints one line per language: identifier, outputs, dark appearance and the version
of the linked renderer, or why it is missing. With `--json` it also describes the commands, their options and the exit codes.

## Messages for scripts

Messages go to standard error. With `--diagnostics json` each is one JSON object in a line with `kind`, `version`, `code`
and `message`, and where known `path`, `suggestion`, `line`, `column` and `status`. `kind` is `diagnostic` for a problem and `report` for
what the command did or left open.

## completions

```bash
dgc completions zsh > "${fpath[1]}/_dgc"
```
