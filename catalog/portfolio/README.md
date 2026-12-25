# Portfolio overlay

Adds what the frozen X06 classification and the typography overlay lack: the
composition model, the remaining typography profiles, and the engines that joined
since. `tools/build_swift_resources.py` applies it after `catalog/typography-w1`.

- `taxonomy.yaml`: `groups` are new models; `extensions` add families and profiles
  to an existing model. The files of X06 stay as they are; what they never listed, such as
  `process-cycle`, is added here.
- `families.tsv`, `profiles.tsv`: one row each, in the columns of X06.
- `specimens/`: what draws a type that X06 has without a contract, how its contract binds
  to the model, and notes on the example.
- `amendments/`: members of `input`, `parameters` and `example` that replace those of a
  draft in `catalog/specimens/`, one file per type. The drafts keep their recorded bytes.
- `forwards.yaml`: the types that Swift-Diagram-Catalog has renamed, moved or merged since X06.
  The recorded files keep the old keys, and the build leads them to the ones of today. A test
  compares the result with the catalogue. Specimen ids are always the profile ids.
- `engines.yaml`: `engines` are new records; `updates` change members of existing
  ones, and `null` removes one.

No file here names a type or says what it is for, and none holds a contract. Names, purposes,
relations, selection boundaries, schemas, constraints, roles, semantics and example data are
written in [Swift-Diagram-Catalog](https://github.com/ThorFuchs/Swift-Diagram-Catalog), and
`Catalog.bundled()` joins them.

The composition and typography profiles are those of the engines' own catalogues,
pinned by commit in the `contract` column.
