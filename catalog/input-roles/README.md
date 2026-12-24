# Input roles and parameter sections

These tables say what the parts of a specimen's input mean. The specimens
define *which* fields and parameters exist; the tables add what a schema can't
say. `tools/build_swift_resources.py` joins them into `specimens.json` and
fails when a field or parameter is missing here or no longer exists.

`roles.tsv` has one row per data field of a specimen:

| Column | Meaning |
| --- | --- |
| `kind` | `dimension` identifies, groups or positions rows; `measure` is a measured quantity; `geometry` is a place or shape on the map; `layout` is a position the data's producer computed; `asset` refers to a font or picture; `color` is a colour that is drawn as itself |
| `scale` | `nominal`, `ordinal`, `quantitative` or `temporal`; empty for shapes, assets and colours |
| `unit` | the context member that names the field's unit |
| `order` | the context member that lists the field's values in order |

Raw observations, such as both axes of a scatterplot, are measures. An
independent axis, such as the x values of a line, is a dimension.

`parameters.tsv` has one row per parameter name, with the same meaning in every
specimen that uses it:

| Column | Meaning |
| --- | --- |
| `section` | `projection` changes what is computed, selected or stated about the data; `presentation` changes only the drawing |
| `name` | the name in a diagram document, such as `legend` for `showLegend` |
| `reason` | why it belongs there |

`judgements.tsv` has one row per condition that no program can check, such as
whether the parts of a total are disjoint:

| Column | Meaning |
| --- | --- |
| `statement` | a sentence that the person who has the data can confirm |

Everything else in a specimen's `constraints` is a rule in `SemanticRules`. A
specimen without rows here has rules too; its conditions haven't been sorted
into the two kinds yet.
