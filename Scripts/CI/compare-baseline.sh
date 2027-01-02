#!/bin/bash
# Compares this checkout with an earlier commit through the same two outside
# clients: stored design tokens (CatalogClient) and both reference paths in
# both themes (StandardClient). Text, SVG and PNG (drawn from the PDF) must be
# equal byte for byte, except for the IDs that an SVG makes from its source and
# the number of specimens, which may grow. An engine that joined after the
# baseline has nothing to compare with, so both sides draw the baseline's engines.
# The baseline knows only the classic look, so this checkout draws that one too,
# in the baseline's font: since then the classic look names its own.
# A recipe whose drawing changed on purpose since the baseline is in `changed`. Both sides draw the present one,
# so the engine below it is still compared, and its own tests say what the recipe draws.
#
#   compare-baseline.sh baseline <commit> <folder>   builds and runs the clients on the commit
#   compare-baseline.sh candidate <folder>           the same on this checkout, then compares
#
# Run `baseline` first; `candidate` reads its output.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)

# The engines whose grouped column is compared.
engines=(echarts plot vega-lite)

# The unit above the columns stands at the axis instead of over its middle (#138).
changed=(grouped-column.echarts)
recipes=Sources/DiagramProjection/Resources/Recipes

clients() { # package root, output folder; DIAGRAM_PROFILE and DIAGRAM_FONT choose the look
    local bin
    mkdir -p "$2/artwork"
    (cd "$1/Examples/CatalogClient" && swift run -c release CatalogClient) > "$2/catalog.txt"
    (cd "$1/Examples/StandardClient" && swift build -c release >&2)
    bin=$(cd "$1/Examples/StandardClient" && swift build -c release --show-bin-path)
    "$bin/StandardClient" "$2/artwork" "${engines[@]}" > "$2/standard.txt"
    cp "$1/Examples/StandardClient/Package.resolved" "$2/"
}

specimens() { # catalog.txt; fails without exactly one count
    local count
    count=$(sed -nE 's/^catalogue: ([0-9]+) specimens$/\1/p' "$1")
    [[ $count =~ ^[0-9]+$ ]] || { echo "$1 has no specimen count" >&2; return 1; }
    echo "$count"
}

hold() { # manifest, package, first version that is too new
    grep -qE "$2\.git\", from: \"[0-9.]+\"" "$1" || { echo "$1 does not ask for $2 as expected" >&2; return 1; }
    sed -E "s/($2\.git\"), from: (\"[0-9.]+\")/\1, \2..<\"$3\"/" "$1" > "$1.held"
    mv "$1.held" "$1"
}

revisionless() { sed -E 's/(\+swift-[a-z-]+)\.[0-9]+/\1/g' "$1"; }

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
    for recipe in "${changed[@]}"; do
        cp "$root/$recipes/$recipe.liquid" "$source/$recipes/"
    done
    # The baseline asks for Swift-Styles before 1.0. Later releases of these three ask for Swift-Style-Engine, its new
    # name, and SwiftPM refuses both in one graph. None of the three is compared.
    hold "$source/Package.swift" Swift-Composition-Graphics 0.11.1
    hold "$source/Package.swift" Swift-Temporal-Graphics 0.6.2
    hold "$source/Package.swift" Swift-Chart-Graphics 0.9.1
    # DiagramKit 0.4 has a SceneTile of its own, which these older releases of Composition and Temporal Graphics can't
    # tell from theirs.
    hold "$source/Package.swift" Swift-DiagramKit 0.4.0
    clients "$source" "$folder/baseline"
    ;;
candidate)
    folder=$(cd "$2" && pwd)
    DIAGRAM_PROFILE=diagram-v1 DIAGRAM_FONT="Liberation Sans" clients "$root" "$folder/candidate"
    status=0
    # The catalogue may grow, but it never loses a specimen.
    before=$(specimens "$folder/baseline/catalog.txt")
    after=$(specimens "$folder/candidate/catalog.txt")
    echo "catalogue: $before specimens before, $after now"
    [ "$after" -ge "$before" ] || status=1
    diff <(grep -v '^catalogue: ' "$folder/baseline/catalog.txt") <(grep -v '^catalogue: ' "$folder/candidate/catalog.txt") || status=1
    # Both sides take the newest releases when they build. One that comes out in between changes the revision
    # of an adapter, such as swift-mermaid.4, but not what a drawing must look like.
    diff <(revisionless "$folder/baseline/standard.txt") <(revisionless "$folder/candidate/standard.txt") || status=1
    # A PDF carries its creation date, so its pages are compared as PNG.
    # An SVG's ID prefix is a digest of its source, such as vega-lite-0825129e2336f645, so it is left out.
    for side in baseline candidate; do
        rm -rf "$folder/compared/$side"
        mkdir -p "$folder/compared/$side"
        cp -R "$folder/$side/artwork/." "$folder/compared/$side/"
        for svg in "$folder/compared/$side"/*.svg; do
            [ -e "$svg" ] || continue
            sed -E 's/([a-z]-)[0-9a-f]{16}/\1ID/g' "$svg" > "$svg.tmp"
            mv "$svg.tmp" "$svg"
        done
    done
    diff -rq -x '*.pdf' "$folder/compared/baseline" "$folder/compared/candidate" || status=1
    cat "$folder/candidate/standard.txt"
    echo "$(find "$folder/candidate/artwork" -type f | wc -l | tr -d ' ') files drawn; difference status $status"
    exit $status
    ;;
*)
    sed -n '2,16s/^# \{0,1\}//p' "$0"
    exit 2
    ;;
esac
