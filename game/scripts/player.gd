extends Actor
## Wren, sound thief.
const TOOLS := ["DART PISTOL", "COIN", "PARROT", "VENDING MACHINE"]
var cam: Camera3D; var yaw := 0.0; var pitch := -0.18; var cam_len := 3.3; var cam_off := 0.4; var cam_h := 1.5; var shake := 0.0
var crouch := false; var prone := false; var cover = null; var cover_t := 0.0; var peek := 0.0; var wet := 0.0; var held = null; var _foot_side := 1.0; var bot_aim := false; var hint_low := false
var tool := 0; var aiming := false; var hp := 100.0; var hurt_t := 9.0
var disguised := false; var hidden = null; var dragging = null; var lock := 0.0; var dead := false; var mantling := false
var exposure := 0.0; var last_noise := 0.0; var seen_deploy := 0.0; var moving := 0.0
var rec_t := 0.0; var rec_seen := -9.0; var rec_got := -9.0; var rec_src = null; var recording := false; var target_i = null; var prompt := ""
var parrot: Node3D; var parrot_state := "wrist"; var pistol: Node3D; var machine: Node3D; var vu: StandardMaterial3D; var arc: MeshInstance3D
var _kick := 0.0; var _bob := 0.0; var guest = null; var air_t := 0.0; var fall_v := 0.0; var _reel := 0.0; var _dart_cd := 0.0; var _heart := 0.0
var bot := false; var bot_dir := Vector3.ZERO; var bot_sprint := false; var bot_rec := false

func _ready():
	G.player = self; setup("wren"); vu = surface_mat("amber")
	cam = Camera3D.new(); cam.top_level = true; cam.fov = 62; cam.near = .08; cam.far = 420; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.current = true
	pistol = G.level.prop("pistol"); pistol.top_level = true; add_child(pistol); pistol.hide(); pistol.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parrot = G.level.prop("parrot"); parrot.top_level = true; add_child(parrot); parrot.hide(); parrot.scale = Vector3.ONE * 1.3
	machine = G.level.prop("vending"); add_child(machine); machine.hide()
	var vl := OmniLight3D.new(); vl.position = Vector3(0, 1.3, .9); vl.omni_range = 3; vl.light_energy = .5; vl.light_color = Color(.85, .95, 1); machine.add_child(vl)
	arc = MeshInstance3D.new(); arc.top_level = true; arc.mesh = ImmediateMesh.new(); var am := StandardMaterial3D.new(); am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; am.albedo_color = Color(1, .65, .2, .55); am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; am.no_depth_test = false; arc.material_override = am; arc.cast_shadow = 0; add_child(arc)

var side := 1.0; var _arm := 3.3; var _piv := Vector3.ZERO; var _fov := 0.0; var _bheld := 0.0; var _look_idle := 9.0
func _unhandled_input(e):
	if not G.started or dead or G.ending and lock > 0: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if wheel: _wheel_v = (_wheel_v + e.relative * .02).limit_length(1.0); return
		var s := G.sens * (.55 if aiming else 1.0); yaw -= e.relative.x * s; pitch = clampf(pitch - e.relative.y * s * (-1.0 if G.invert else 1.0), -1.2, .9); _look_idle = 0
	elif story:
		if e is InputEventKey and e.pressed and not e.echo and Pad.act(e.physical_keycode) == KEY_E or e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_X: interact()
		return
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT: use_tool()
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP: set_tool((tool + 3) % 4)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: set_tool((tool + 1) % 4)
		elif e.button_index == MOUSE_BUTTON_MIDDLE: side = -side
	elif e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_A: jump()
			JOY_BUTTON_X: interact()
			JOY_BUTTON_Y: play_tape()
			JOY_BUTTON_DPAD_LEFT: set_tool((tool + 3) % 4)
			JOY_BUTTON_DPAD_RIGHT: set_tool((tool + 1) % 4)
			JOY_BUTTON_DPAD_UP: whistle()
			JOY_BUTTON_DPAD_DOWN:
				if parrot_state == "out": recall()
				elif G.dog_friend and is_instance_valid(G.dog): G.dog.fetch()
			JOY_BUTTON_RIGHT_STICK: side = -side
	elif e is InputEventJoypadButton and e.button_index == JOY_BUTTON_B and _bheld < .35: toggle_crouch()
	elif e is InputEventKey and e.pressed and not e.echo:
		match Pad.act(e.physical_keycode):
			KEY_1: set_tool(0)
			KEY_2: set_tool(1)
			KEY_3: set_tool(2)
			KEY_4: tool = 3; toggle_disguise()
			KEY_C: toggle_crouch()
			KEY_CTRL: if not OS.has_feature("web"): toggle_crouch()   # Ctrl+W would close the tab
			KEY_X: toggle_prone()
			KEY_SPACE: jump()
			KEY_TAB: side = -side
			KEY_E: interact()
			KEY_F: whistle()
			KEY_V: play_tape()
			KEY_G: recall()
			KEY_B: if G.dog_friend and is_instance_valid(G.dog): G.dog.fetch()

