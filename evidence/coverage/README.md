# Runs of the profile coverage

Observed on 27 December 2026 with Swift 6.4.2, on macOS 27.3 (arm64) and Ubuntu 24.04 (x86_64). All three revisions had the same packages, which
[`Package.resolved`](Package.resolved) pins, and Swift-Diagram-Catalog 1.6.0 at `736eff37add4`.
[ProfileCoverage.md](../../Docs/ProfileCoverage.md) says what the words mean.

| Folder | Engine | Types with a recipe | Types drawn on macOS: PDF, PNG, SVG | SHA-256 of `coverage.json` |
|---|---|---|---|---|
| `0.13.0` | 0.13.0, `ba40cf2ba4a4f5dba64acd3d43767a5191ccf1d1` | 365 of 388 | 347, 353, 230 | `6792b22085cc6206ef26a2ddca204f4c46916d373dc4b33c070dffd604888615` |
| `pr126-ce004c69` | candidate of #126, `ce004c696e8a79eb46503525adaa2900001a69cd` | 388 of 388 | 370, 376, 253 | `54b7c2e87b855143424f6a302238fca02627e61288d5b2ce8dde1eff5494d90a` |
| `issue-129` | outlines and sections of #129, `cc5b1645cc4b465a4b96c96bde322a8e6b17ab8a` | 365 of 388 | 347, 353, 230 | `649f86ccc26d77117be226e0c273c58da90406d6dae7f1ebb4b2cff015f1cea6` |

The candidate isn't released. Its `VERSION` file says 0.14.0, and that of `issue-129` still 0.13.0, so go by the revision.
[`0.13.0-to-pr126-ce004c69`](0.13.0-to-pr126-ce004c69/delta.md) and [`0.13.0-to-issue-129`](0.13.0-to-issue-129/delta.md) have the differences,
with every case of the control groups before and after in `delta.json`. iOS and visionOS weren't run: their rows say `notRun`, or
`unsupported` where that is declared.

`control-client-*.tsv` is the output of [`Examples/ControlClient`](../../Examples/ControlClient), which measures the control groups without this tool:
131 cases as expected on each revision, before #129 with `--allow-omitted`. It resolved its packages itself; `control-client-Package.resolved` has them.

The observations are kept, and the full exports of about 7 MB are not. To make one again, without Swift and to the byte:

```bash
git worktree add ../engine-0.13.0 ba40cf2ba4a4f5dba64acd3d43767a5191ccf1d1
git clone https://github.com/ThorFuchs/Swift-Diagram-Catalog.git ../catalogue && git -C ../catalogue checkout 736eff37add4
python3 tools/profile_coverage.py export --engine ../engine-0.13.0 --catalogue ../catalogue \
  --observations evidence/coverage/0.13.0/observations-*.jsonl.xz --out ../coverage-0.13.0
```

An export takes the test cases of the tool's own checkout and refuses observations of others. When `tools/coverage/fixtures.json` has
changed since, use the tool of the commit that added these files. To observe again, use `run --resolved evidence/coverage/Package.resolved`.
