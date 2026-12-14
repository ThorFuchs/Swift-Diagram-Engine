# Contributing

Thanks for helping improve Swift-Diagrams. Open an issue for a reproducible bug
or a focused proposal before starting larger work, then submit a pull request
against `main`.

## Set up

Use macOS with Xcode 27.2 or newer (Swift 6.4). SwiftPM resolves the engine
packages; Swift-AntV, Swift-GraphViz and Swift-PlantUML download prebuilt Rust
bridges, so no Rust toolchain is needed.

```sh
swift build
swift test                       # debug
swift build -c release
```

CI runs these steps and builds for the iOS and visionOS Simulators; see the
[workflow](.github/workflows/ci.yml).

## Make a change

- Keep the `Diagrams` target free of engine dependencies. Everything that
  imports an engine package belongs in `DiagramEngines`.
- A bug in how an engine draws belongs in that engine's repository; this
  package only routes requests and maps artwork and errors.
- Add a regression test for every behavioral fix, and document every public
  symbol with a DocC comment.
- Add an entry under the unreleased version in [CHANGELOG.md](CHANGELOG.md),
  and call out anything that breaks source compatibility.
- Keep files in the style of [`.editorconfig`](.editorconfig).

## Licensing and conduct

Contributions are licensed under the [Apache License 2.0](LICENSE), section 5.
Follow the [Code of Conduct](CODE_OF_CONDUCT.md), and report vulnerabilities
privately as described in [SECURITY.md](SECURITY.md).
