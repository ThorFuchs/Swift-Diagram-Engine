# Portfolio overlay

Adds what the frozen X06 classification and the typography overlay lack: the
composition model, the remaining typography profiles, and the engines that joined
since. `tools/build_swift_resources.py` applies it after `catalog/typography-w1`.

- `taxonomy.yaml`: `groups` are new models; `extensions` add families and profiles
  to a model that an earlier overlay added. X06 models can't be extended here.
- `families.tsv`, `profiles.tsv`: one row each, in the columns of X06.
- `specimens/`: the contracts of types that X06 has without one. A type whose profile id has
  two placements names its `selector` and has a specimen id of its own.
- `contracts/`: `input`, `parameters`, `semantics` and `example` that replace those of a
  draft in `catalog/specimens/`, one file per type. The drafts keep their recorded bytes.
- `engines.yaml`: `engines` are new records; `updates` change members of existing
  ones, and `null` removes one.

The composition and typography profiles are those of the engines' own catalogues,
pinned by commit in the `contract` column.