## tap Q: next tape. Hold Q: the world slows and all your voices fan out around you
var wheel := false; var _wheel_v := Vector2.ZERO; var _qt := 0.0; var wheel_i := 0
func _tape_wheel(real: float):
	var q: bool = not bot and (Pad.held(KEY_Q) or Pad.down(JOY_BUTTON_LEFT_SHOULDER)) and not dead and G.tapes.size() > 0
	if q:
		_qt += real
		if _qt > .2 and not wheel and G.tapes.size() > 1: wheel = true; wheel_i = G.tape_i % G.tapes.size(); _wheel_v = Vector2.ZERO; G.slow(true); G.sfx("tape_on", null, -4)
		if wheel:
			var st := Pad.stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y); if st.length() > .4: _wheel_v = st
			if _wheel_v.length() > .35: var n := G.tapes.size(); var i := posmod(roundi((_wheel_v.angle() + PI / 2) / TAU * n), n); if i != wheel_i: wheel_i = i; G.sfx("ui", null, -6)
	elif _qt > 0:
		if wheel:
			wheel = false; G.tape_i = wheel_i if _qt > .38 or wheel_i != G.tape_i % G.tapes.size() else (G.tape_i + 1) % G.tapes.size();   # a slow frame can stretch a tap
			G.slow(false); G.sfx("ui_ok", null, -6)
		elif G.tapes.size() and _qt < .3: G.tape_i = (G.tape_i + 1) % G.tapes.size(); G.sfx("ui", null, -8)
		_qt = 0.0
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
	if hurt_t > G.d(4.0, 5.0): hp = minf(100, hp + dt * G.d(15, 14))
	_safe(dt)
	if _want_e > 0:
		_want_e -= dt; if not busy(): _want_e = 0; _find_target(); interact()
	if dead: return
	if not G.started: velocity = Vector3(0, velocity.y - 14 * dt, 0); move_and_slide(); loco(0); return
	var i := Vector2.ZERO
	if not bot:
		i = Vector2(float(Pad.held(KEY_D)) - float(Pad.held(KEY_A)), float(Pad.held(KEY_S)) - float(Pad.held(KEY_W)))
		i += Pad.stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y); _pad(dt)
	_steer = i.length() > .1; var d := Basis(Vector3.UP, yaw) * Vector3(i.x, 0, i.y)
	if bot: d = bot_dir
	if d.length() > 1: d = d.normalized()
	if busy() or hidden != null: d = Vector3.ZERO
	aiming = not bot and (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Pad.trig(JOY_AXIS_TRIGGER_LEFT)) and tool != 3 and not busy() and hidden == null and dragging == null and not prone
	if bot_aim: aiming = true
	if story: aiming = false
	if prone and not bot and tool != 3 and not busy() and (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Pad.trig(JOY_AXIS_TRIGGER_LEFT)) and headroom(1.12): toggle_crouch()
	var sprint: bool = (Pad.held(KEY_SHIFT) or Pad.down(JOY_BUTTON_LEFT_STICK) or _psprint or bot_sprint) and not aiming and dragging == null and not disguised
	if sprint and prone: sprint = false
	if sprint and crouch and d != Vector3.ZERO: toggle_crouch()
	hurt_walk = hp < G.d(20, 40); _cover(d, dt, sprint)
	if cover != null: d = _cover_move(d)
	if dragging != null and d.length() > .1: d *= clampf(-d.normalized().dot(fwd()), .15, 1.0)   # pivot first, then pull
	var top := .95 if disguised or prone else (1.2 if dragging != null else (1.95 if crouch else (5.5 if sprint and not crouch else (1.6 if aiming else (1.45 if hurt_walk else (1.6 if _slow() else 3.15))))))
	if sprint and hurt_walk: top = 3.6
	if surface() == "w" and not disguised: top *= .85
	if hidden != null: velocity = Vector3.ZERO; moving = 0; air_t = 0; _exposure(dt); _recorder(dt); _find_target(); return   # no collider while inside a locker
	if mantling: return
	var hv := Vector3(velocity.x, 0, velocity.z).lerp(d * top, 1.0 - exp(-((9.5 if sprint else (9.0 if d != Vector3.ZERO else 12.0)) if is_on_floor() else 2.0) * dt))
	fall_v = minf(velocity.y, 0); velocity = Vector3(hv.x, velocity.y - 14.0 * dt, hv.z)
	var was := is_on_floor(); slide(d * top); moving = Vector2(velocity.x, velocity.z).length()
	if is_on_floor():
		if not was and air_t > .25: _land()
		air_t = 0
	else: air_t += dt
	if global_position.y < -6: hurt(200, global_position)
	_low_hint(d); _holdup(dt); _reticle()
	if hidden == null: _move_look(d, dt)
	_steps(dt); _hang_body(dt); _exposure(dt); _recorder(dt); _find_target()

