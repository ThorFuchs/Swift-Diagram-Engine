# Profile coverage

What was tested of each diagram type, as JSON. One export belongs to one revision of this package and one of
Swift-Diagram-Catalog. It has an overview of every type, and a row for each combination of type, engine, test
case, platform and format. The format is [`schema/profile-coverage-2.schema.json`](../schema/profile-coverage-2.schema.json).
[`schema/examples/profile-coverage-2.json`](../schema/examples/profile-coverage-2.json) has a few types of a real run.

[type-coverage.md](../docs/type-coverage.md) says what the package declares. The coverage says what somebody saw.

## Make one

```bash
python3 tools/profile_coverage.py run --out coverage --jobs 4
python3 tools/profile_coverage.py check coverage/coverage.json --require macOS
```

`run` builds [`Examples/CoverageProbe`](../Examples/CoverageProbe) against this checkout and runs it. It needs Python 3
and Swift 6.4; `check` also needs `jsonschema` from `requirements-catalog.txt`. The folder then holds:

| File | Content |
|---|---|
| `coverage.json` | The export. The same sources, packages and platform give the same bytes, however the run was divided. |
| `coverage.md` | A summary for people. |
| `run.json` | What differs from run to run: times, digests of the artwork and the share of inked pixels. |
| `observations-*.jsonl` | What the probe wrote, one file for each part. |

To look at another revision, give its checkout and a build folder of its own: `--engine ../other --scratch /tmp/other`.
`--resolved FILE` builds with a stored `Package.resolved`, to repeat an earlier run.

### In parts, and on more than one platform

`--shard 3/8` observes only the third of eight parts. `--time-limit` ends a process after that many seconds,
and `--render-timeout` ends one drawing. What a part didn't reach is `notRun`, never passed, and the command exits with 3.
Put the observations of all parts and platforms in one folder and join them:

```bash
python3 tools/profile_coverage.py run --out coverage --shard 3/8 --jobs 2 --time-limit 900
python3 tools/profile_coverage.py export --out coverage
```

`pack` puts the observations of a run in one small file to keep, and `export` reads it like the parts.

Observations of another revision, of another catalogue or with other test cases are refused. So are two of the same case.
The workflow [`profile-coverage.yml`](../.github/workflows/profile-coverage.yml) runs Linux with each change that can alter
the result. Started by hand, it also runs the Mac parts that you name, one after the other.

`python3 tools/build_swift_resources.py --coverage DIR --catalogue CHECKOUT` writes the same export from the YAML and
TSV sources, together with the resources.

## Read one

Every type of the catalogue has one profile, with or without a route. Former keys are named with the type they
forward to and don't count. What the taxonomy of this package has beyond the catalogue is listed in `outsideCatalogue`.

`route` is `recipe` when a diagram document draws the type, `exampleOnly` when only hand-written source shows it, and
`none` otherwise. An example is no proof that a document draws.

A row goes through six steps, and each has a state of its own:

| Step | Question |
|---|---|
| `contract` | Does the test case satisfy the schema and the rules of the type? |
| `preparation` | Were the rows computed first, where the case asks for it? |
| `selection` | Is there a recipe of the requested engine? |
| `projection` | Did it make source for that engine, with every option drawn, refused or named? |
| `backend` | Is the engine linked and registered here, does it offer the format, and did it draw? |
| `output` | Could the file be decoded, and does it show the case? |

| State | Meaning |
|---|---|
| `passed`, `notNeeded` | On to the next step. |
| `refused` | The package declined with a reason, such as an option that this engine doesn't draw. |
| `unsupported` | Declared not to work: no recipe, no such platform, no such format. |
| `blocked` | It should work, but something is missing here, such as a backend that isn't linked. |
| `notRun` | Nobody tried, or an earlier step stopped. |
| `unknown` | It ran, and the check can't decide. |
| `failed` | It should have worked and didn't. `check` fails with it. |

