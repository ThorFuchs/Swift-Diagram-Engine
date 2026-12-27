# Runs of the profile coverage

Observed on 27 December 2026 with Swift 6.4.2, on macOS 27.3 (arm64) and Ubuntu 24.04 (x86_64). Both revisions had the same packages, which
[`Package.resolved`](Package.resolved) pins, and Swift-Diagram-Catalog 1.6.0 at `736eff37add4`.
[ProfileCoverage.md](../../Docs/ProfileCoverage.md) says what the words mean.

| Folder | Engine | Types with a recipe | Types drawn on macOS: PDF, PNG, SVG | SHA-256 of `coverage.json` |
|---|---|---|---|---|
| `0.13.0` | 0.13.0, `ba40cf2ba4a4f5dba64acd3d43767a5191ccf1d1` | 365 of 388 | 347, 353, 230 | `e6609801bf69824bfe52c53563368dbca041868639e37fc01c995f4aeadcf71c` |
| `pr126-ce004c69` | candidate of #126, `ce004c696e8a79eb46503525adaa2900001a69cd` | 388 of 388 | 370, 376, 253 | `df51932bb2707b6f2e52ca8eb419882b43d3350d54deb277734e1f1b23d0b7ec` |

The candidate isn't released. Its `VERSION` file says 0.14.0, so go by the revision. [`0.13.0-to-pr126-ce004c69`](0.13.0-to-pr126-ce004c69/delta.md)
has the difference. iOS and visionOS weren't run: their rows say `notRun`, or `unsupported` where that is declared.

The observations are kept, and the full exports of about 7 MB are not. To make one again, without Swift and to the byte:

```bash
git worktree add ../engine-0.13.0 ba40cf2ba4a4f5dba64acd3d43767a5191ccf1d1
git clone https://github.com/ThorFuchs/Swift-Diagram-Catalog.git ../catalogue && git -C ../catalogue checkout 736eff37add4
python3 tools/profile_coverage.py export --engine ../engine-0.13.0 --catalogue ../catalogue \
  --observations evidence/coverage/0.13.0/observations-*.jsonl.xz --out ../coverage-0.13.0
```

An export takes the test cases of the tool's own checkout and refuses observations of others. When `tools/coverage/fixtures.json` has
changed since, use the tool of the commit that added these files. To observe again, use `run --resolved evidence/coverage/Package.resolved`.
