extends SceneTree
func _init():
	for f in DirAccess.get_files_at("res://scripts"): if f.ends_with(".gd"): load("res://scripts/" + f)
	load("res://dev/dev.gd"); quit()
