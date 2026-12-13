#!/bin/bash
# sheets.sh <type> ... : one PNG per type with its three examples
cd /tmp/claude-0/s/705305749224/scratchpad/antv
for t in "$@"; do
  names=$(ls out | grep "^${t}__" | grep -v -- '-dark.svg' | sed 's/\.svg$//' | sort -t_ -k3 | tr '\n' ',' | sed 's/,$//')
  node sheet.mjs out "$names" "sheet-$t.png"
done