## the last room: no tools, no hurry, only hands
var story := false
func _slow() -> bool: return story or bot_slow or Pad.held(KEY_ALT)
var bot_slow := false
## stick look, trigger fire, B: tap crouch, hold crawl; pushing the stick click in once keeps you running
var _psprint := false; var _rt := false
func _pad(dt: float):
	var l := Pad.stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	if l != Vector2.ZERO:
		_look_idle = 0; var q := l * l.length() * (1.35 if aiming else 2.9) * (G.sens / .0025) * dt / maxf(Engine.time_scale, .24); yaw -= q.x; pitch = clampf(pitch - q.y * .72 * (-1.0 if G.invert else 1.0), -1.2, .9)
		if aiming: _assist(dt)
	if Pad.down(JOY_BUTTON_LEFT_STICK): _psprint = true
	elif Pad.stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y).length() < .5 or crouch or aiming: _psprint = false
	var rt := Pad.trig(JOY_AXIS_TRIGGER_RIGHT)
	if rt and not _rt: use_tool()
	_rt = rt
	if Pad.down(JOY_BUTTON_B):
		if _bheld < .35 and _bheld + dt >= .35: toggle_prone()
		_bheld += dt
	else: _bheld = 0.0
## a stick is no mouse: lean gently towards a head near the crosshair
func _assist(dt: float):
	var c := -cam.global_basis.z; var best = null; var bd := .16
	for g in G.guards:
		if g.state == "down" or g.global_position.distance_to(global_position) > 24: continue
		var a := c.angle_to(g.global_position + Vector3.UP * 1.62 - cam.global_position); if a < bd: bd = a; best = g
	if best == null: return
	var v: Vector3 = (best.global_position + Vector3.UP * 1.62 - cam.global_position).normalized(); yaw = lerp_angle(yaw, atan2(-v.x, -v.z), dt * 2.2); pitch = lerpf(pitch, asin(clampf(v.y, -1, 1)), dt * 2.2)

var _steer := false   # a move key is down: nothing else may turn the camera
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
	var stride := .55 if prone else .5 if dragging != null else .75 if disguised else .9 if crouch else (1.45 if moving > 4 else 1.15 if moving > 2.4 else .9)
	if _acc < stride: return
	_acc = 0; var s := surface(); var r := 1.0 if prone else 1.6 if crouch else (12.0 if moving > 4 else (5.2 if moving > 2.4 else 2.4))
	if disguised: r = 3.0; s = "m"
	r *= {"c": 1.0, "m": 1.4, "w": 1.7}[s]
	_print(); G.step_sfx(s, global_position, -26 if prone else -20 if crouch else (0 if moving > 4 else -7 if moving > 2.4 else -12)); G.noise(global_position, r, "step", self)

func _exposure(dt):
	var v := 0.0
	if hidden == null: v = G.light_at(global_position + Vector3.UP * (.35 if prone else .7 if crouch else 1.2), get_world_3d().direct_space_state)
	exposure = lerpf(exposure, v, 1 - exp(-12 * dt))

