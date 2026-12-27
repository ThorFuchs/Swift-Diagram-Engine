#!/usr/bin/env bash
# Builds the DocC documentation of every product from the compiler's symbol
# graphs and the catalogs in Sources/<Target>/<Target>.docc. Warnings (an
# unresolved link, a missing topic) fail the build, except those in the comments
# of re-exported declarations: their package has to correct them.
# Adapted from Scripts/CI/docs.sh of Swift Math Engine (Apache-2.0).
#
# Usage: Scripts/CI/docs.sh [output directory]
# The archives go to the output directory, by default $RUNNER_TEMP/docs or a
# fresh temporary directory: one <Target>.doccarchive per catalog, and
# modules.txt with the targets built, one per line. The script deletes nothing:
# an output directory that already has a modules.txt is an error.
#
# Optional environment, used by the documentation site (Scripts/Docs/site.sh):
#   DOCS_APPLE_GRAPHS  precomputed public symbol graphs from the documented
#                      Apple build, relocated to this checkout by native.py.
#   DOCS_SOURCE        another checkout to document, such as a release tag.
#                      A catalog that checkout does not contain is skipped;
#                      in this repository a missing catalog fails the build.
#   DOCS_HOSTING_BASE  the site's path prefix, such as Swift-Diagram-Engine.
#                      Each archive is then served from <prefix>/<Target>/.
#   DOCS_SOURCE_URL    a GitHub blob URL of the documented commit; symbol
#                      pages then link to their declaration.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source_dir="$(cd "${DOCS_SOURCE:-$repo}" && pwd)"
cd "$source_dir"
out="${1:-${RUNNER_TEMP:-$(mktemp -d)}/docs}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
[[ ! -e "$out/modules.txt" ]] || { echo "error: $out already holds documentation; choose a new directory" >&2; exit 1; }
work="$(mktemp -d)"

modules=(Diagrams DiagramRuntime DiagramEngines DiagramCatalog DiagramPreparation DiagramProjection)
if [[ "$(uname -s)" == Darwin || -n "${DOCS_APPLE_GRAPHS:-}" ]]; then
    modules+=(DiagramViews)
fi
if [[ "$(uname -s)" == Darwin ]]; then
    docc=(xcrun docc)
else
    docc=(docc)
fi
# The command line has a catalog of articles and no public symbols.
modules+=(DiagramEngineCLI)

graphs="${DOCS_APPLE_GRAPHS:-}"
if [[ -z "$graphs" ]]; then
    # Extension blocks: DiagramEngines and DiagramProjection extend types of other modules.
    swift package dump-symbol-graph --minimum-access-level public --emit-extension-block-symbols \
        >"$work/graphs.log" 2>&1 || { cat "$work/graphs.log"; exit 1; }
    graphs="$(sed -n 's/^Files written to //p' "$work/graphs.log" | tail -1)"
    [[ -d "$graphs" ]] || { cat "$work/graphs.log"; echo "error: no symbol graphs" >&2; exit 1; }
fi

built=()
for module in "${modules[@]}"; do
    if [[ ! -d "Sources/$module/$module.docc" && "$source_dir" != "$repo" ]]; then
        echo "== $module: no catalog in $source_dir, skipped"
        continue
    fi
    options=()
    if [[ -n "${DOCS_HOSTING_BASE:-}" ]]; then
        options+=(--transform-for-static-hosting --hosting-base-path "$DOCS_HOSTING_BASE/$module")
    fi
    if [[ -n "${DOCS_SOURCE_URL:-}" ]]; then
        options+=(--source-service github --source-service-base-url "$DOCS_SOURCE_URL" --checkout-path "$source_dir")
    fi
    mkdir -p "$work/$module"
    if [[ "$module" != DiagramEngineCLI ]]; then
        cp "$graphs/$module".symbols.json "$work/$module/"
        cp "$graphs/$module"@*.symbols.json "$work/$module/" 2>/dev/null || true
    fi
    # Two modules link to declarations that exist on Apple platforms only
    # (DiagramKit's bitmap export, the adapters). They require the Apple symbol graphs.
    strict=1
    if [[ "$(uname -s)" != Darwin && -z "${DOCS_APPLE_GRAPHS:-}" ]]; then
        case "$module" in Diagrams | DiagramEngines) strict= ;; esac
    fi
    echo "== $module"
    "${docc[@]}" convert "Sources/$module/$module.docc" \
        --fallback-display-name "$module" --fallback-bundle-identifier "swift-diagram-engine.$module" \
        --additional-symbol-graph-dir "$work/$module" \
        --output-path "$out/$module.doccarchive" \
        --diagnostics-file "$work/$module-diagnostics.json" \
        ${options[@]+"${options[@]}"}
    if [[ -n "$strict" ]]; then
        python3 "$repo/Scripts/CI/docc-warnings.py" "$work/$module-diagnostics.json"
    fi
    built+=("$module")
done
printf '%s\n' "${built[@]}" > "$out/modules.txt"
echo "documentation in $out"
