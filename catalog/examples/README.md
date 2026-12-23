# Which type each gallery example shows

`example-types.tsv` has one row per example of the Diagram Gallery:

| Column | Meaning |
| --- | --- |
| `engine` | the gallery's folder, such as `antv` |
| `example` | the file below it |
| `type` | `model/family/profile`; empty only with a note |
| `note` | why the example shows no type |

`tools/build_swift_resources.py` fails when an example has no row, a row has no
example, or a type doesn't exist. After `Scripts/sync-examples.py` brought new
examples, add their rows here. Choose the type by what the data says, not by the
folder: a population pyramid in an engine's `bar` folder is its own type.
