# usage: T=75 bash dev/pt.sh <name> [easy]
timeout ${T:-75} /d/Programs/Godot/Godot_v4.8-stable_win64_console.exe --headless res://main.tscn -- --dev sim pt_$1 $2 > dev/pt/log_$1_$2.txt 2>&1; echo "exit $?"
grep -vE "^ +(at|GDS|\[|<)|^level |Unreferenced|leaked|PagedAll|paged_all|backtrace|string_name|^Godot|^OpenGL|^Vulkan|^$|WARNING|dev start|^ERROR|utilities.cpp" dev/pt/log_$1_$2.txt | head -${N:-80}
