#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Adapted from Swift-JSON's test_cli_program.sh; Copyright 2026 Thor Fuchs.
# Installs a packaged dgc into an empty directory and runs it there with an empty
# environment. Needs only sh, tar, grep, sed and coreutils, so it runs in a fresh system image:
#   docker run --rm --network none -v "$PWD:/w:ro" debian:12-slim sh /w/Scripts/CLI/test_cli_program.sh /w/dgc-….tar.gz
set -eu
archive=$1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/opt" "$work/path" "$work/data"
tar -xzf "$archive" -C "$work/opt"
set -- "$work"/opt/*
[ $# -eq 1 ] || { echo "Expected one top directory"; exit 1; }
root=$1
# Homebrew puts programs with resources on the path as a script or a link; also under the long name.
printf '#!/bin/sh\nexec "%s" "$@"\n' "$root/bin/dgc" >"$work/path/dgc"
chmod +x "$work/path/dgc"
ln -s "$root/bin/dgc" "$work/path/diagram-engine"
cd "$work/data"
count=0
# check NAME STATUS PROGRAM ARGUMENT...; leaves the output in the files out and err
check() {
  name=$1 status=$2 actual=0
  shift 2
  env -i "PATH=$work/path:/usr/bin:/bin" "HOME=$work" "$@" >out 2>err </dev/null || actual=$?
  [ "$actual" -eq "$status" ] || { echo "FAILED $name: exit $actual"; cat out err; exit 1; }
  count=$((count + 1))
}
# contains FILE TEXT
contains() { grep -qF -- "$2" "$1" || { echo "FAILED $name: $1 lacks $2"; cat "$1"; exit 1; }; }
version=$(basename "$root" | sed 's/^dgc-//; s/-[a-z]*-[a-z0-9_]*$//')
type=keyed-measures/bar/grouped-column
check version 0 dgc --version
[ "$(cat out)" = "dgc $version" ]
check capabilities 0 dgc capabilities --json
contains out '"exitStatuses"'
# The catalogue, the recipes and the themes come from the bundles beside the program.
check types 0 dgc types 'stacked column'
contains out keyed-measures/bar/stacked-absolute-column
check document 0 diagram-engine document $type --theme midnight -o sales.json
check valid 0 dgc check sales.json
check source 0 dgc project sales.json --engine vega-lite --source-only
contains out '"$schema"'
printf '[{"category": "North", "segment": "Direct", "value": 3}]\n' >rows.json
check select 0 dgc select --data rows.json --profile $type
contains out 'needsInformation'
sed 's/"value": 14.2/"value": "many"/' sales.json >wrong.json
check wrong 1 dgc check wrong.json --diagnostics json
contains err '"path":"source.rows[0].value"'
printf 'flowchart LR\n  A[Straße] --> B\n' >flow.mmd
printf 'digraph { A -> B }\n' >graph.dot
printf '@startuml\nAlice -> Bob: Light\n@enduml\n' >light.puml
if [ "$(uname)" = Darwin ]; then
  for source in flow.mmd graph.dot light.puml sales.json; do
    check "$source" 0 dgc render $source --embed-source -o drawing.svg
    contains drawing.svg '<svg'
    check "$source back" 0 dgc source drawing.svg
    cmp out $source
    check "$source PNG" 0 dgc render $source -o drawing.png
  done
  # Engines that draw with the fonts, the maps and the calendars of the bundles.
  for native in chart-graphics:$type graph-graphics:trees/tree/tidy-tree; do
    check "$native" 0 dgc project "${native#*:}" --engine "${native%%:*}" -o native.pdf
    [ "$(head -c 5 native.pdf)" = '%PDF-' ]
  done
else
  # No renderer runs on Linux.
  check unavailable 3 dgc render flow.mmd
  check unavailable-document 3 dgc project sales.json -o drawing.pdf
  [ ! -e drawing.pdf ]
fi
check missing-input 7 dgc check absent.json
check usage 2 dgc render
[ -s "$root/LICENSE" ] && [ -s "$root/Package.resolved" ] && [ -s "$root/Licenses/Swift-Fonts/LICENSE" ]
echo "CLI_PROGRAM passed checks=$count version=$version system=$(uname -sm)"
