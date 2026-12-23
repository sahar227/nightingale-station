#!/bin/bash
# quick check: does every script load?  bash dev/parse.sh   (exit 1 if not)
cd "$(dirname "$0")/.."; E=$(timeout 40 /d/Programs/Godot/Godot_v4.8-stable_win64_console.exe --headless --quit-after 60 res://main.tscn -- --dev parse 2>&1 | grep -A1 -E "SCRIPT ERROR|SHADER ERROR" | grep -v "^--" | awk '!s[$0]++' | head -${1:-14}); [ -z "$E" ] && echo parsed || { echo "$E"; exit 1; }