# ---------------------------------------------------------------- cover, crawl spaces, wet boots
func _wall(dir: Vector3, from := Vector3.ZERO) -> Dictionary: var a := global_position + from + Vector3.UP * .6; var h := ray(a, a + dir * .62, 1); return h if h and absf(h.normal.y) < .3 else {}
func _cover(d: Vector3, dt: float, sprint: bool):
	if prone or disguised or dragging != null or aiming or sprint or busy() or hidden != null or not is_on_floor(): cover = null; cover_t = 0; return
	if cover != null and ray(global_position + Vector3.UP * .5, global_position + Vector3.UP * .5 - cover * .95, 1).is_empty(): cover = null; cover_t = -.2; return   # the wall was a door, and it opened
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
	if hi and ray(global_position + Vector3.UP * .22, global_position + Vector3.UP * .22 + f * 1.6, 3).is_empty() and ray(global_position + Vector3.UP * .55, global_position + Vector3.UP * .55 + f * 1.6, 3).is_empty(): hint_low = true; G.radio("m_crawl")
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
	recording = (Pad.held(KEY_R) or Pad.down(JOY_BUTTON_RIGHT_SHOULDER) or bot_rec) and hidden == null and not dead
	rec_src = null
	for s in G.speaking:
		if s.kind != "" and s.node != self and is_instance_valid(s.node) and s.node.global_position.distance_to(global_position) < (15.0 if s.kind != "snore" else 6.0): rec_src = s
	if rec_src != null: rec_seen = G.time
	if recording: _reel += dt * 7
	if words != null: return
	if recording and rec_src != null:
		rec_t += dt
		if rec_t > .9: rec_seen = -9.0; rec_got = G.time; G.add_tape(rec_src.kind, rec_src.id); rec_src.kind = ""; rec_t = 0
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

## what the crosshair rests on: 0 nothing, 1 a body, 2 a head (Easy bends the dart a little towards it)
var aim_on := 0; var aim_g = null
func _reticle():
	aim_on = 0; aim_g = null
	if not aiming or tool != 0: return
	var from := cam.global_position; var dir := -cam.global_basis.z
	for g in G.guards:
		if g.state == "down": continue
		var hp3: Vector3 = g.bone_pos("Head") + Vector3.UP * .06; var hd: Vector3 = hp3 - from; var al := hd.dot(dir); if al < 0 or al > 34: continue
		var off := (hd - dir * al).length(); var clear := ray(from + dir * .6, hp3).is_empty()
		if clear and off < G.d(.20 + al * .008, .13 + al * .002): aim_on = 2; aim_g = g; return
	var q := PhysicsRayQueryParameters3D.create(from + dir * 1.2, from + dir * 40, 5); q.exclude = [get_rid()]; var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h and h.collider in G.guards and h.collider.state != "down": aim_on = 1; aim_g = h.collider
func fire():
	if _dart_cd > 0: return
	if G.darts <= 0: G.sfx("ui", null, -4, .6); G.toast.emit("Out of darts"); return
	G.darts -= 1; _dart_cd = .55; shake = .16; pitch += .014; Pad.rumble(.2, .5, .08); pose.jolt(Vector3(-.10, .03, 0)); _kick = 1.0; var a := muzzle(); G.sfx("dart", a, 0); G.noise(a, 3.5, "step", self); _reticle()
	var tgt := aim_point(); var dir := (tgt - cam.global_position).normalized(); var from := cam.global_position + dir * 1.2; var hitd := from.distance_to(tgt) + .4
	if aim_on == 2:
		var at: Vector3 = aim_g.bone_pos("Head"); _dart_fly(a, at); G.sfx("dart_hit", at); G.sfx("hitmark", null, -4); G.hud.hitmark = G.time; G.hud.hithead = true; aim_g.dart(aim_g.global_position + Vector3.UP * 1.62); return
	for l in G.lights:
		if not l.on or l.node == null: continue
		var v: Vector3 = l.shoot - from; var along := v.dot(dir)
		if along > 0 and along < hitd + .6 and (v - dir * along).length() < .42: _dart_fly(a, l.shoot); G.level.break_light(l); return
	var q := PhysicsRayQueryParameters3D.create(from, tgt + dir * .4, 5); q.exclude = [get_rid()]; var h := get_world_3d().direct_space_state.intersect_ray(q)
	_dart_fly(a, h.position if h else tgt)
	if h:
		G.sfx("dart_hit", h.position)
		if h.collider.has_method("dart"): G.hud.hitmark = G.time; G.hud.hithead = false; G.sfx("hitmark", null, -9, .75); h.collider.dart(h.position)
		else: G.noise(h.position, 4, "ping", self); G.level.spark(h.position, h.normal)
