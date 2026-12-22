extends Actor
## Wren, sound thief.
const TOOLS := ["DART PISTOL", "COIN", "PARROT", "VENDING MACHINE"]
var cam: Camera3D; var yaw := 0.0; var pitch := -0.18; var cam_len := 3.3; var cam_off := 0.4; var cam_h := 1.5; var shake := 0.0
var crouch := false; var prone := false; var cover = null; var cover_t := 0.0; var peek := 0.0; var wet := 0.0; var held = null; var _foot_side := 1.0; var bot_aim := false; var hint_low := false
var tool := 0; var aiming := false; var hp := 100.0; var hurt_t := 9.0
var disguised := false; var hidden = null; var dragging = null; var lock := 0.0; var dead := false; var mantling := false
var exposure := 0.0; var last_noise := 0.0; var seen_deploy := 0.0; var moving := 0.0
var rec_t := 0.0; var rec_src = null; var recording := false; var target_i = null; var prompt := ""
var parrot: Node3D; var parrot_state := "wrist"; var pistol: Node3D; var machine: Node3D; var vu: StandardMaterial3D; var arc: MeshInstance3D
var _kick := 0.0; var _bob := 0.0; var guest = null; var air_t := 0.0; var fall_v := 0.0; var _reel := 0.0; var _dart_cd := 0.0; var _heart := 0.0
var bot := false; var bot_dir := Vector3.ZERO; var bot_sprint := false; var bot_rec := false

func _ready():
	G.player = self; setup("wren"); vu = surface_mat("amber")
	cam = Camera3D.new(); cam.top_level = true; cam.fov = 62; cam.near = .08; cam.far = 400; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.current = true
	pistol = G.level.prop("pistol"); pistol.top_level = true; add_child(pistol); pistol.hide(); pistol.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parrot = G.level.prop("parrot"); parrot.top_level = true; add_child(parrot); parrot.hide(); parrot.scale = Vector3.ONE * 1.3
	machine = G.level.prop("vending"); add_child(machine); machine.hide()
	var vl := OmniLight3D.new(); vl.position = Vector3(0, 1.3, .9); vl.omni_range = 3; vl.light_energy = .5; vl.light_color = Color(.85, .95, 1); machine.add_child(vl)
	arc = MeshInstance3D.new(); arc.top_level = true; arc.mesh = ImmediateMesh.new(); var am := StandardMaterial3D.new(); am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; am.albedo_color = Color(1, .65, .2, .55); am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; am.no_depth_test = false; arc.material_override = am; arc.cast_shadow = 0; add_child(arc)

func _unhandled_input(e):
	if not G.started or dead or G.ending and lock > 0: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := G.sens * (.55 if aiming else 1.0); yaw -= e.relative.x * s; pitch = clampf(pitch - e.relative.y * s, -1.2, .9)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT: use_tool()
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP: set_tool((tool + 3) % 4)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: set_tool((tool + 1) % 4)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_1: set_tool(0)
			KEY_2: set_tool(1)
			KEY_3: set_tool(2)
			KEY_4: tool = 3; toggle_disguise()
			KEY_C, KEY_CTRL: toggle_crouch()
			KEY_X: toggle_prone()
			KEY_SPACE: jump()
			KEY_E: interact()
			KEY_F: whistle()
			KEY_V: play_tape()
			KEY_G: recall()
			KEY_Q, KEY_Z: if G.tapes.size(): G.tape_i = (G.tape_i + 1) % G.tapes.size(); G.sfx("ui", null, -8)
			KEY_B: if G.dog_friend and is_instance_valid(G.dog): G.dog.fetch()

func set_tool(i: int):
	if disguised: toggle_disguise()
	tool = i; G.sfx("ui", null, -8)

func headroom(h: float) -> bool:
	for o in [Vector3.ZERO, Vector3(.2, 0, .2), Vector3(-.2, 0, .2), Vector3(.2, 0, -.2), Vector3(-.2, 0, -.2)]:
		if not ray(global_position + o + Vector3.UP * .3, global_position + o + Vector3.UP * h, 3).is_empty(): return false
	return true
func stance(c: bool, p: bool): crouch = c; prone = p; cap.height = .66 if p else (1.05 if c else 1.75); cap.radius = .31 if p else .32; col.position.y = cap.height / 2
func toggle_crouch():
	if disguised: return
	if prone:
		if headroom(1.12): stance(true, false); G.sfx("grab", global_position, -20, .8)
		return
	if crouch and not headroom(1.85): return
	stance(not crouch, false)
func toggle_prone():
	if disguised or dragging != null or busy() or hidden != null or not is_on_floor(): return
	if prone: toggle_crouch(); return
	cover = null; stance(false, true); lock = .22; G.sfx("grab", global_position, -14, .7); G.noise(global_position, 1.5, "step", self)

func busy() -> bool: return lock > 0 or dead or mantling

