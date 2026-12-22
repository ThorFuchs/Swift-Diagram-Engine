#!/usr/bin/env bash
# Builds and checks the documentation site for one source checkout.
#
#   bash Scripts/Docs/site.sh --out DIR [--source DIR] [--inputs DIR]
#        [--linux-manifest FILE] [--mode preview|release]
#        [--tag TAG --release-url URL --release-date ISO8601]
#        [--expect-modules A,B,...] [--external]
#
# The scripts and page design come from this checkout (the tooling); the
# package that is documented comes from --source, by default this checkout.
# DIR must not exist or be empty: the script deletes nothing.
#
#   1. Scripts/Docs/inputs.py runs every example of the site with the source's
#      own code. This needs macOS. --inputs takes a finished result instead,
#      such as the docs-site-inputs artifact of a workflow run, so that the
#      pages can be worked on anywhere.
#   2. Scripts/CI/docs.sh (this checkout's) builds one DocC archive per product
#      of the source, for static hosting below /<pathPrefix>/<Module>/.
#   3. Scripts/Docs/site.py assembles the site, Scripts/Docs/check-site.py checks it.
#
# Adapted from Scripts/Docs/site.sh of Swift Math Engine (Apache-2.0).
#
# Preview locally:  bash Scripts/Docs/site.sh --out /tmp/site
#                   python3 Scripts/Docs/serve.py /tmp/site
set -euo pipefail

tooling="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source_dir="$tooling"
out="" inputs="" mode="preview"
page_options=()
check_options=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --out) out="$2"; shift 2 ;;
        --source) source_dir="$2"; shift 2 ;;
        --inputs) inputs="$2"; shift 2 ;;
        --mode) mode="$2"; shift 2 ;;
        --linux-manifest | --release-url | --release-date) page_options+=("$1" "$2"); shift 2 ;;
        --tag) page_options+=("$1" "$2"); check_options+=(--expect-version "${2#v}"); shift 2 ;;
        --expect-modules) check_options+=("$1" "$2"); shift 2 ;;
        --external) check_options+=("$1"); shift ;;
        *) echo "unknown option $1" >&2; exit 2 ;;
    esac
done
[[ -n "$out" ]] || { echo "usage: site.sh --out DIR [options]" >&2; exit 2; }
source_dir="$(cd "$source_dir" && pwd)"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
[[ -z "$(ls -A "$out")" ]] || { echo "error: $out is not empty" >&2; exit 1; }
work="$(mktemp -d)"

config="$tooling/Docs/Site/site.json"
setting() { python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])' "$config" "$1"; }
prefix="$(setting pathPrefix)"
repository="$(setting repository)"
sha="$(git -C "$source_dir" rev-parse HEAD)"
tooling_sha="$(git -C "$tooling" rev-parse HEAD)"
echo "== Documenting $source_dir at $sha ($mode) with the tooling at $tooling_sha"

if [[ -z "$inputs" ]]; then
    inputs="$work/inputs"
    python3 "$tooling/Scripts/Docs/inputs.py" --source "$source_dir" --out "$inputs"
fi

# SITE_ARCHIVES reuses the DocC archives of an earlier build with the same source.
archives="${SITE_ARCHIVES:-$work/archives}"
if [[ ! -f "$archives/modules.txt" ]]; then
    echo "== DocC archives"
    DOCS_SOURCE="$source_dir" DOCS_HOSTING_BASE="$prefix" \
        DOCS_SOURCE_URL="https://github.com/$repository/blob/$sha" \
        bash "$tooling/Scripts/CI/docs.sh" "$archives"
fi

echo "== Site"
python3 "$tooling/Scripts/Docs/site.py" --tooling "$tooling" --tooling-sha "$tooling_sha" \
    --source "$source_dir" --sha "$sha" --archives "$archives" --inputs "$inputs" --out "$out" --mode "$mode" \
    ${page_options[@]+"${page_options[@]}"}

echo "== Checks"
[[ -n "${GITHUB_STEP_SUMMARY:-}" ]] && check_options+=(--report "$GITHUB_STEP_SUMMARY")
python3 "$tooling/Scripts/Docs/check-site.py" "$out" --source "$source_dir" --expect-sha "$sha" \
    ${check_options[@]+"${check_options[@]}"}