## the dart itself: a quick bright needle with a tail
func _dart_fly(a: Vector3, b: Vector3):
	var L := a.distance_to(b); if L < .6: return
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(.012, .012, minf(1.6, L * .5)); mi.mesh = bm; var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; mt.albedo_color = Color(1, .72, .35, .9); mi.material_override = mt; mi.cast_shadow = 0; G.level.add_child(mi)
	mi.global_position = a; mi.look_at(b, Vector3.UP if absf((b - a).normalized().y) < .95 else Vector3.RIGHT); var t := mi.create_tween(); t.tween_property(mi, "global_position", b, L / 110.0); t.tween_property(mt, "albedo_color:a", 0.0, .06); t.tween_callback(mi.queue_free)

func throw_vel() -> Vector3:
	var d := -cam.global_basis.z; return (d + Vector3.UP * .28).normalized() * 13.0
func throw_it(kind: String):
	var n := G.level.prop(kind) as Node3D
	if kind == "parrot": n.queue_free(); n = parrot; n.show(); parrot_state = "air"
	else: G.level.add_child(n); n.scale = Vector3.ONE * 1.6
	G.sfx("throw", global_position, -4); _throw = 1.0; pose.jolt(Vector3(.16, -.22, 0)); var p := muzzle(); var v := throw_vel(); n.global_position = p; var bounced := 0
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
	if kind == "parrot":
		parrot_state = "out"; parrot.global_position = p; parrot.rotation = Vector3(0, yaw, 0)
		if G.tapes.size() and not dead:   # it speaks as soon as it lands
			await get_tree().create_timer(.35).timeout
			if is_inside_tree() and parrot_state == "out" and not dead: G.play_tape(G.cur_tape(), parrot, self)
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
			if not g.stashed and not g.tossed and not g.sunk: best = d; prompt = "[E]  Drag"; target_i = {"k": "drag", "g": g}
		elif g.fwd().dot(-v.normalized()) < .25 or g.state == "sleep" or g.dazed > 0: best = d * .7; prompt = "[E]  Take down"; target_i = {"k": "ko", "g": g}
	for l in G.level.lockers:
		var d: float = l.pos.distance_to(global_position)
		if d < best and l.body == null: best = d; prompt = "[E]  Hide inside"; target_i = {"k": "hide", "l": l}
	if parrot_state == "out" and parrot.global_position.distance_to(global_position) < best: best = parrot.global_position.distance_to(global_position); prompt = "[E]  Pick up Parrot"; target_i = {"k": "parrot"}
	for it in G.level.inter:
		if not it.on: continue
		var d: float = it.pos.distance_to(global_position + Vector3.UP * .9)
		if d < it.r and d < best + .8: best = minf(best, d); prompt = "[E]  " + it.text; target_i = {"k": "it", "it": it}

