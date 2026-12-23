# usage: bash dev/sims.sh group...   runs up to 3 headless sims at once
cd "$(dirname "$0")/.." ; bash dev/parse.sh || exit 1
one(){ timeout ${T:-75} /d/Programs/Godot/Godot_v4.8-stable_win64_console.exe --headless res://main.tscn -- --dev sim $1 $([[ $1 = easy || $1 = whole ]] && echo easy) > dev/log_sim_$1.txt 2>&1; echo "== $1 (exit $?)"; grep -E "FAIL|SIM |    |SCRIPT ERROR" dev/log_sim_$1.txt | grep -vE "^ +(at|GDS|\[|<)" | sort -u -k1,200 | head -${N:-25}; grep -A1 "SCRIPT ERROR" dev/log_sim_$1.txt | grep "at:" | sort | uniq -c | head -5; }
export -f one; printf '%s\n' "$@" | xargs -P 3 -I{} bash -c 'one {}'
