# dgc

Draw diagrams, project data and check datasets from the command line.

@Metadata {
    @TechnologyRoot
}

## Overview

`dgc`, also called `diagram-engine`, uses the same runtime and recipes as the Swift API.

```bash
swift run dgc render flow.mmd --output flow.svg
```

| Command | Does |
| --- | --- |
| `render` | Draws a source file or standard input |
| `check` | Reports every problem of a diagram and writes nothing else |
| `types` | Finds the diagram types of the catalogue |
| `document` | Writes the example of a type as a diagram document |
| `select` | Tells which types fit a dataset; starts no renderer |
| `project` | Turns data into a chart, or only into its source |
| `source` | Writes the source that an SVG carries |
| `capabilities` | Lists every language with its outputs and whether it is linked here |
| `completions` | Writes the completions for bash, zsh or fish |

`dgc help <command>` shows the options, `dgc --version` the version.

The renderers run on macOS. On Linux everything works that doesn't draw: `check` for diagram documents, `types`,
`document`, `select`, `project --source-only` and `source`. The rest ends with 3.

## Topics

### Guides

- <doc:Commands>
- <doc:ExitCodes>
