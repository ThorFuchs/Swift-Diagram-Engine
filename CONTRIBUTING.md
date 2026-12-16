# Contributing

Thanks for helping improve the Swift Diagram Gallery. Open an issue for a
reproducible bug or a focused proposal before starting larger work, then
submit a pull request against `main`.

## Set up

Use macOS 27 with Xcode 27 (Swift 6.4).

```sh
python3 Scripts/check-examples.py   # manifests and JSON examples, no build
swift build
swift test                          # draws every example and starter, light and dark
swift run diagram-gallery           # opens the app
```

CI runs these steps and builds the sandboxed Xcode app; see the
[workflow](.github/workflows/ci.yml).

## Make a change

- The engine repositories own the examples. Change an example there, then run
  `python3 Scripts/sync-examples.py`; never edit the copies under
  `Sources/DiagramGallery/Resources/Examples/` by hand.
- A diagram that draws wrongly is a bug in its engine package; report it there.
- Add an entry to [CHANGELOG.md](CHANGELOG.md) for user-visible changes.
- Keep files in the style of [`.editorconfig`](.editorconfig).

## Licensing and conduct

Contributions are licensed under the [Apache License 2.0](LICENSE), section 5.
Follow the [Code of Conduct](CODE_OF_CONDUCT.md), and report vulnerabilities
privately as described in [SECURITY.md](SECURITY.md).