var _want_e := 0.0
func interact():
	if busy() and not dead: _want_e = .25; return
	if dead or target_i == null: return
	var t = target_i
	match t.k:
		"rob": t.g.shake_down()
		"ko":
			if prone: toggle_crouch()
			lock = 1.55; stance(false, false); var g = t.g; _tk_side(); facing = atan2(g.global_position.x - global_position.x, g.global_position.z - global_position.z); model.rotation.y = facing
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
		"hide":
			for g in G.guards: if g.state == "alert" and g._los and g.global_position.distance_to(global_position) < 16.0: g.saw_in = t.l
			hidden = t.l; lock = .3; model.hide(); global_position = t.l.stand; velocity = Vector3.ZERO; col.disabled = true; G.sfx("lever", global_position, -12, 1.6)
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
	g.seize(self); var steal := 0.0; words = g; var tick := 0; var t := 0.0; var back: Vector3 = -g.fwd()
	G.stop(.06); shake = maxf(shake, .14); Pad.rumble(.5, .3, .2); G.sfx("struggle", global_position, -3)
	while t < 1.12:
		await get_tree().physics_frame
		if not is_inside_tree() or not is_instance_valid(g): return
		if dead or g.state == "down": break
		var ddt := get_physics_process_delta_time(); t += ddt; tick += 1; if recording: steal += ddt; rec_t = minf(.9, steal * 2)
		var want: Vector3 = g.global_position + back * .40; global_position = global_position.lerp(Vector3(want.x, global_position.y, want.z), .15); facing = lerp_angle(facing, g.facing, .2); model.rotation.y = facing
		var n: Vector3 = g.bone_pos("Neck") + g.fwd() * .13 + Vector3.DOWN * .02; pose.r_target = n; pose.l_target = n + back * .16 + Vector3.UP * .06 - g.fwd().cross(Vector3.UP) * .08; pose.r_w = minf(1, t * 7); pose.l_w = pose.r_w; pose.grip_r = .9; pose.grip_l = .9; pose.lean = lerpf(pose.lean, -.16, .1)
		if tick % 21 == 0: g.pose.jolt(Vector3(randf_range(-.10, .16), randf_range(-.2, .2), randf_range(-.14, .14))); pose.jolt(Vector3(randf_range(-.05, .05), randf_range(-.08, .08), 0)); G.step_sfx(surface(), global_position, -16)
	pose.r_w = 0; pose.l_w = 0
	_tk = 0.0; words = null
	if steal > .35 and is_instance_valid(g): G.add_tape("pass" if g.rank == "serg" else "clear", "s_pass" if g.rank == "serg" else g._v("clear")); G.stats["words"] = G.stats.get("words", 0) + 1
	if is_instance_valid(g) and is_inside_tree():
		if G.thunder_masking(): G.thunderstruck()
		g.taken(self); lock = minf(lock, .28); Pad.rumble(.7, .2, .15)
## a staged moment: the camera takes a side view of her and the HUD steps back until unstage()
var staged := false; var _st := [1.9, 52.0, -.16, .46]
func stage(yaw_: float, len_ := 2.2, fov := 50.0, pitch_ := -.08, off := .15): staged = true; _tk = 1.0; _tk_yaw = yaw_; _st = [len_, fov, pitch_, off]
## your head turns to something for a moment, then the view is yours again
var _gl = null; var _gl_t := 0.0
func glance(n: Node3D, secs: float): if not bot: _gl = n; _gl_t = secs; lock = maxf(lock, secs)
## the same view drops back and down to keep her in the picture as she lands
func stage_fall(): _st = [3.7, 54.0, -.22, .10, .70]
func unstage(): staged = false; _tk = 0.0; _st = [1.9, 52.0, -.16, .46]
## takedown camera: swing round to whichever side has room, so you see it happen
var words = null; var _tk := 0.0; var _tk_yaw := 0.0
func _tk_side():
	_tk = 1.0; var best := -1.0
	for a in [.85, -.85]:
		var dirn := Basis(Vector3.UP, facing + PI + a).z; var h := ray(global_position + Vector3.UP * 1.3, global_position + Vector3.UP * 1.3 + dirn * 2.4); var room: float = 2.4 if h.is_empty() else (global_position + Vector3.UP * 1.3).distance_to(h.position); room -= absf(angle_difference(yaw, facing + PI + a)) * .15
		if room > best: best = room; _tk_yaw = facing + PI + a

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

var _throw := 0.0; var _heel := Vector3.ZERO; var _trail := 0.0; var _lift_t := 1.0; var _ph := 0.0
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
	hp -= d; hurt_t = 0; shake = maxf(shake, .6); Pad.rumble(.6, 1.0, .18); G.sfx("hurt", null, -2); G.hud.hit(from, d); var hd := (global_position - from).rotated(Vector3.UP, -facing).normalized(); pose.jolt(Vector3(hd.z * .35, hd.x * .3, -hd.x * .25)); velocity *= .45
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
	dead = true; dragging = null; held = null; cover = null; G.stats.rewinds += 1; G.stats.time += 15.0; if G.checkpoint == 3: G.stats["cdeaths"] = G.stats.get("cdeaths", 0) + 1
	pose.r_w = 0; pose.l_w = 0; pistol.hide(); arc.hide(); model.show(); machine.hide()
	collapse(Vector3(-fwd().x, .1, -fwd().z) * .8); G.music(""); G.hush(self); G.hud.tape_end()

