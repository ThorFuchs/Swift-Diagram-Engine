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
candidate Swift-Composition-Graphics 0.2.0 7f54311ac964c0be03ae36e6744f64fa3b622fc0
