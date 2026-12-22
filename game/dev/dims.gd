extends SceneTree
func _init():
	for f in ["props"]:
		var s = load("res://assets/models/%s.glb" % f).instantiate()
		for c in s.get_children(): if c is MeshInstance3D: print(c.name, " ", c.mesh.get_aabb())
	quit()
