# Fix pass: shared brief

The example-catalogue pass found bugs. Fix the ones in OUR package code (Swift,
host/prelude JavaScript, validation rules), with regression tests. Do not patch
bundled third-party engine code (mermaid.min.js, @plantuml/core, G2/G bundles,
vega, echarts, graphviz-pure crates) — for those, document and draft an upstream
issue instead.

## Rules

- Work in the given local clone on branch `claude/example-catalog` (already
  checked out and pushed by the catalogue pass; `git pull --ff-only` first).
  Commit there in logical steps. English commit messages ending with:

```
Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_018L75UpcpjF8MwV4AwD88cv
```

- Push with `git -c push.negotiate=true push`. No PRs, no tags, no other branches.
- Every behaviour change gets a test (Swift test and/or the repo's Node engine
  test). Keep existing tests green. Update README/DocC/CHANGELOG (Unreleased)
  where behaviour or rules change. Keep the security model: JSON-only/data-only
  input, nothing loaded from the network, no code from input executed.
- When a fix makes a catalogue example possible or dark-safe, update
  `Examples/Catalog` (add the example back, flip `darkSafe`, remove now-needless
  workarounds) and keep the catalogue's own tests green. The catalogue rules are
  in /tmp/claude-0/s/705305749224/scratchpad/catalog-brief.md.
- Validate locally with the scratchpad tools the catalogue pass left
  (/tmp/claude-0/s/705305749224/scratchpad/…) and the repo's Node tests.
  A Swift 6.4.3 toolchain for Linux is at
  /opt/swift/swift-6.4.3-RELEASE-ubuntu24.04/usr/bin (Apple-only targets won't
  build on Linux; macOS CI is the real check).
- Upstream (third-party) bugs: add `Documentation/KNOWN-UPSTREAM-ISSUES.md` to
  the repo (engine version, symptom, minimal reproduction, our workaround), link
  it from the README, and write one ready-to-file issue draft per bug to
  /tmp/claude-0/s/705305749224/scratchpad/upstream-issues/<repo>-<n>.md
  (title, version, minimal repro, expected vs actual). Do NOT file anything
  upstream and do not contact anyone.
- After pushing, find the CI run for the head commit (REST `gh api`, e.g.
  `repos/ThorFuchs/<repo>/actions/runs?head_sha=…`; if the workflow doesn't run
  on branch pushes, dispatch it with
  `gh api -X POST repos/ThorFuchs/<repo>/actions/workflows/<file>/dispatches -f ref=claude/example-catalog`).
  Poll up to ~40 min; fix failures you caused. macOS runners can queue for a
  long time — report the state if it hasn't run.
- Final report: each bug → fixed (how, commit, test) / documented upstream /
  not reproducible; catalogue changes; validation; CI run URL and state.