`result` is `proven` when all six passed. Otherwise it is the state of the first step that didn't, with
`stoppedAt`, `code` and `message`. A row without `evidence` was never run and says only what is declared.

`requestedEngine` and `usedEngine` stand side by side. The probe asks for one engine and never takes another one; if
the answer comes from another one, the row fails with `wrongEngine`. `omittedOptions` has the options that the
engine refused or left out by name. An option that changes nothing and isn't named fails with `optionLost`.
`unresolvedInputs` and `defaults` tell what the document left open.

### What counts as a good output

- **SVG**: well-formed, closed, the proportions of the request, drawn elements, no number that isn't one, and labels of the document.
- **PDF**: one page of the requested proportions, with labels inside it.
- **PNG**: decoded, the requested proportions, and more than a trace of ink.
- Test cases of an option also have to show what the option adds.

Labels are searched as text. Two engines draw text as outlines, which `text` says; their labels aren't counted. No check
here judges beauty or overlap.

## Test cases

`example` is the example of the contract, and `computation` the rows that the catalogue prepares. The other cases change the
example at the places that `set` and `remove` name. They are in [`tools/coverage/fixtures.json`](../tools/coverage/fixtures.json); add one there for each new
option. An engine that has only examples of its own gets the case `example`, and it stops at `selection`.

### Control groups

Some cases belong together. A group has cases that differ in one fact or one field, and says which with `input`, such as
`qualifications.additive` or `context.outlines`. The groups are in the same file, under `controls`.

| `role` | Case |
|---|---|
| `original` | The example of the contract, in which nobody says whether the values may be added up. |
| `positive` | The same with `additive: true`. |
| `negative` | The example with `additive: false`. |
| `unconfirmed` | The rows of the positive case without that statement, where it has rows of its own. |
| `without`, `with`, `changed` | A field left out, as in the example, and with another value. |

Nothing is additive by default. A case that says so needs a `basis`, the reason why the parts exclude each other, and the tool refuses a
file without one. `judgement` says what the example itself supports. Where it leaves the question open, the positive case has rows of its own,
which `ownData` tells. The rows of a computation take the answer of the preparation, which knows whether it counted or averaged.

Every row names its group and role in `control`, and what the case says in `qualifications`. `unresolvedInputs` has the path of a
missing fact, `violations` that of a broken rule, and `omittedOptions` that of a field that isn't drawn. The list `controls` of the
export puts the cases side by side for each engine and platform, and `changes` tells whether the source, the pixels and the SVG differ from the
example. `wordsFound` counts the words that a case has to show, and `layers` the shapes in each layer that an SVG names.

`check` fails when a group misses a case or names one that is gone, when a denied sum is drawn all the same, when a confirmed one is still asked
for, and when nobody asks for a missing one.

[`Examples/ControlClient`](../Examples/ControlClient) is a program of its own that looks at the same groups without this tool and without a
linked renderer. It resolves each map with Swift-Cartography, puts a point on every vertex of the outlines and measures whether the
drawn line goes through it, and reads the plan of the timeline from Swift-Chart-Graphics:

```bash
swift run --package-path Examples/ControlClient ControlClient tools/coverage/fixtures.json --svg=drawings
CONTROL_ENGINE=../engine-0.13.0 swift run --package-path Examples/ControlClient ControlClient tools/coverage/fixtures.json --allow-omitted
```

## Compare two

```bash
python3 tools/profile_coverage.py compare before/coverage.json after/coverage.json --out delta --fail-on-loss
```

It keeps two things apart: types that got their first recipe, and changes to types that had one, with each option
that is now drawn, refused or named. `controls` has every case of a control group before and after, also where nothing changed: the basis,
the missing facts, broken rules and omitted fields with their paths, the outcome, and the build. A type, recipe or proof that is gone fails with `--fail-on-loss`.
`extract` cuts some types out of an export.

[`evidence/coverage`](../evidence/coverage) has the summaries of earlier runs and their differences.
