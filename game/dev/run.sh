# usage: run.sh tag args...   (stops early on script errors)
tag=$1; shift
timeout ${T:-55} /d/Programs/Godot/Godot_v4.8-stable_win64_console.exe res://main.tscn -- "$@" > dev/log_$tag.txt 2>&1 &
p=$!; while kill -0 $p 2>/dev/null; do sleep 1; if [ $(grep -c "SCRIPT ERROR" dev/log_$tag.txt) -gt 30 ]; then kill $p; echo "killed: error flood"; fi; done
grep -vE "Unreferenced|string_name.cpp|leaked|PagedAll|paged_all|backtrace" dev/log_$tag.txt | sort | uniq -c | sort -rn | head -${N:-25}