# ---------------------------------------------------------------- frame
func _physics_process(dt):
	lock = maxf(0, lock - dt); hurt_t += dt; _dart_cd -= dt; last_noise = move_toward(last_noise, 0, dt * 14); seen_deploy = maxf(0, seen_deploy - dt)
	if hurt_t > G.d(3.0, 5.0): hp = minf(100, hp + dt * G.d(24, 14))
	_safe(dt)
	if dead: return
	if not G.started: velocity = Vector3(0, velocity.y - 14 * dt, 0); move_and_slide(); loco(0); return
	var i := Vector2.ZERO
	if not bot:
		i = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var d := Basis(Vector3.UP, yaw) * Vector3(i.x, 0, i.y)
	if bot: d = bot_dir
	if d.length() > 1: d = d.normalized()
	if busy() or hidden != null: d = Vector3.ZERO
	aiming = not bot and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and tool != 3 and not busy() and hidden == null and dragging == null and not prone
	if bot_aim: aiming = true
	var sprint: bool = (Input.is_physical_key_pressed(KEY_SHIFT) or bot_sprint) and not aiming and dragging == null and not disguised
	if sprint and prone: sprint = false
	if sprint and crouch and d != Vector3.ZERO: toggle_crouch()
	hurt_walk = hp < G.d(20, 40); _cover(d, dt, sprint)
	if cover != null: d = _cover_move(d)
	if dragging != null and d.length() > .1: d *= clampf(-d.normalized().dot(fwd()), .15, 1.0)   # pivot first, then pull
	var top := .95 if disguised or prone else (.80 if dragging != null else (1.75 if crouch else (5.0 if sprint and not crouch else (1.5 if aiming else (1.45 if hurt_walk else 2.15)))))
	if sprint and hurt_walk: top = 3.6
	if surface() == "w" and not disguised: top *= .85
	if hidden != null: velocity = Vector3.ZERO; moving = 0; air_t = 0; _exposure(dt); _recorder(dt); _find_target(); return   # no collider while inside a locker
	if mantling: return
	var hv := Vector3(velocity.x, 0, velocity.z).lerp(d * top, 1.0 - exp(-((5.0 if sprint else (8.0 if d != Vector3.ZERO else 9.0)) if is_on_floor() else 2.0) * dt))
	fall_v = minf(velocity.y, 0); velocity = Vector3(hv.x, velocity.y - 14.0 * dt, hv.z)
	var was := is_on_floor(); slide(d * top); moving = Vector2(velocity.x, velocity.z).length()
	if is_on_floor():
		if not was and air_t > .25: _land()
		air_t = 0
	else: air_t += dt
	if global_position.y < -6: hurt(200, global_position)
	_low_hint(d); _holdup(dt)
	if hidden == null: _move_look(d, dt)
	_steps(dt); _hang_body(dt); _exposure(dt); _recorder(dt); _find_target()

func _move_look(d: Vector3, dt: float):
	if aiming: turn_to(-Basis(Vector3.UP, yaw).z, dt, 14)
	elif d.length() > .1: turn_to(d if dragging == null else -d, dt, 3.0 if disguised else (2.4 if dragging != null else 4.5 if prone else (6.0 if moving > 3.5 else 9.0)))
	elif cover != null: turn_to(cover, dt, 8)
	machine.rotation.y = facing
	if disguised: machine.rotation.z = sin(G.time * 11) * .035 * clampf(moving, 0, 1); machine.position.y = absf(sin(G.time * 11)) * .03 * clampf(moving, 0, 1); return
	if busy(): return
	if not is_on_floor() and air_t > .12: play("run", .25, .15); return
	if cover != null and moving > .15:
		play("stealth" if not crouch else "crouch", clampf(moving / (.7 if not crouch else SPEED.crouch), .4, 1.6), .3); pose.speed = moving; return
	if dragging != null:
		pose.speed = moving; pose.plant = true; pose.lean = lerpf(pose.lean, 0, .1); pose.roll = lerpf(pose.roll, 0, .1)
		if moving > .12: play("drag", clampf(moving / SPEED.drag, .35, 1.3), .3)
		else: play("dragidle", 1.0, .35)
		return
	loco(moving, crouch, false, prone)

func _land():
	var s := surface(); G.step_sfx(s, global_position, 2 if air_t < .6 else 6, .8); shake = maxf(shake, clampf(-fall_v * .02, 0, .3)); G.noise(global_position, clampf(-fall_v * (.75 if crouch else 1.35), 2, 16), "step", self)

func _steps(dt):
	if not is_on_floor() or moving < .25: return
	_acc += moving * dt
	var stride := .55 if prone else .42 if dragging != null else .75 if disguised else .9 if crouch else (1.35 if moving > 3 else .9)
	if _acc < stride: return
	_acc = 0; var s := surface(); var r := 1.0 if prone else 1.6 if crouch else (12.0 if moving > 3 else (4.2 if moving > 1.6 else 2.4))
	if disguised: r = 3.0; s = "m"
	r *= {"c": 1.0, "m": 1.4, "w": 1.7}[s]
	_print(); G.step_sfx(s, global_position, -26 if prone else -20 if crouch else (0 if moving > 3 else -9)); G.noise(global_position, r, "step", self)

func _exposure(dt):
	var v := 0.0
	if hidden == null: v = G.light_at(global_position + Vector3.UP * (.35 if prone else .7 if crouch else 1.2), get_world_3d().direct_space_state)
	exposure = lerpf(exposure, v, 1 - exp(-12 * dt))

# ---------------------------------------------------------------- cover, crawl spaces, wet boots
func _wall(dir: Vector3, from := Vector3.ZERO) -> Dictionary: var a := global_position + from + Vector3.UP * .6; var h := ray(a, a + dir * .62, 1); return h if h and absf(h.normal.y) < .3 else {}
func _cover(d: Vector3, dt: float, sprint: bool):
	if prone or disguised or dragging != null or aiming or sprint or busy() or hidden != null or not is_on_floor(): cover = null; cover_t = 0; return
	if cover == null:
		if d.length() < .3 or moving > .6: cover_t = 0; return
		var h := _wall(d.normalized())
		if h and d.normalized().dot(-h.normal) > .7:
			cover_t += dt
			if cover_t > .28: cover = Vector3(h.normal.x, 0, h.normal.z).normalized(); cover_t = 0; G.sfx("grab", global_position, -20, 1.2); if not crouch and ray(global_position + Vector3.UP * 1.45, global_position + Vector3.UP * 1.45 - cover * .8, 1).is_empty(): toggle_crouch()
		else: cover_t = 0
	else:
		if d.dot(cover) > .55:
			cover_t += dt
			if cover_t > .10: cover = null; cover_t = -.2
		else: cover_t = 0
