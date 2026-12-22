cd /d/Projects/games/stealthy/game
timeout 72 /d/Programs/Godot/Godot_v4.8-stable_win64_console.exe --disable-vsync res://main.tscn -- --dev sim pt_$1 $2 2>&1 | grep -v "Leaked\|RID\|at: \|leaked\|^$" | head -${3:-70}