# ---------------------------------------------------------------- visuals
## whoever comes between the lens and her fades to a grain, so she is never lost behind a coat
func _lens(e: Vector3, piv: Vector3, dt: float):
	var bodies: Array = G.guards.duplicate(); if is_instance_valid(G.listener): bodies.append(G.listener)
	for g in bodies:
		var big: bool = g == G.listener; var rest := 1.7 if big else .95; var w := rest; var c: Vector3 = g.global_position + Vector3.UP * (1.5 if big else 1.2); var d := c.distance_to(e)
		if d < 5.0 and not staged and g.state not in ["held", "seized", "down", "grab"]:
			var ab := piv - e; var k: float = clampf((c - e).dot(ab) / maxf(ab.length_squared(), .01), 0, 1); if k < .9 and c.distance_to(e + ab * k) < (1.15 if big else .62): w = maxf(rest, d + (1.6 if big else 1.0))
		elif d > 6.0 and g.near_f == rest: continue
		g.near_f = move_toward(g.near_f, w, dt * 7.0); g.mesh.set_instance_shader_parameter("near_f", g.near_f)
## raising your arm next to a wall: look over the shoulder that can see
var _aimed := false
func _best_side(piv: Vector3, b: Basis):
	if aiming and not _aimed and not bot_slow:
		var see := func(s: float) -> float: var o: Vector3 = piv + b.x * .55 * s; var h := ray(o, o - b.z * 9.0, 1); return 9.0 if h.is_empty() else o.distance_to(h.position)
		var a: float = see.call(side); var z: float = see.call(-side); if a < 2.6 and z > a + 2.0 and ray(piv, piv - b.x * .7 * side, 1).is_empty(): side = -side
	_aimed = aiming
## blend from a cutscene camera into the one you play with
var _from = null; var _from_t := 0.0; var _from_len := 3.0
func arrive(x: Transform3D, fov: float, secs: float): _from = [x, fov]; _from_t = 0; _from_len = secs
func _swoop(dt: float):
	_from_t += dt; var k := smoothstep(0, 1, clampf(_from_t / _from_len, 0, 1)); var to := cam.global_transform; cam.global_transform = (_from[0] as Transform3D).interpolate_with(to, k); cam.fov = lerpf(_from[1], cam.fov, k); if k >= 1: _from = null
