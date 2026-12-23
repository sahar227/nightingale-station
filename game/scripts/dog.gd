extends CharacterBody3D
## Biscuit. A very good robot. Obeys whoever plays the whistle.
var handler; var friend := false; var agent: NavigationAgent3D; var model := Node3D.new(); var body: Node3D; var head: Node3D; var legs: Array = []
var facing := 0.0; var gait := 0.0; var state := "heel"; var st := 0.0; var aware := 0.0; var tgt := Vector3.ZERO; var eye: StandardMaterial3D; var _n := 0; var _acc := 0.0; var wag := 0.0; var follow_i := 0.0; var light: OmniLight3D
func _ready():
	G.dog = self; add_child(model); body = G.level.prop("dogbody"); model.add_child(body); body.position.y = .5; head = G.level.prop("doghead"); body.add_child(head); head.position = Vector3(0, .07, .32)
	eye = StandardMaterial3D.new(); eye.emission_enabled = true; eye.emission = Color(.4, .85, 1); eye.emission_energy_multiplier = 5
	for i in head.mesh.get_surface_count(): if head.mesh.surface_get_material(i).resource_name == "dogeye": head.set_surface_override_material(i, eye)
	for c in [Vector3(.15, 0, .24), Vector3(-.15, 0, .24), Vector3(.15, 0, -.24), Vector3(-.15, 0, -.24)]:
		var u: Node3D = G.level.prop("dogupper"); body.add_child(u); u.position = c; var l: Node3D = G.level.prop("doglower"); u.add_child(l); l.position = Vector3(0, -.25, 0); legs.append([u, l])
	light = OmniLight3D.new(); light.light_color = Color(.4, .85, 1); light.omni_range = 2.2; light.light_energy = .7; head.add_child(light); light.position = Vector3(0, .05, .35)
	var c := CollisionShape3D.new(); var s := SphereShape3D.new(); s.radius = .3; c.shape = s; c.position.y = .3; add_child(c); collision_layer = 4; collision_mask = 3
	agent = NavigationAgent3D.new(); agent.path_desired_distance = .5; add_child(agent); tgt = global_position; friend = G.dog_friend
	if friend: state = "follow"
var _chase_cd := 0.0; var _calm := 0.0; var _ease := 0.0
func come_to(p: Vector3): if state in ["heel", "sniff"]: tgt = p; agent.target_position = p
func dart(_at): G.toast.emit("The dart bounces off Biscuit. Biscuit is disappointed in you."); G.sfx("bark", global_position); G.noise(global_position, 12, "bark", self)
func hear(p: Vector3, r: float, kind: String, _src):
	if friend or state in ["warn", "chase"] or kind == "bark": return
	if _src != null and _src == G.player and kind == "step" and r >= 8.0 and global_position.distance_to(p) < 20.0 and _chase_cd <= 0 and G.grace <= 0 and not G.is_indoors(p):   # nobody runs in his yard
		state = "chase"; st = 7; _chase_cd = 16; G.sfx("bark", global_position, 2); G.toast.emit("BISCUIT HEARD YOU RUN\nhe is only fast, not cruel"); return
	if global_position.distance_to(p) < r * .9: state = "sniff"; st = 5; tgt = p; agent.target_position = p
func hear_tape(p: Vector3, kind: String, src):
	if kind != "whistle" or global_position.distance_to(p) > 30: return
	G.sfx("dog_happy", global_position, 2); wag = 3
	if not friend: friend = true; G.dog_friend = true; G.toast.emit("BISCUIT IS YOURS NOW\n[B]  send him to bother a guard")
	state = "follow"; aware = 0
	if src and p.distance_to(src.global_position) > 3: state = "fetchpos"; tgt = p; agent.target_position = p; st = 6
func fetch():
	var best = null; var bd := 32.0
	for g in G.guards:
		if g.can_task() and g.global_position.distance_to(global_position) < bd: bd = g.global_position.distance_to(global_position); best = g
	if best == null: G.sfx("dog_happy", global_position, 0, .8); G.toast.emit("Biscuit sees nobody to bother"); return
	state = "bother"; st = 14; tgt = best.global_position; set_meta("g", best); G.sfx("dog_happy", global_position, 0)
