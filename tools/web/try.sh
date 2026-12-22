#!/bin/bash
# bash try.sh <seconds> [game args]  rebuild the test variant, run it in Edge, add newly seen shaders to the warm-up list
cd /d/Projects/games/stealthy; for d in scripts shaders; do cp -r game/$d build/web_src/; done; cp game/dev/*.gd build/web_src/dev/; cp tools/web/shell.html build/web_src/
[ -n "$SKIP" ] || tools/.venv/Scripts/python tools/webbuild.py export --dev | grep -v " MB index"
DUMP=build/dump_$(date +%s) node tools/web/browser.cjs $1 end -- --dev "${@:2}" 2>&1 | grep -v "at:\|\[[0-9]\] _\|backtrace" | cut -c1-${W:-230}; tools/.venv/Scripts/python tools/webbuild.py shaders