func _process(dt):
	_tape_wheel(G.rdt if G._k < 1.0 else dt)
	var gp := get_global_transform_interpolated().origin
	if disguised: gp.y += .1
	var rdt: float = G.rdt if G._k < 1.0 and (G.reflex_t > 0 or wheel) else dt; _look_idle += rdt; var run := moving > 3.4 and not aiming; var choking := _tk > 0; if choking: yaw = lerp_angle(yaw, _tk_yaw, 1 - exp(-7 * rdt)); pitch = lerpf(pitch, _st[2], 1 - exp(-6 * rdt))
	cam_h = lerpf(cam_h, _st[4] if choking and _st.size() > 4 else .48 if prone else 1.14 if crouch else 1.52, 1 - exp(-9 * rdt)); cam_len = lerpf(cam_len, 1.65 if aiming else (_st[0] if choking else 3.9 if disguised else (2.0 if prone else (2.55 if G.is_indoors(gp) else 3.0 if crouch else 3.45 if run else 3.2))), 1 - exp(-(10.0 if aiming else 5.0) * rdt)); if cover == null: peek = move_toward(peek, 0, dt * 4)
	cam_off = lerpf(cam_off, (.62 * side) if aiming else (_st[3] * side if choking else (.46 if not prone else .3) * side if absf(peek) < .05 else peek * 1.05), 1 - exp(-9 * rdt)); cam.fov = lerpf(cam.fov, 48.0 if aiming else (_st[1] if choking else 68.0 if run else 62.0), 1 - exp(-(11.0 if aiming else 4.0) * rdt))
	if G.started and not G.hud.cine:
		# the pivot trails the body a little, so starts, stops and steps have weight
		if _piv.distance_to(gp) > 1.5: _piv = gp
		_piv = Vector3(lerpf(_piv.x, gp.x, 1 - exp(-16 * rdt)), lerpf(_piv.y, gp.y, 1 - exp(-10 * rdt)), lerpf(_piv.z, gp.z, 1 - exp(-16 * rdt)))
		if G.reflex_t > 0 and is_instance_valid(G.reflex_g) and _look_idle > .12 and not aiming and not _steer: # the eye is drawn to whoever saw you
			var to: Vector3 = G.reflex_g.global_position - gp; var wy := atan2(-to.x, -to.z); if absf(angle_difference(yaw, wy)) > .22: yaw = lerp_angle(yaw, wy, 1 - exp(-7 * rdt)); pitch = lerpf(pitch, -.10, 1 - exp(-5 * rdt))
		if _gl_t > 0 and is_instance_valid(_gl):
			_gl_t -= dt; var to: Vector3 = _gl.global_position - gp; yaw = lerp_angle(yaw, atan2(-to.x, -to.z), 1 - exp(-6 * dt)); pitch = lerpf(pitch, -.06, 1 - exp(-5 * dt))
		var b := Basis.from_euler(Vector3(pitch, yaw, 0)); var piv := _piv + Vector3.UP * cam_h; var s := piv + b.x * cam_off; var sg := signf(cam_off); var h := ray(piv, s + b.x * .18 * sg, 1)
		if h: s = piv + b.x * sg * maxf(0, piv.distance_to(h.position) - .22)
		# five feelers make a soft ball of the lens: quick to pull in, slow to let out, never a pop
		var want := cam_len
		for o in [Vector2.ZERO, Vector2(.16, .12), Vector2(-.16, .12), Vector2(.16, -.12), Vector2(-.16, -.12)]:
			var q: Vector3 = b.x * o.x + b.y * o.y; h = ray(s + q * .5, s + q + b.z * (cam_len + .2), 1); if h: want = minf(want, maxf(.25, s.distance_to(h.position) - .22))
		_arm = lerpf(_arm, want, 1 - exp(-(28.0 if want < _arm else 3.6) * rdt)); if _arm > want + .35: _arm = want + .35
		var hard := ray(s, s + b.z * (_arm + .12), 1); if hard: _arm = maxf(.2, minf(_arm, s.distance_to(hard.position) - .14))
		var e := s + b.z * _arm
		shake = move_toward(shake, 0, dt * .8); _bob += dt * (1.2 + moving * 2.1); var sw := .003 + .0014 * moving + .002 * (pose.breath - 1.0); b = b * Basis.from_euler(Vector3(sin(_bob * 2.0) * sw * .7, sin(_bob) * sw * .6, sin(_bob) * sw * .5 + (sin(G.time * 31) * shake * .05 if G.shake_on else 0.0)))
		var sk := Vector3(sin(G.time * 43), sin(G.time * 37 + 1), sin(G.time * 51 + 2)) * shake * .12 * float(G.shake_on); cam.global_transform = Transform3D(b, e + sk)
		if _from != null: _swoop(rdt)
		_lens(e, piv, dt); _best_side(piv, b)
		if hidden == null and not disguised and not dead: model.visible = e.distance_to(piv) > (.50 if not prone else .72)
	_reel += dt * (.6 + moving * .15); pose.reel = _reel
	# VU meter on the back = health, flickers with the noise you make
	var hc := Color(1.0, .52, .12).lerp(Color(1, .04, .02), 1 - hp / 100.0); vu.emission = hc; vu.emission_energy_multiplier = 1.2 + last_noise * .35 + (sin(G.time * 12) * .5 + .5) * (1 - hp / 100.0) * 4
	if hp < 45 and not dead:
		_heart -= dt
		if _heart <= 0: _heart = .95; G.sfx("heart", null, 0)
	_kick = move_toward(_kick, 0, dt * 5); pose.grip_r = .8 if aiming and tool == 0 else (.55 if moving > 3 else (.0 if prone else .25)); pose.grip_l = .7 if aiming and tool == 0 or recording else (.55 if moving > 3 else (.0 if prone else .25))
	var gun := aiming and tool == 0; pistol.visible = gun
	if _throw > 0:
		_throw = maxf(0, _throw - dt * 3.4); var th := bone_pos("RightArm"); var q := 1.0 - _throw; pose.r_target = th + fwd() * lerpf(-.25, .5, smoothstep(0, .5, q)) + Vector3.UP * lerpf(.35, -.1, smoothstep(.2, 1, q)); pose.r_w = lerpf(pose.r_w, clampf(_throw * 3, 0, 1), dt * 24)
	if _throw <= 0 and not mantling and (lock <= 0 or dragging != null):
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
