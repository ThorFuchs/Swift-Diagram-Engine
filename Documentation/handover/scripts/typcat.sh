#!/bin/sh
# Flatten Examples/Catalog/*/*.typ into a temp dir, compile with the bridge, rasterise.
set -e
CAT=/home/user/swift-typst/Examples/Catalog
W=/tmp/claude-0/s/705305749224/scratchpad/typcat
rm -rf $W; mkdir -p $W/src $W/pdf $W/png
for f in $CAT/*/*.typ; do d=$(basename $(dirname $f)); cp $f $W/src/${d}__$(basename $f); done
cd /tmp/claude-0/s/705305749224/scratchpad/typstcheck
TYPST_DIR=$W/src TYPST_OUT=$W/pdf cargo test --release gallery_check -- --nocapture 2>&1 | grep -E "pages=|compiled|panicked"
if [ "$1" = png ]; then for p in $W/pdf/*.pdf; do [ -s $p ] && pdftoppm -r 60 -png $p $W/png/$(basename $p .typ.pdf); done; fi