func _cover_move(d: Vector3) -> Vector3:
	peek = move_toward(peek, 0, .02); var al: Vector3 = d - cover * d.dot(cover)
	if al.length() < .25: return Vector3.ZERO
	al = al.normalized(); var side: float = signf(al.dot(Basis(Vector3.UP, yaw).x))
	if _wall(-cover, al * .38).is_empty(): peek = move_toward(peek, side, .10); return Vector3.ZERO   # the corner: lean the camera out
	return al * .62
func _low_hint(d: Vector3):
	hint_low = false
	if prone or busy() or hidden != null or disguised or dragging != null: return
	var f := d.normalized() if d.length() > .2 else fwd()
	var hi := ray(global_position + Vector3.UP * 1.06, global_position + Vector3.UP * 1.06 + f * 1.25, 3)
	if hi and ray(global_position + Vector3.UP * .22, global_position + Vector3.UP * .22 + f * 1.6, 1).is_empty() and ray(global_position + Vector3.UP * .55, global_position + Vector3.UP * .55 + f * 1.6, 1).is_empty(): hint_low = true; G.radio("m_crawl")
## Boots stay wet for a while after the rain. Wet prints on a dry floor can be followed.
func _print():
	if not G.is_indoors(global_position) or surface() == "w": wet = 1.0; return
	for m in G.level.mats: if Vector2(m.x - global_position.x, m.z - global_position.z).length() < 1.0: if wet > .1: wet = 0; if not G.easy: G.toast.emit("Boots wiped. No more wet prints.")
	if wet < .08: return
	_foot_side = -_foot_side; var f := fwd(); G.level.add_print(global_position + f.cross(Vector3.UP) * _foot_side * .10 + f * .1, facing, wet, prone); wet -= .032
	if not G.easy: G.radio("m_prints")
func _holdup(dt):
	if held != null and (not is_instance_valid(held) or held.state != "held"): held = null
	if not aiming or tool != 0: return
	var a := cam.global_position; var c := -cam.global_basis.z
	if bot_aim: c = fwd(); a = global_position + Vector3.UP * 1.3
	for g in G.guards:
		if g.state == "held":
			if g.global_position.distance_to(global_position) < 9: g.cover_t = 2.6
		elif g.can_task() and g.dazed <= 0:
			var v: Vector3 = g.global_position + Vector3.UP * 1.3 - global_position - Vector3.UP * 1.3; var L := v.length()
			if L < 4.6 and g.fwd().dot(-v.normalized()) < .1 and (g.global_position + Vector3.UP * 1.2 - a).normalized().dot(c) > .955 and ray(global_position + Vector3.UP * 1.3, g.global_position + Vector3.UP * 1.3).is_empty(): g.freeze(self); held = g; return

# ---------------------------------------------------------------- recorder
func _recorder(dt):
	recording = (Input.is_physical_key_pressed(KEY_R) or bot_rec) and hidden == null and not dead
	rec_src = null
	for s in G.speaking:
		if s.kind != "" and s.node != self and is_instance_valid(s.node) and s.node.global_position.distance_to(global_position) < (15.0 if s.kind != "snore" else 6.0): rec_src = s
	if recording: _reel += dt * 7
	if recording and rec_src != null:
		rec_t += dt
		if rec_t > .9: G.add_tape(rec_src.kind, rec_src.id); rec_src.kind = ""; rec_t = 0
	else: rec_t = 0

func play_tape():
	if busy() or hidden != null: return
	var k := G.cur_tape()
	if k == "": G.toast.emit("No tapes yet. Hold R near someone who is speaking."); return
	G.play_tape(k, parrot if parrot_state == "out" else self, self)
	_reel += 1

func recall():
	if parrot_state != "out": return
	parrot_state = "fly"; G.sfx("dog_happy", parrot.global_position, -8, 1.5)

# ---------------------------------------------------------------- tools
func aim_point() -> Vector3:
	var a := cam.global_position; var b := a - cam.global_basis.z * 60; var q := PhysicsRayQueryParameters3D.create(a - cam.global_basis.z * 1.2, b, 5); q.exclude = [get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q); return h.position if h else b
func muzzle() -> Vector3: return global_position + Vector3.UP * (1.0 if crouch else 1.42) + fwd() * .35 - fwd().cross(Vector3.UP) * -.18

func use_tool():
	if busy() or hidden != null or dragging != null or prone: return
	match tool:
		0: if aiming: fire()
		1:
			if G.coins <= 0: G.toast.emit("No coins. Try being a vending machine."); return
			G.coins -= 1; throw_it("coin")
		2:
			if parrot_state == "wrist": throw_it("parrot")
			else: play_tape()
		3: toggle_disguise()

