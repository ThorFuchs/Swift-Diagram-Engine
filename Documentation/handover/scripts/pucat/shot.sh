#!/bin/bash
# shot.sh <type> [height]  -> png/<type>.png
cd /tmp/claude-0/s/705305749224/scratchpad/pucat
cat=/home/user/swift-plantuml/Examples/Catalog
mkdir -p png
node check.mjs $cat/$1 out-light/$1 gv light | sed 's/^/L /'
node check.mjs $cat/$1 out-dark/$1 gv dark | grep -v '^ok' | sed 's/^/D /'
for m in light dark; do for f in out-$m/$1/*.svg; do cp "$f" "out-$m/$1__$(basename $f)"; done; done
node sheet.mjs out-light out-dark $1 png/$1.html
google-chrome --headless=new --no-sandbox --disable-gpu --hide-scrollbars --window-size=2300,${2:-2600} --screenshot=png/$1.png file://$PWD/png/$1.html >/dev/null 2>&1
echo shot png/$1.png