func _physics_process(dt):
	_n += 1; wag = maxf(0, wag - dt); var P = G.player; var spd := 0.0; st -= dt; _chase_cd -= dt; _ease -= dt
	match state:
		"chase":
			var d := global_position.distance_to(P.global_position); spd = 6.1 if d > 2.2 else 0.0; tgt = P.global_position
			if _n % 10 == 0: agent.target_position = tgt
			if st <= 0 or P.hidden != null or P.disguised or G.is_indoors(P.global_position): state = "sniff"; st = 4; agent.target_position = global_position; tgt = global_position
			elif d < 2.4: state = "warn"; st = G.d(2.8, 2.0); _calm = 0; aware = 1; G.sfx("dog_happy", global_position, 0, .55); facing = atan2(P.global_position.x - global_position.x, P.global_position.z - global_position.z)
		"heel":
			if is_instance_valid(handler) and handler.state != "down":
				var h: Vector3 = handler.global_position + handler.fwd().rotated(Vector3.UP, .9) * 1.6
				if _n % 15 == 0: tgt = h; agent.target_position = h
			spd = 2.8 if global_position.distance_to(tgt) > 3 else (1.5 if global_position.distance_to(tgt) > .8 else 0.0)
		"sniff":
			spd = 2.2 if global_position.distance_to(tgt) > .9 else 0.0
			if st <= 0: state = "heel"
		"warn":
			# stand still or crouch and he calms down; or get clear of him
			_calm = _calm + dt if P.moving < .3 or P.crouch or P.hidden != null or P.disguised else 0.0
			if _calm > 0: st = maxf(st, .15)   # doing the right thing always works
			if _calm > 1.0: state = "heel"; aware = 0; _ease = 7; wag = 1.5; G.sfx("dog_happy", global_position, -2, 1.1); G.toast.emit("BISCUIT LETS IT GO")
			elif st <= 0 and global_position.distance_to(P.global_position) > G.d(5.5, 7.0): state = "heel"; aware = 0; _ease = 5   # backed off in time
			elif st <= 0: _ease = 6; G.sfx("bark", global_position, 4); G.noise(global_position, 26, "bark", self); G.tattle(P.global_position, "Biscuit smelled you"); state = "heel"; aware = 0
		"follow":
			var d := global_position.distance_to(P.global_position)
			if _n % 15 == 0: agent.target_position = P.global_position
			tgt = P.global_position; spd = 0.0 if d < 1.9 else (5.2 if d > 5 else 2.4)
		"fetchpos":
			spd = 4 if global_position.distance_to(tgt) > .8 else 0.0
			if st <= 0: state = "follow"
		"bother":
			var g = get_meta("g")
			if not is_instance_valid(g) or g.state == "down" or st <= 0: state = "follow"
			else:
				if _n % 10 == 0: agent.target_position = g.global_position
				tgt = g.global_position; var d := global_position.distance_to(tgt); spd = 4.8 if d > 1.7 else 0.0
				if d < 2.2 and g.can_task(): g.dazed = 2.6; g.aware = 0; g.look_dir = global_position - g.global_position; wag = 1; if _n % 70 == 0: G.sfx("dog_happy", global_position, 3)
	if not friend and state not in ["warn", "chase"] and not P.dead and G.started:
		var v: Vector3 = P.global_position - global_position; var d := v.length()
		var sees: bool = _ease <= 0 and d < 9 and P.hidden == null and not P.disguised and Vector3(sin(facing), 0, cos(facing)).angle_to(v) < 1.0 and P.exposure > .1 and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * .5, P.global_position + Vector3.UP * .7, 1)).is_empty()
		aware = clampf(aware + (dt * (1.5 - d / 9) * G.d(.5, 1.0) if sees else -dt * .4), 0, 1)
		if aware >= 1: state = "warn"; st = G.d(2.8, 2.0); _calm = 0; G.sfx("dog_happy", global_position, 0, .55); facing = atan2(v.x, v.z)
	var mv := Vector3.ZERO
	if spd > 0: mv = agent.get_next_path_position() - global_position; mv.y = 0; mv = mv.normalized() * spd if mv.length() > .05 else Vector3.ZERO
	velocity = Vector3(move_toward(velocity.x, mv.x, dt * 18), velocity.y - 14 * dt, move_toward(velocity.z, mv.z, dt * 18)); move_and_slide()
	var s := Vector2(velocity.x, velocity.z).length()
	if s > .2: facing = lerp_angle(facing, atan2(velocity.x, velocity.z), 1 - exp(-9 * dt))
	model.rotation.y = facing; gait += s * dt * 5.2; _acc += s * dt
	if _acc > .42: _acc = 0; G.sfx("servo", global_position, -10, randf_range(.9, 1.2), 14)
	var amp := clampf(s * .35, 0, .62)
	for i in 4:
		var ph := gait + (PI if i in [1, 2] else 0.0); var sw := sin(ph) * amp; legs[i][0].rotation.x = -.45 + sw; legs[i][1].rotation.x = .9 - maxf(0, cos(ph)) * amp * 1.2
	body.position.y = .455 + absf(sin(gait)) * .018 * amp * 3; body.rotation = Vector3(-.04 * amp, sin(G.time * 18) * .12 if wag > 0 else 0.0, sin(gait) * .03 * amp)
	head.rotation = Vector3(sin(G.time * 1.7) * .08 + (.35 if state == "sniff" and s < .2 else 0.0), sin(G.time * .9) * .3 if state != "warn" else 0.0, sin(G.time * 9) * .25 if wag > 0 else 0.0)
	var c := Color(.4, .85, 1).lerp(Color(1, .05, .02), aware if state != "warn" else 1.0) if not friend else Color(.3, 1, .45); eye.emission = c; light.light_color = c