func fire():
	if _dart_cd > 0: return
	if G.darts <= 0: G.sfx("ui", null, -4, .6); G.toast.emit("Out of darts"); return
	G.darts -= 1; _dart_cd = .7; shake = .08; pose.jolt(Vector3(-.10, .03, 0)); _kick = 1.0; var a := muzzle(); G.sfx("dart", a, 0); G.noise(a, 3.5, "step", self)
	var tgt := aim_point(); var dir := (tgt - cam.global_position).normalized(); var from := cam.global_position + dir * 1.2
	var hitd := from.distance_to(tgt) + .4
	if G.easy: # a little help with the aim
		for g in G.guards:
			if g.state == "down": continue
			var hd: Vector3 = g.global_position + Vector3.UP * 1.62 - from; var al := hd.dot(dir)
			if al > 0 and al < 26 and Vector2((hd - dir * al).length(), 0).x < .55 + al * .015 and ray(from, g.global_position + Vector3.UP * 1.62).is_empty(): G.sfx("dart_hit", g.global_position + Vector3.UP * 1.6); g.dart(g.global_position + Vector3.UP * 1.62); return
	for l in G.lights:
		if not l.on or l.node == null: continue
		var v: Vector3 = l.shoot - from; var along := v.dot(dir)
		if along > 0 and along < hitd + .6 and (v - dir * along).length() < .42: G.level.break_light(l); return
	var q := PhysicsRayQueryParameters3D.create(from, tgt + dir * .4, 5); q.exclude = [get_rid()]; var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h:
		G.sfx("dart_hit", h.position)
		if h.collider.has_method("dart"): h.collider.dart(h.position)
		else: G.noise(h.position, 4, "ping", self)

func throw_vel() -> Vector3:
	var d := -cam.global_basis.z; return (d + Vector3.UP * .28).normalized() * 13.0
func throw_it(kind: String):
	var n := G.level.prop(kind) as Node3D
	if kind == "parrot": n.queue_free(); n = parrot; n.show(); parrot_state = "air"
	else: G.level.add_child(n); n.scale = Vector3.ONE * 1.6
	G.sfx("grab", global_position, -8); var p := muzzle(); var v := throw_vel(); n.global_position = p; var bounced := 0
	while is_instance_valid(n) and bounced < 3:
		await get_tree().physics_frame
		if not is_inside_tree() or not is_instance_valid(n): return
		var dt := 1.0 / 60; v.y -= 14 * dt; var np := p + v * dt; var h := ray(p, np + v.normalized() * .05, 1)
		if h:
			bounced += 1; p = h.position + h.normal * .03; v = v.bounce(h.normal) * (.38 if kind == "coin" else .15)
			if bounced == 1:
				if kind == "coin": G.sfx("coin", p, 2); G.noise(p, 10.0, "coin", self)
				else: G.sfx("step_m1", p, -4); G.noise(p, 3.0, "coin", self)
			if h.normal.y > .7 and (v.length() < 1.6 or kind == "parrot"): break
		else: p = np
		n.global_position = p; n.rotate_x(dt * 14) if kind == "coin" else n.rotate_y(dt * 9)
		if p.y < -5: break
	if not is_instance_valid(n): return
	if kind == "parrot": parrot_state = "out"; parrot.global_position = p; parrot.rotation = Vector3(0, yaw, 0); G.radio("m_parrot")
	else:
		n.rotation = Vector3.ZERO; get_tree().create_timer(25).timeout.connect(func(): if is_instance_valid(n): n.queue_free())

