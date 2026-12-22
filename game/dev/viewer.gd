extends Node3D
func _ready():
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(.16,.18,.21); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.5,.6,.8); e.ambient_light_energy = .5; e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.glow_enabled = true; we.environment = e; add_child(we)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 35, 0); l.shadow_enabled = true; l.light_energy = 2.0; add_child(l)
	var l2 := OmniLight3D.new(); l2.position = Vector3(0, 3, -4); l2.omni_range = 14; l2.light_energy = 3; l2.light_color = Color(.6,.8,1); add_child(l2)
	var f := MeshInstance3D.new(); f.mesh = PlaneMesh.new(); f.mesh.size = Vector2(60,60); f.material_override = Mats.world("Concrete034", Color(.4,.4,.4)); add_child(f)
	var cam := Camera3D.new(); cam.fov = 40; add_child(cam)
	var mode := OS.get_cmdline_user_args()[0]
	if mode == "chars":
		var x := -2.2
		for c in ["wren","wren","guard","guard","tallow"]:
			var n: Node3D = load("res://assets/models/%s.glb" % c).instantiate(); Mats.apply(n); add_child(n); n.position.x = x; x += 1.15
			if c == "tallow": n.scale *= 1.25
			var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
			if x < -0.5 or c == "guard" and x > 1.0: n.rotation.y = 2.6
			else: n.rotation.y = .3
			ap.play("idle"); ap.seek(.5, true); ap.pause()
		cam.position = Vector3(0.2, 1.35, 4.4); cam.look_at(Vector3(0.2, 1.05, 0))
	elif mode == "close":
		var i := 0
		for c in ["wren", "guard", "tallow", "wren"]:
			var n: Node3D = load("res://assets/models/%s.glb" % c).instantiate(); Mats.apply(n); add_child(n); n.position = Vector3(i * 1.0 - 1.5, 0 if c != "tallow" else -.15, 0); n.rotation.y = .35 if i < 3 else PI - .5
			var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false); ap.play("sneak" if i == 0 else "idle"); ap.seek(.5, true); ap.pause(); i += 1
		cam.position = Vector3(0, 1.5, 2.7); cam.look_at(Vector3(0, 1.35, 0))
	elif mode == "study":
		var i := 0
		for c in ["wren", "wren", "guard", "guard"]:
			var n: Node3D = load("res://assets/models/%s.glb" % c).instantiate(); Mats.apply(n); add_child(n); n.position = Vector3(i * .95 - 1.42, 0, 0); n.rotation.y = [.5, PI + .6, .5, PI + .6][i]
			var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false); ap.play("walk"); ap.seek(.35, true); ap.pause(); i += 1
		cam.position = Vector3(0, 1.0, 3.0); cam.look_at(Vector3(0, .95, 0)); cam.fov = 44
	elif mode == "strip":
		var A := OS.get_cmdline_user_args(); var who := A[1]; var r := 0
		for a in A.slice(2):
			for k in 10:
				var n: Node3D = load("res://assets/models/%s.glb" % who).instantiate(); Mats.apply(n); add_child(n); n.position = Vector3(k * 1.15 - 5.2, 0, -r * 2.6); n.rotation.y = PI / 2
				var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false); ap.play(a); ap.seek(ap.current_animation_length * k / 10.0, true); ap.pause()
			r += 1
		cam.position = Vector3(0, 3.2, 7.2 + r * .4); cam.fov = 52; cam.look_at(Vector3(0, .3, -r * .9))
	elif mode == "anims":
		var i := 0
		for a in ["walk","run","run2","sneak","creep","creep2","stealth","idle","look","torch","search","drink","fall","getup"]:
			for k in 4:
				var n: Node3D = load("res://assets/models/%s.glb" % ("wren" if i % 2 else "guard")).instantiate(); Mats.apply(n); add_child(n); n.position = Vector3((i % 7) * 4.6 + k * 1.05 - 15.5, 0, -(i / 7) * 5.0); n.rotation.y = .9
				var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false); ap.play(a); ap.seek(ap.current_animation_length * k / 4.0 if a != "fall" and a != "getup" else ap.current_animation_length * k / 3.02, true); ap.pause()
			i += 1
		cam.position = Vector3(0, 7, 17); cam.fov = 62; cam.look_at(Vector3(0, .4, -2))
	else:
		var p: Node3D = load("res://assets/models/props.glb").instantiate(); Mats.apply(p); add_child(p); var i := 0
		for c in p.get_children():
			if c.name == "lighthouse": c.hide(); continue
			c.position = Vector3((i % 8) * 3.4 - 12, 1.0 if String(c.name) in ["pistol","rifle","coin","parrot","doghead","dogbody","dogupper","doglower","cctv","breaker"] else 0.0, -(i / 8) * 4.5 + 4); i += 1
			if String(c.name) in ["pistol","rifle","coin","parrot"]: c.scale *= 3
		cam.position = Vector3(0, 7, 15); cam.fov = 60; cam.look_at(Vector3(0, .5, -2))
	for i in 12: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("res://dev/%s.png" % mode); get_tree().quit()
