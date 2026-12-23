#!/bin/bash
# Compares this checkout with an earlier commit through the same two outside
# clients: stored design tokens (CatalogClient) and both reference paths in
# both themes (StandardClient). Text, SVG and PNG (drawn from the PDF) must be
# equal byte for byte.
#
#   compare-baseline.sh baseline <commit> <folder>   builds and runs the clients on the commit
#   compare-baseline.sh candidate <folder>           the same on this checkout, then compares
#
# Run `baseline` first and before provider-candidates.sh, so that it resolves
# only released packages.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)

clients() { # package root, output folder
    local bin
    mkdir -p "$2/artwork"
    (cd "$1/Examples/CatalogClient" && swift run -c release CatalogClient) > "$2/catalog.txt"
    (cd "$1/Examples/StandardClient" && swift build -c release >&2)
    bin=$(cd "$1/Examples/StandardClient" && swift build -c release --show-bin-path)
    "$bin/StandardClient" "$2/artwork" > "$2/standard.txt"
    cp "$1/Examples/StandardClient/Package.resolved" "$2/"
}

case ${1:-} in
baseline)
    folder=$(mkdir -p "$3" && cd "$3" && pwd)
    source=$folder/source/Swift-Diagram-Engine
    git -C "$root" fetch --quiet --depth 1 origin "$2"
    git -C "$root" worktree add --quiet --detach "$source" "$2"
    for client in CatalogClient StandardClient; do
        rm -rf "$source/Examples/$client"
        cp -R "$root/Examples/$client" "$source/Examples/$client"
        rm -rf "$source/Examples/$client/.build" "$source/Examples/$client/Package.resolved"
    done
    clients "$source" "$folder/baseline"
    ;;
candidate)
    folder=$(cd "$2" && pwd)
    clients "$root" "$folder/candidate"
    status=0
    for file in catalog.txt standard.txt; do
        diff "$folder/baseline/$file" "$folder/candidate/$file" || status=1
    done
    # A PDF carries its creation date, so its pages are compared as PNG.
    diff -rq -x '*.pdf' "$folder/baseline/artwork" "$folder/candidate/artwork" || status=1
    cat "$folder/candidate/standard.txt"
    echo "$(find "$folder/candidate/artwork" -type f | wc -l | tr -d ' ') files drawn; difference status $status"
    exit $status
    ;;
*)
    sed -n '2,13s/^# \{0,1\}//p' "$0"
    exit 2
    ;;
esac
