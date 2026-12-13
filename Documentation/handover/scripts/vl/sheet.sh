#!/bin/sh
# sheet.sh mode regex height -> out/sheet-<mode>.png
cd "$(dirname "$0")/out"
bg=white; [ "$1" = dark ] && bg='#1e1e1e'
{ echo "<html><body style=\"background:$bg;color:#888;font:12px sans-serif;margin:8px\">"
  for f in $(ls $1 | grep -E "$2"); do echo "<div style=\"display:inline-block;vertical-align:top;margin:6px;border:1px solid #8884\"><div>$f</div><img src=\"$1/$f\"></div>"; done
  echo "</body></html>"; } > sheet.html
google-chrome --headless --disable-gpu --no-sandbox --hide-scrollbars --screenshot=sheet-$1.png --window-size=1500,${3:-2500} file://$PWD/sheet.html 2>/dev/null
