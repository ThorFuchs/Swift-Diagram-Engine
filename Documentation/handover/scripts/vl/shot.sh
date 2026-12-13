#!/bin/sh
# shot.sh light|dark width height -> out/<mode>.png
cd "$(dirname "$0")/out" && google-chrome --headless --disable-gpu --no-sandbox --hide-scrollbars --screenshot=$1.png --window-size=${2:-1500},${3:-3000} --virtual-time-budget=2000 file://$PWD/$1.html 2>/dev/null
