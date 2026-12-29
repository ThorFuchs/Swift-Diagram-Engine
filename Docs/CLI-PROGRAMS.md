# Finished programs

`Scripts/CLI/package_cli.py` builds `dgc` for people without Swift. Each archive holds the program, the resource bundles it
reads beside itself, the licenses of what it is built from and the `Package.resolved` of the build. The workflow
`CLI programs` builds the three archives, installs them on fresh systems and keeps them for 30 days. It publishes nothing.

| Archive | Runs on | Draws |
| --- | --- | --- |
| `macos-arm64` | macOS 15 and newer, Apple silicon | with all engines |
| `linux-x86_64`, `linux-arm64` | any distribution: linked statically, no system libraries | nothing; the other commands work |

No renderer runs on Linux today, also not in a build from source. There `dgc` checks diagram documents, finds and suggests diagram types,
writes example documents and the source for an engine. A command that has to draw ends with 3.

## The Linux build

Swift's static Linux SDK links against musl. FreeType and HarfBuzz, which Swift-Typography needs, therefore come from Alpine Linux,
which builds them for musl. `Scripts/CLI/static-libraries.sh` collects them in an Alpine container, and `package_cli.py` links them:

```bash
docker run --rm -v "$PWD:/dgc-checkout" alpine:3.22 sh /dgc-checkout/Scripts/CLI/static-libraries.sh /dgc-checkout/.build/static-libraries
python3 Scripts/CLI/package_cli.py   # Swift 6.4.2 with the static Linux SDK of the same release
```

`ThirdPartyLicenses/StaticLinux` holds the licenses of these libraries. When an Alpine package changes its license, update the text there.

## With a release

Optional, and no release gate.

1. Dispatch `CLI programs` on the release tag and download the archives with `gh run download RUN --pattern 'dgc-program-*'`.
2. On a Mac with a "Developer ID Application" certificate and a stored notary login, sign and notarize the macOS archive:

   ```bash
   python3 Scripts/CLI/notarize_cli.py dgc-VERSION-macos-arm64.tar.gz --output DIRECTORY
   ```

3. Attach the archive it writes, not the one from the workflow, together with the two Linux archives and the `.sha256` files.
4. Update the formula in [homebrew-tap](https://github.com/ThorFuchs/homebrew-tap). The program and its bundles must stay in one directory.

Certificate and login stay in the Mac's keychain.
