# diagram-engine

Draw diagrams, project data and check datasets from the command line.

@Metadata {
    @TechnologyRoot
}

## Overview

`diagram-engine` uses the same runtime and recipes as the Swift API.

```bash
swift run diagram-engine render flow.mmd --format svg --output flow.svg
```

It has four commands:

| Command | Does |
| --- | --- |
| `capabilities` | Lists every language with its outputs and whether it is linked here |
| `render` | Draws a source file or standard input |
| `select` | Tells which profiles fit a dataset; starts no renderer |
| `project` | Turns data into a chart, or only into its source |

The renderers run on macOS. On Linux `capabilities`, `select` and
`project --source-only` work; `render` reports that the renderer is unavailable.

## Topics

### Guides

- <doc:Commands>
- <doc:ExitCodes>
