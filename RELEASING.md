# Releasing

1. Every engine is required as a released version with a minor-compatible
   range (`.upToNextMinor`), because the engines are pre-1.0. A versioned
   package can't depend on a branch or a revision.
2. Moving to an engine's next minor version is a change here: update
   `Package.swift`, run the tests, and release a new Swift-Diagrams version.
3. Move the entries under the unreleased heading in `CHANGELOG.md` to the new
   version, and update `version` and `date-released` in `CITATION.cff`.
4. Merge to `main` with CI green, then create the tag and GitHub release
   (for example `0.1.0`, without a `v` prefix) from `main`.
5. Publishing a stable release (`1.2.3`, not a draft or prerelease) starts the
   *Documentation site* workflow, which builds the site from the tag's commit.
   It publishes only if GitHub Pages is set up; see
   [Docs/DOCS-SITE.md](Docs/DOCS-SITE.md).
