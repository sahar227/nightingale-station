#!/bin/bash
# bash look.sh shot...   render the lite path on this PC, compare with the desktop shots in game/dev/web/fp_*.png -> cmp.jpg
cd /d/Projects/games/stealthy; for d in scripts shaders; do cp -r game/$d build/web_src/; done; cp game/dev/*.gd build/web_src/dev/ 2>/dev/null
timeout 90 /d/Programs/Godot/Godot_v4.8-stable_win64_console.exe --path build/web_src --disable-vsync res://main.tscn -- --dev shots "$@" easy > build/look.log 2>&1
grep -E "avgfps" build/look.log | cut -c1-150; grep -E -A3 "SCRIPT ERROR|SHADER ERROR" build/look.log | head -20
[ $(grep -c avgfps build/look.log) -eq $# ] || { echo INCOMPLETE; exit 1; }
for n in "$@"; do cp build/web_src/dev/s_$n.png game/dev/web/li_$n.png; done; cd game; ../tools/.venv/Scripts/python dev/web/cmp.py fp li "$@"
