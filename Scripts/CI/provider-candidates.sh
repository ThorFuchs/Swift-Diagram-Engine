#!/bin/bash
# Lets a fresh CI machine resolve Package.swift before Swift-DiagramKit 0.3.2
# and Swift-Composition-Graphics 0.2.0 are released: it clones the reviewed
# commits, tags the clones and points git at them. The manifest stays as it
# will be released. Once a tag exists upstream, that package is left alone.
#
# Remove this script and its CI steps when both versions are released.
#
#   provider-candidates.sh <folder> [git config file]
#
# It changes the global git configuration unless a file is given. For local
# use, give one, run SwiftPM with GIT_CONFIG_GLOBAL set to it, and give
# SwiftPM a cache of its own (--cache-path), or the local tags stay there.
set -euo pipefail

folder=${1:?a folder for the clones}
config=(--global)
[ $# -lt 2 ] || config=(--file "$2")
mkdir -p "$folder"
folder=$(cd "$folder" && pwd)

candidate() { # package, version, commit
    local url=https://github.com/ThorFuchs/$1.git
    if [ -n "$(git ls-remote --tags "$url" "refs/tags/$2")" ]; then
        echo "$1 $2 is released"
        return
    fi
    git clone --quiet "$url" "$folder/$1"
    git -C "$folder/$1" fetch --quiet origin "$3"
    git -C "$folder/$1" tag "$2" "$3"
    git config "${config[@]}" "url.file://$folder/$1.insteadOf" "$url"
    echo "$1 $2 is a candidate: $3"
}

candidate Swift-DiagramKit 0.3.2 9441a96d0478c0d8df6f1a3c069f44d98d22179e

# Swift-Composition-Graphics#12 has no published commit yet. Until then: main
# with the manifest change that the issue describes, and nothing else.
composition=https://github.com/ThorFuchs/Swift-Composition-Graphics.git
if [ -z "$(git ls-remote --tags "$composition" refs/tags/0.2.0)" ]; then
    git clone --quiet "$composition" "$folder/Swift-Composition-Graphics"
    cd "$folder/Swift-Composition-Graphics"
    git checkout --quiet --detach 3947afbce4c4e4fa5a63c50d415a7608e5e08821
    python3 - <<'PATCH'
manifest = open('Package.swift').read()
for old, new in [
    ('Swift-DesignTokens.git", from: "0.2.1")', 'Swift-Styles.git", "0.1.0"..<"0.2.0", traits: ["FontResolution"])'),
    ('package: "Swift-DesignTokens"', 'package: "Swift-Styles"'),
]:
    assert old in manifest, old
    manifest = manifest.replace(old, new)
open('Package.swift', 'w').write(manifest)
PATCH
    git -c user.name=candidate -c user.email=candidate@example.invalid -c commit.gpgsign=false \
        commit --quiet --all --message "Candidate: DesignTokens from Swift-Styles"
    git -c tag.gpgsign=false tag 0.2.0
    git config "${config[@]}" "url.file://$folder/Swift-Composition-Graphics.insteadOf" "$composition"
    echo "Swift-Composition-Graphics 0.2.0 is main 3947afb with Swift-Styles in the manifest"
fi
