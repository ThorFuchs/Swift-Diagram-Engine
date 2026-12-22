# Releasing

1. Every engine is required as a released version with a minor-compatible
   range (`.upToNextMinor`), because the engines are pre-1.0. A versioned
   package can't depend on a branch or a revision.
2. Moving to an engine's next minor version is a change here: update
   `Package.swift`, run the tests, and release a new version of this package.
3. Move the entries under the unreleased heading in `CHANGELOG.md` to the new
   version with its date (`## 1.2.3 — 2026-12-22`), set `VERSION`, and update `version` and `date-released` in `CITATION.cff`.
4. Merge to `main` with CI green. The *Release* workflow then creates the tag
   (without a `v` prefix) and the GitHub release from the changelog entry. It
   does nothing if the tag exists.
5. After a stable release it starts the *Documentation site* workflow, which
   builds the site from the tag's commit and publishes it; see
   [Docs/DOCS-SITE.md](Docs/DOCS-SITE.md). A release published by hand on
   GitHub starts that workflow too.
