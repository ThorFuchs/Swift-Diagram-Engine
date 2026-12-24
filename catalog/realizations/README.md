# Packages that read the catalogue's contracts, and packages without a release

`adapters.tsv` lists the types that a linked engine draws from the catalogue's
payload as it is: `type` and `engine`. With a contract the route is `recipe`, and
`Projector.bundled()` adds the recipe that hands the payload over unchanged.
Without one it is `native`: the engine draws the type from its own source. A type
whose contract differs from the engine's isn't listed here; it has a recipe file.

`unreleased.tsv` lists the types that a package without a release already draws in
its own repository. The catalogue shows them with the route `unreleased`; nothing
here links or calls the package. The list is empty now.

All other routes are derived.
