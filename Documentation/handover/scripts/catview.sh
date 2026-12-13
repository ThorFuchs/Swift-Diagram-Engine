#!/bin/bash
# usage: catview.sh file.dot[@engine] ... -> renders PNGs into $S/catview/
S=/tmp/claude-0/s/705305749224/scratchpad
G=$S/gvcheck/target/debug/gvcheck
mkdir -p $S/catview
for arg in "$@"; do
  f=${arg%@*}; e=dot; [[ "$arg" == *@* ]] && e=${arg#*@}
  name=$(basename "$f" .dot)
  $G - "$e" < "$f" > $S/catview/$name.svg || { echo "FAIL $f"; continue; }
  w=$(grep -o '<svg width="[0-9]*pt" height="[0-9]*pt"' $S/catview/$name.svg | grep -o '[0-9]*' | head -1)
  h=$(grep -o '<svg width="[0-9]*pt" height="[0-9]*pt"' $S/catview/$name.svg | grep -o '[0-9]*' | tail -1)
  W=$(( w*4/3 + 20 )); H=$(( h*4/3 + 20 ))
  printf '<html><body style="margin:0;background:white"><img src="%s.svg"></body></html>' "$name" > $S/catview/$name.html
  timeout 60 google-chrome --headless --no-sandbox --disable-gpu --hide-scrollbars --screenshot=$S/catview/$name.png --window-size=$W,$H "file://$S/catview/$name.html" >/dev/null 2>&1
  echo "$S/catview/$name.png ${w}x${h}"
done