func toggle_disguise():
	if busy() or hidden != null or dragging != null or not is_on_floor(): return
	if not disguised and not ray(global_position + Vector3.UP * .5, global_position + Vector3.UP * 1.95, 3).is_empty(): G.toast.emit("Not enough headroom"); return
	if prone: toggle_crouch()
	if crouch: toggle_crouch()
	if crouch or prone: return
	cover = null; disguised = not disguised; lock = .35; G.sfx("unfold", global_position, 0, 1.0 if disguised else 1.2); G.noise(global_position, 3, "step", self)
	model.visible = not disguised; machine.visible = disguised; machine.rotation.y = facing
	if disguised:
		facing += PI; machine.rotation.y = facing; model.rotation.y = facing
		for g in G.guards: if g.sees > .1 or g.state == "alert" and g.global_position.distance_to(global_position) < 9: seen_deploy = 12.0
		G.radio("m_vend"); machine.scale = Vector3(1, .05, 1); create_tween().tween_property(machine, "scale", Vector3.ONE, .3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else: guest = null

func whistle():
	if busy() or hidden != null: return
	if cover != null: G.sfx("step_m1", global_position, 0, .8); G.sfx("step_m2", global_position, -2, .8); G.noise(global_position, 8.0, "coin", self); lock = .2; return   # knock on the wall
	G.sfx("lure", global_position, 0); G.noise(global_position, 9.0, "coin", self); lock = .15

# ---------------------------------------------------------------- traversal
func jump():
	if prone: toggle_crouch(); return
	cover = null
	if busy() or disguised or hidden != null or dragging != null or not is_on_floor(): return
	var d := fwd()
	if moving > .3: d = Vector3(velocity.x, 0, velocity.z).normalized()
	for hgt in [.3, .9, 1.5]:
		var h := ray(global_position + Vector3.UP * hgt, global_position + Vector3.UP * hgt + d * .95, 1)
		if h.is_empty() or h.normal.y > .5: continue
		var e: Vector3 = h.position + d * .32; var top := ray(Vector3(e.x, global_position.y + 2.15, e.z), Vector3(e.x, global_position.y + .3, e.z), 1)
		if top.is_empty() or top.normal.y < .7: continue
		var y: float = top.position.y - global_position.y
		if y < .3 or y > 2.0: continue
		if not ray(global_position + Vector3.UP * (y + .35), top.position + Vector3.UP * .35, 3).is_empty(): continue
		_mantle(top.position, d, y); return
	if crouch: toggle_crouch(); return
	velocity.y = 4.6
	if moving > .5: velocity += d * .9
	G.step_sfx(surface(), global_position, -6)

func _mantle(to: Vector3, d: Vector3, y: float):
	if prone: stance(true, false)
	mantling = true; pose.plant = false; velocity = Vector3.ZERO; var from := global_position; var T := .28 + y * .26; var t := 0.0
	var ledge := to - d * .28; var side := d.cross(Vector3.UP) * .22
	if not ray(to + Vector3.UP * .2, to + Vector3.UP * 1.8, 3).is_empty() and not crouch: stance(true, false)
	facing = atan2(d.x, d.z); model.rotation.y = facing; play("creep2", .8, .15); G.sfx("grab", from, -10); G.noise(from, 2.5, "step", self)
	while t < T:
		await get_tree().physics_frame
		if not is_inside_tree(): return
		t += 1.0 / 60; var k := clampf(t / T, 0, 1); var up := smoothstep(0, .72, k); var f := smoothstep(.55, 1, k)
		global_position = Vector3(lerpf(from.x, to.x, f), lerpf(from.y, to.y + .02, up), lerpf(from.z, to.z, f))
		pose.r_target = ledge + side; pose.l_target = ledge - side; pose.r_w = 1.0 - f; pose.l_w = 1.0 - f
	pose.r_w = 0; pose.l_w = 0; mantling = false; G.step_sfx(surface(), global_position, -12)

# ---------------------------------------------------------------- interaction
func _find_target():
	prompt = ""; target_i = null
	if busy(): return
	if hidden != null: prompt = "[E]  Step out"; target_i = {"k": "unhide"}; return
	if disguised:
		if is_instance_valid(guest) and guest.state == "drink" and guest.global_position.distance_to(global_position) < 1.7: prompt = "[E]  Dispense justice"; target_i = {"k": "vend", "g": guest}
		return
	if dragging != null:
		for l in G.level.lockers:
			if l.body == null and l.pos.distance_to(global_position) < 2.4 and absf(l.pos.y - global_position.y) < 1.0: prompt = "[E]  Hide body in the locker"; target_i = {"k": "stash", "l": l}; return
		var e: Dictionary = G.level.sea_edge(global_position, 2.6)
		if not e.is_empty() and _edge_free(e): prompt = "[E]  Throw into the water"; target_i = {"k": "toss", "e": e}; return
		prompt = "[E]  Let go"; target_i = {"k": "drop"}; return
	var best := 1.75; var f := fwd()
	for g in G.guards:
		var v: Vector3 = g.global_position - global_position; var d := v.length()
		if d > best or absf(v.y) > 1.0: continue
		if g.state == "held":
			best = d; prompt = "[E]  Shake down" if not g.robbed else "[E]  Put to sleep"; target_i = {"k": "rob" if not g.robbed else "ko", "g": g}; continue
		if g.state == "down": 
			if not g.stashed: best = d; prompt = "[E]  Drag"; target_i = {"k": "drag", "g": g}
		elif g.fwd().dot(-v.normalized()) < .25 or g.state == "sleep" or g.dazed > 0: best = d * .7; prompt = "[E]  Take down"; target_i = {"k": "ko", "g": g}
	for l in G.level.lockers:
		var d: float = l.pos.distance_to(global_position)
		if d < best and l.body == null: best = d; prompt = "[E]  Hide inside"; target_i = {"k": "hide", "l": l}
	if parrot_state == "out" and parrot.global_position.distance_to(global_position) < best: best = parrot.global_position.distance_to(global_position); prompt = "[E]  Pick up Parrot"; target_i = {"k": "parrot"}
	for it in G.level.inter:
		if not it.on: continue
		var d: float = it.pos.distance_to(global_position + Vector3.UP * .9)
		if d < it.r and d < best + .8: best = minf(best, d); prompt = "[E]  " + it.text; target_i = {"k": "it", "it": it}

func interact():
	if busy() or target_i == null: return
	var t = target_i
	match t.k:
		"rob": t.g.shake_down()
		"ko":
			if prone: toggle_crouch()
			lock = 1.9; stance(false, false); var g = t.g; facing = atan2(g.global_position.x - global_position.x, g.global_position.z - global_position.z); model.rotation.y = facing
			play("idle", .6, .2); G.sfx("takedown", global_position, -2); G.noise(global_position, 2.5, "step", self); _choke(g)
		"vend":
			lock = .8; var g = t.g; G.sfx("takedown", global_position, 2); G.sfx("vend", global_position, 0, .8); g.taken(self); g.stash(global_position); G.toast.emit("SOLD OUT"); guest = null; _wobble()
		"drag":
			if prone: toggle_crouch()
			if not crouch: toggle_crouch()
			_lift(t.g)
		"drop": dragging.drop_body(); dragging = null
		"stash": _stow(t.l)
		"toss": _toss(t.e)
		"hide": hidden = t.l; lock = .3; model.hide(); global_position = t.l.stand; velocity = Vector3.ZERO; col.disabled = true; G.sfx("lever", global_position, -12, 1.6)
		"unhide": hidden = null; lock = .25; model.show(); col.disabled = false; G.sfx("lever", global_position, -12, 1.4); G.noise(global_position, 3, "step", self)
		"parrot": parrot_state = "wrist"; parrot.hide(); G.sfx("grab", global_position, -8)
		"it": t.it.fn.call(t.it)

func _wobble():
	for i in 10:
		machine.rotation.z = randf_range(-.09, .09)
		await get_tree().create_timer(.06).timeout
		if not is_inside_tree(): return
	machine.rotation.z = 0

func _choke(g):
	g.seize(self); var tick := 0; var t := 0.0; var back: Vector3 = -g.fwd()
	while t < 1.55:
		await get_tree().physics_frame
		if not is_inside_tree() or not is_instance_valid(g): return
		if dead or g.state == "down": break
		var ddt := get_physics_process_delta_time(); t += ddt; tick += 1; var want: Vector3 = g.global_position + back * .40; global_position = global_position.lerp(Vector3(want.x, global_position.y, want.z), .15); facing = lerp_angle(facing, g.facing, .2); model.rotation.y = facing
		var n: Vector3 = g.bone_pos("Neck") + g.fwd() * .13 + Vector3.DOWN * .02; pose.r_target = n; pose.l_target = n + back * .16 + Vector3.UP * .06 - g.fwd().cross(Vector3.UP) * .08; pose.r_w = minf(1, t * 5); pose.l_w = pose.r_w; pose.grip_r = .9; pose.grip_l = .9; pose.lean = lerpf(pose.lean, -.16, .1)
		if tick % 21 == 0: g.pose.jolt(Vector3(randf_range(-.10, .16), randf_range(-.2, .2), randf_range(-.14, .14))); pose.jolt(Vector3(randf_range(-.05, .05), randf_range(-.08, .08), 0)); G.step_sfx(surface(), global_position, -16)
	pose.r_w = 0; pose.l_w = 0
	if is_instance_valid(g): g.taken(self)

func _hang_body(_dt: float):
	if dragging == null: return
	if not is_instance_valid(dragging) or dragging.state != "down": dragging = null; return
	if _lift_t < 1.0: return
	if air_t > .35: dragging.drop_body(); dragging = null; G.toast.emit("Lost your grip"); return
	# his heels follow like a trailer, and swing clear of walls
	var grip := global_position + fwd() * .46; var want := Vector2(_heel.x - grip.x, _heel.z - grip.z); var off := clampf(angle_difference(facing, atan2(want.x, want.y)), -.5, .5)
	for k in 11:
		var a: float = facing + off + ceilf(k / 2.0) * .2 * (1.0 if (k % 2 == 0) == (off > 0) else -1.0)
		if ray(grip + Vector3.UP * .4, grip + Vector3.UP * .3 + Vector3(sin(a), 0, cos(a)) * 1.25).is_empty(): off = angle_difference(facing, a); break
	_trail = lerp_angle(_trail, facing + off, 1 - exp(-10 * _dt)); _heel = grip + Vector3(sin(_trail), 0, cos(_trail)) * 1.1
	dragging.haul(grip, _trail, ap.current_animation_position / maxf(ap.current_animation_length, .01) if clip == "drag" else _ph, 1.0)
	if clip == "drag": _ph = ap.current_animation_position / ap.current_animation_length

## turn on the spot with the body, so that he ends up on the far side
func _swing(to: Vector3, face: float, time: float) -> bool:
	var g = dragging; lock = 9.0; velocity = Vector3.ZERO; var from := global_position; var f0 := facing; var t := 0.0; time = maxf(time, absf(angle_difference(f0, face)) * .42)
	while t < time:
		await get_tree().physics_frame
		if not is_inside_tree(): return false
		if dead or dragging != g or not is_instance_valid(g) or g.state != "down": lock = 0.0; return false
		t += get_physics_process_delta_time(); var a := smoothstep(0.0, 1.0, t / time); global_position = from.lerp(to, a); facing = lerp_angle(f0, face, a); model.rotation.y = facing; play("drag", .9, .25)
	return true
func _edge_free(e: Dictionary) -> bool:
	var to: Vector3 = e.at - e.out * .80 + Vector3.UP * global_position.y; var q := PhysicsShapeQueryParameters3D.new(); q.shape = cap; q.transform = Transform3D(Basis.IDENTITY, to + Vector3.UP * (cap.height * .5 + .08)); q.collision_mask = 1
	return ray(to + Vector3.UP * .5, e.at + e.out * 1.2 + Vector3.UP * .5).is_empty() and get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
func _toss(e: Dictionary):
	var g = dragging
	if not await _swing(e.at - e.out * .80 + Vector3.UP * global_position.y, atan2(e.out.x, e.out.z), .6): return
	play("dragidle", 1.0, .2); lock = .5; pose.jolt(Vector3(-.30, 0, 0)); await get_tree().create_timer(.22).timeout
	if not is_inside_tree() or dragging != g or dead or g.state != "down": return
	dragging = null; pose.jolt(Vector3(.75, 0, 0)); shake = maxf(shake, .08); G.sfx("grab", global_position, -4, .7); g.toss(e.out)
func _stow(l: Dictionary):
	var g = dragging; l.body = g; var inn := -Vector3(sin(l.rot), 0, cos(l.rot))
	if not await _swing(Vector3(l.pos.x, global_position.y, l.pos.z) - inn * .62, atan2(inn.x, inn.z), .55): l.body = null; return
	lock = .4; pose.jolt(Vector3(.45, 0, 0)); dragging = null; g.stash(l.pos); G.sfx("lever", l.pos, -8, 1.3); G.noise(l.pos, 2.0, "step", self); G.toast.emit("OUT OF SIGHT\nnobody will find him in there")
	var r0: float = l.node.rotation.z
	for k in 9:
		if not is_inside_tree(): return
		l.node.rotation.z = r0 + sin(k * 2.2) * .022 * (1 - k / 9.0); await get_tree().create_timer(.03).timeout
	l.node.rotation.z = r0

var _heel := Vector3.ZERO; var _trail := 0.0; var _lift_t := 1.0; var _ph := 0.0
## step round to his head, bend down, hook both arms under his shoulders
func _lift(g):
	dragging = g; g.grab_body(); _lift_t = 0.0; lock = 9.0; velocity = Vector3.ZERO; var h: Vector3 = g.rag.at("Hips"); var u: Vector3 = g.rag.at("Chest") - h; u.y = 0; u = u.normalized() if u.length() > .05 else -fwd()
	var from := global_position; var to := Vector3(h.x, from.y, h.z) + u * .75; var mid := Vector3(h.x, from.y + .55, h.z)
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = cap; q.transform = Transform3D(Basis.IDENTITY, to + Vector3.UP * (cap.height * .5 + .08)); q.collision_mask = 1
	if ray(mid, to + Vector3.UP * .55) or not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() or ray(to + Vector3.UP * .4, to + Vector3.DOWN * .3).is_empty():
		to = from; u = from - h; u.y = 0; u = u.normalized() if u.length() > .05 else -fwd()   # no room at his head: turn him round instead
	var walk := from.distance_to(to); var t1 := clampf(walk / 1.9, 0, .8) if walk > .15 else 0.0; var t := 0.0; var f1 := atan2(-u.x, -u.z); var f0 := facing
	while t < t1 + .75:
		await get_tree().physics_frame
		if not is_inside_tree(): return
		if dead or dragging != g or not is_instance_valid(g) or g.state != "down": break
		var dt := get_physics_process_delta_time(); t += dt; var a := smoothstep(0.0, 1.0, t / t1) if t < t1 else 1.0; global_position = from.lerp(to, a); var b := clampf((t - t1) / .75, 0, 1)
		facing = lerp_angle(f0, f1, clampf(t / (t1 + .15), 0, 1)); model.rotation.y = facing
		if t < t1: play("crouch", .8, .2)
		else: play("dragidle", 1.0, .35)
		_lift_t = minf(b, .99); g.haul(to + Vector3(-u.x, 0, -u.z) * .46, f1, 0.0, clampf(b * 1.35 - .35, 0, 1))
	lock = 0.0; _lift_t = 1.0; _trail = f1; _heel = global_position + fwd() * 1.56; _ph = 0.0
	if dragging == g and g.state == "down": G.sfx("grab", global_position, -10, .75)

# ---------------------------------------------------------------- damage
func hurt(d: float, from: Vector3):
	if dead or G.ending: return
	hp -= d; hurt_t = 0; shake = maxf(shake, .35); G.sfx("hurt", null, -2); G.hud.hit(from); var hd := (global_position - from).rotated(Vector3.UP, -facing).normalized(); pose.jolt(Vector3(hd.z * .35, hd.x * .3, -hd.x * .25)); velocity *= .45
	if hidden != null: interact()
	if disguised: lock = 0; toggle_disguise()
	if hp <= 0: die()

## Easy: the tape only rewinds to the last quiet moment, not the whole area
var _calm_t := 0.0; var roofed := false
func _safe(dt):
	if Engine.get_physics_frames() % 10 == 0: roofed = prone and not headroom(1.1)
	if not G.easy: return
	var ok: bool = G.grace <= 0 and get_tree().get_nodes_in_group("cctv").all(func(k): return k.aware <= 0) and G.phase == "calm" and is_on_floor() and hidden == null and not disguised and not prone and global_position.y > -.6 and G.guards.all(func(g): return g.state in ["down", "sleep"] or g.aware < .1 and g.global_position.distance_to(global_position) > 11) and (not is_instance_valid(G.listener) or G.listener.global_position.distance_to(global_position) > 10)
	_calm_t = _calm_t + dt if ok else 0.0
	if _calm_t > 1.5: _calm_t = 0; G.safe_pos = [G.checkpoint, global_position]
func die():
	if dead: return
	dead = true; dragging = null; held = null; cover = null; G.stats.rewinds += 1; pose.r_w = 0; pose.l_w = 0; pistol.hide(); arc.hide(); model.show(); machine.hide()
	collapse(Vector3(-fwd().x, .1, -fwd().z) * .8); G.music(""); G.hush(self); G.hud.tape_end()

# ---------------------------------------------------------------- visuals
func _process(dt):
	var gp := get_global_transform_interpolated().origin
	if disguised: gp.y += .1
	cam_h = lerpf(cam_h, .48 if prone else .95 if crouch else 1.5, 1 - exp(-9 * dt)); cam_len = lerpf(cam_len, 1.35 if aiming else (3.9 if disguised else (2.0 if prone else (2.6 if G.is_indoors(gp) else 3.3))), 1 - exp(-8 * dt)); if cover == null: peek = move_toward(peek, 0, dt * 4)
	cam_off = lerpf(cam_off, .48 if aiming else (.32 if absf(peek) < .05 else peek * 1.05), 1 - exp(-8 * dt)); cam.fov = lerpf(cam.fov, 48.0 if aiming else 62.0, 1 - exp(-9 * dt))
	if G.started and not G.hud.cine:
		var b := Basis.from_euler(Vector3(pitch, yaw, 0)); var piv := gp + Vector3.UP * cam_h; var s := piv + b.x * cam_off; var sg := signf(cam_off); var h := ray(piv, s + b.x * .15 * sg, 1)
		if h: s = piv + b.x * sg * maxf(0, piv.distance_to(h.position) - .2)
		var e := s + b.z * cam_len; h = ray(s, e + b.z * .2, 1)
		if h: e = s + b.z * maxf(.25, s.distance_to(h.position) - .25)
		shake = move_toward(shake, 0, dt * .8); _bob += dt * (1.2 + moving * 2.1); var sw := .004 + .0016 * moving + .002 * (pose.breath - 1.0); b = b * Basis.from_euler(Vector3(sin(_bob * 2.0) * sw * .7, sin(_bob) * sw * .6, sin(_bob) * sw * .5))
		cam.global_transform = Transform3D(b, e + Vector3(randf() - .5, randf() - .5, randf() - .5) * shake * .25)
		if hidden == null and not disguised and not dead: model.visible = e.distance_to(piv) > (.55 if not prone else .75)
	_reel += dt * (.6 + moving * .15); pose.reel = _reel
	# VU meter on the back = health, flickers with the noise you make
	var hc := Color(1.0, .52, .12).lerp(Color(1, .04, .02), 1 - hp / 100.0); vu.emission = hc; vu.emission_energy_multiplier = 1.2 + last_noise * .35 + (sin(G.time * 12) * .5 + .5) * (1 - hp / 100.0) * 4
	if hp < 45 and not dead:
		_heart -= dt
		if _heart <= 0: _heart = .95; G.sfx("heart", null, 0)
	_kick = move_toward(_kick, 0, dt * 5); pose.grip_r = .8 if aiming and tool == 0 else (.55 if moving > 3 else (.0 if prone else .25)); pose.grip_l = .7 if aiming and tool == 0 or recording else (.55 if moving > 3 else (.0 if prone else .25))
	var gun := aiming and tool == 0; pistol.visible = gun
	if not mantling and (lock <= 0 or dragging != null):
		if aiming or parrot_state == "fly":
			var a := aim_point() if aiming else parrot.global_position; var sh := bone_pos("RightArm") if tool == 0 else bone_pos("LeftArm"); var dir := (a - sh).normalized(); var hand := sh + dir * (.47 - _kick * .06) + Vector3.UP * (.02 + _kick * .05)
			if gun:
				pistol.global_transform = Transform3D(Basis.looking_at(-dir), hand + dir * .1 + Vector3.UP * .05); pose.r_target = hand; pose.l_target = hand + Vector3.DOWN * .03 + dir * .02; pose.r_w = lerpf(pose.r_w, 1, dt * 14); pose.l_w = lerpf(pose.l_w, .95, dt * 14)
			else: pose.l_target = hand; pose.l_w = lerpf(pose.l_w, 1, dt * 14); pose.r_w = lerpf(pose.r_w, 0, dt * 14)
			pose.look = a; pose.look_w = lerpf(pose.look_w, .8, dt * 8)
		elif recording:
			var tg: Vector3 = rec_src.node.global_position + Vector3.UP * 1.5 if rec_src != null and is_instance_valid(rec_src.node) else bone_pos("Chest") + fwd() * 4 + Vector3.UP * .2
			var sh := bone_pos("LeftArm"); pose.l_target = sh + (tg - sh).normalized() * .45; pose.l_w = lerpf(pose.l_w, 1, dt * 9); pose.look = tg; pose.look_w = lerpf(pose.look_w, .8, dt * 8); pose.r_w = lerpf(pose.r_w, 0, dt * 9)
		elif dragging != null and is_instance_valid(dragging):
			var f: Vector3 = dragging.fwd()
			for sd in ["Left", "Right"]:
				var at: Vector3 = dragging.skel.get_global_transform_interpolated() * dragging.skel.get_bone_global_pose(dragging.skel.find_bone(sd + "Arm")).origin + Vector3.DOWN * .09 + f * .05
				if sd == "Left": pose.l_target = at
				else: pose.r_target = at
			pose.r_w = lerpf(pose.r_w, 1.0 if _lift_t > .3 else 0.0, dt * 7); pose.l_w = pose.r_w; pose.grip_l = .7; pose.grip_r = .7; pose.look_w = lerpf(pose.look_w, 0, dt * 6)
		else: pose.l_w = lerpf(pose.l_w, 0, dt * 9); pose.r_w = lerpf(pose.r_w, 0, dt * 9); pose.look_w = lerpf(pose.look_w, 0, dt * 6)
	if parrot_state == "fly":
		var to := gp + Vector3.UP * 1.2; parrot.global_position = parrot.global_position.move_toward(to, dt * 14) + Vector3.UP * sin(G.time * 40) * .02; parrot.rotation.y = atan2(to.x - parrot.global_position.x, to.z - parrot.global_position.z)
		if parrot.global_position.distance_to(to) < .3: parrot_state = "wrist"; parrot.hide(); G.sfx("tape_on", gp, 0)
	var im: ImmediateMesh = arc.mesh; im.clear_surfaces()
	if aiming and (tool == 1 or tool == 2 and parrot_state == "wrist"):
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP); var p := muzzle(); var v := throw_vel(); var r := cam.global_basis.x * .012
		for k in 90:
			im.surface_add_vertex(p - r); im.surface_add_vertex(p + r); v.y -= 14.0 / 60; var np := p + v / 60; var h := ray(p, np, 1)
			if h: p = h.position; im.surface_add_vertex(p - r * 9); im.surface_add_vertex(p + r * 9); break
			p = np
		im.surface_end()
