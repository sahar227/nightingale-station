extends CanvasLayer
## Diegetic-leaning HUD drawn in code: storm dial, awareness arcs, VU meter, tape deck.
var c: Control; var fx: ColorRect; var fm: ShaderMaterial; var cine := false; var sub_who := ""; var sub_t := ""; var sub_e := 0.0; var toasts: Array = []; var obj := ""; var obj_t := 0.0; var hits: Array = []; var hurt := 0.0; var mode := "title"; var sel := 0; var rk := 0.0; var F: Font; var FB: Font; var ch := {}; var fade := 1.0; var fade_to := 0.0; var help_t := 0.0; var prev := ""; var vuv := 0.0
const AMB := Color(1, .62, .22); const INK := Color(.93, .92, .88); const RED := Color(1, .22, .14)
const KEYS := [["WASD", "Move"], ["SHIFT", "Run (loud)"], ["C / X", "Crouch / crawl"], ["M", "Map on / off"], ["PUSH A WALL", "Take cover, lean past corners"], ["SPACE", "Climb / jump"], ["E", "Interact, take down, drag"], ["RMB + LMB", "Aim + use tool"], ["1-4 / WHEEL", "Pistol, coin, Parrot, vending machine"], ["HOLD R", "Record a nearby voice"], ["V", "Play tape (from Parrot, or wrist)"], ["Q", "Next tape"], ["G", "Call Parrot back"], ["F", "Whistle (in cover: knock)"], ["B", "Send Biscuit, once he likes you"], ["ESC", "Pause, difficulty, graphics"]]
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; layer = 5; var f := SystemFont.new(); f.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"]); F = f; var b := SystemFont.new(); b.font_names = f.font_names; b.font_weight = 700; FB = b
	if WEB: var v := FontVariation.new(); v.base_font = ThemeDB.fallback_font; v.variation_embolden = .7; F = ThemeDB.fallback_font; FB = v   # pages cannot reach the fonts on the PC
	fx = ColorRect.new(); fx.set_anchors_preset(Control.PRESET_FULL_RECT); fx.mouse_filter = 2; fm = ShaderMaterial.new(); fm.shader = load("res://shaders/rewind.gdshader"); fx.material = fm; add_child(fx)
	c = Control.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = 2; add_child(c); c.draw.connect(_draw)
	G.subtitle.connect(func(w, t, d): sub_who = w; sub_t = t; sub_e = G.time + d + .5); G.toast.connect(func(t): toasts.append([t, G.time]); if toasts.size() > 3: toasts.pop_front())
var map; var tipq: Array = []; var tip_t := 0.0
func tip(id: String, t: String, cond = null, urgent := false):
	if G.tips.has(id) or tipq.any(func(q): return q.id == id): return
	var e := {"id": id, "t": t, "c": cond}
	if urgent: tipq.push_front(e); tip_t = TIP
	else:
		if tipq.is_empty(): tip_t = TIP
		tipq.append(e)
const TIP := 7.5
func _tipstep(dt):
	if tipq.is_empty(): return
	G.tips[tipq[0].id] = true; tip_t -= dt   # only counts as seen once it is on screen
	if tip_t <= 0 or tip_t < TIP - 1.8 and tipq[0].c != null and not tipq[0].c.call():
		tipq.pop_front(); tip_t = TIP
		while tipq.size() and tipq[0].c != null and not tipq[0].c.call(): tipq.pop_front()
func title(): mode = "title"; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
func start():
	mode = "play"
	if map == null: map = load("res://scripts/minimap.gd").new(); add_child(map); move_child(map, 1)
	help_t = 0.0; fade = 1; fade_to = 0
func objective(t: String): obj = t; obj_t = G.time
func hit(from: Vector3): hits.append([from, G.time]); hurt = 1
func tape_end():
	mode = "dead"; rk = 0; G.sfx("rewind", null, 0); await get_tree().create_timer(.9).timeout; G.said.erase("m_dead"); G.radio("m_dead", false, true)
	var t := 0.0
	while t < 3.4: await get_tree().process_frame; t += get_process_delta_time(); rk = clampf(t / 1.2, 0, 1); if fmod(t, 1.3) < .02: G.sfx("rewind", null, -4)
	get_tree().paused = false; get_tree().reload_current_scene()
func choice(a, b, d, e, cb): mode = "choice"; ch = {"o": [[a, b], [d, e]], "cb": cb}; sel = 0
func results(): mode = "rank"; rk = 0; fade_to = .82; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
static var WEB := OS.has_feature("web")
var _had := false
func _full(): var w := get_window(); w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
func _pause(): prev = "play"; mode = "pause"; get_tree().paused = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
## Browsers take the mouse back on Esc (the game never sees that key) and may refuse to give it again for a second: pause on loss, retake on a click.
func _browser():
	var cap := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if mode == "play" and not cine and _had and not cap: _had = false; _pause()
	elif mode != "play": _had = false
	elif cap: _had = true
func _input(e):
	if WEB and mode == "play" and (e is InputEventMouseButton or e is InputEventKey) and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not (e is InputEventKey and e.physical_keycode == KEY_ESCAPE): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if WEB and mode in ["title", "pause"] and e is InputEventMouseButton and e.pressed and e.button_index == 1:
		if mode == "title": G.sfx("ui_ok"); fade = 1; get_parent().begin()
		else: mode = "play"; get_tree().paused = false; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled(); return
	if e is InputEventKey and e.pressed and not e.echo:
		var k: int = e.physical_keycode
		match mode:
			"title":
				if k in [KEY_ENTER, KEY_SPACE]: G.sfx("ui_ok"); fade = 1; get_parent().begin(); get_viewport().set_input_as_handled()
				elif k == KEY_ESCAPE and not WEB: get_tree().quit()
				elif k == KEY_F and WEB: _full()
				elif k == KEY_T: _q()
				elif k == KEY_D: G.easy = not G.easy; G.sfx("ui_ok"); get_tree().reload_current_scene()
			"play":
				if k == KEY_ESCAPE: _pause()
				elif k == KEY_M: map.on = not map.on
				elif k == KEY_H: help_t = 0.0 if help_t > 0 else 12.0
			"pause":
				if k == KEY_ESCAPE: mode = "play"; get_tree().paused = false; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				elif k == KEY_T: _q()
				elif k == KEY_D: G.easy = not G.easy; hud_obj(); G.sfx("ui")
				elif k == KEY_K: get_tree().paused = false; get_tree().reload_current_scene()
				elif k == KEY_X and not WEB: get_tree().quit()
				elif k == KEY_F and WEB: _full()
				elif k in [KEY_MINUS, KEY_EQUAL]: G.sens = clampf(G.sens + (.0003 if k == KEY_EQUAL else -.0003), .0006, .008); G.sfx("ui")
			"choice":
				if k in [KEY_A, KEY_LEFT]: sel = 0; G.sfx("ui")
				elif k in [KEY_D, KEY_RIGHT]: sel = 1; G.sfx("ui")
				elif k in [KEY_E, KEY_ENTER, KEY_SPACE]: mode = "end"; ch.cb.call(sel); get_viewport().set_input_as_handled()
			"rank":
				if k == KEY_ENTER and rk > 2: G.new_game(); G.started = false; G.music(""); get_tree().reload_current_scene()
				elif k == KEY_ESCAPE and not WEB: get_tree().quit()
func hud_obj(): obj = get_parent().obj(G.checkpoint)
func _q(): G.quality = (G.quality + 1) % 3; G.level.apply_quality(); G.sfx("ui")
func _process(dt):
	fade = move_toward(fade, fade_to, dt * .7); hurt = move_toward(hurt, 0, dt); help_t = maxf(0, help_t - (0.0 if get_tree().paused else dt)); if mode == "rank": rk += dt
	if WEB: _browser()
	if mode == "play": _tipstep(dt)
	if map != null: map.visible = mode == "play" and map.on and not cine; map.position = Vector2(c.size.x - 296, 48)
	var P = G.player; var low: float = 0.0 if not is_instance_valid(P) else (1 - P.hp / 100.0) * .8
	fm.set_shader_parameter("k", rk if mode == "dead" else (.12 if mode == "pause" else 0.0)); fm.set_shader_parameter("hurt", maxf(hurt, low) if mode in ["play", "dead"] else 0.0); c.queue_redraw()
func tx(p: Vector2, s: String, z: int, col := INK, al := 0, w := -1.0, f: Font = null):
	if f == null: f = F
	c.draw_string(f, p + Vector2(1.5, 1.5), s, al, w, z, Color(0, 0, 0, col.a * .75)); c.draw_string(f, p, s, al, w, z, col)
func _draw():
	var S := c.size; var m := S / 2
	if fade > 0: c.draw_rect(Rect2(Vector2.ZERO, S), Color(0, 0, 0, fade))
	match mode:
		"title": _title(S)
		"play": _play(S, m)
		"dead": tx(Vector2(0, m.y - 10), "TAPE ENDS", 92, RED, 1, S.x, FB); tx(Vector2(0, m.y + 44), "<<  REWINDING TO LAST MARK", 28, INK, 1, S.x); tx(Vector2(0, m.y - 110), G.cause, 30, AMB, 1, S.x)
		"pause":
			c.draw_rect(Rect2(Vector2.ZERO, S), Color(0, 0, 0, .62)); tx(Vector2(120, 170), "PAUSED", 72, INK, 0, -1, FB); _keys(Vector2(120, 250))
			for i in 6: tx(Vector2(S.x * .58, 262 + i * 46), ["[ESC]  Resume" if not WEB else "[CLICK]  Resume", "[D]  Difficulty: %s" % G.d("EASY", "NORMAL"), "[K]  Rewind to checkpoint", "[T]  Graphics: %s" % ["PERFORMANCE", "BALANCED", "HIGH"][G.quality], "[-] [=]  Mouse sensitivity  %d" % int(G.sens * 10000), "[X]  Quit" if not WEB else "[F]  Full screen"][i], 28, INK)
		"choice":
			for i in 2:
				var x := S.x * (.29 + .42 * i); var on := sel == i; c.draw_rect(Rect2(x - 230, S.y * .58, 460, 116), Color(0, 0, 0, .72)); c.draw_rect(Rect2(x - 230, S.y * .58, 460, 116), AMB if on else Color(1, 1, 1, .18), false, 3 if on else 1); tx(Vector2(x - 230, S.y * .58 + 56), ch.o[i][0], 38, AMB if on else INK, 1, 460, FB); tx(Vector2(x - 230, S.y * .58 + 92), ch.o[i][1], 22, Color(INK, .7), 1, 460)
			tx(Vector2(0, S.y * .58 + 162), "[A] [D]  choose      [E]  decide", 22, Color(INK, .7), 1, S.x)
		"rank": _rank(S)
	if cine and mode != "rank": c.draw_rect(Rect2(0, 0, S.x, S.y * .105), Color.BLACK); c.draw_rect(Rect2(0, S.y * .895, S.x, S.y * .105), Color.BLACK)
	if G.time < sub_e and mode in ["play", "choice", "end", "dead"]:
		var y := S.y * (.85 if not cine else .95); var w := minf(1100, S.x - 200); var x := m.x - w / 2; var ts := F.get_multiline_string_size(sub_t, 1, w, 29); y -= ts.y
		if sub_who != "": tx(Vector2(x, y - 30), sub_who, 20, AMB, 1, w, FB)
		c.draw_multiline_string(F, Vector2(x + 2, y + 2), sub_t, 1, w, 29, -1, Color(0, 0, 0, .85)); c.draw_multiline_string(F, Vector2(x, y), sub_t, 1, w, 29, -1, INK)
func _keys(p: Vector2):
	for i in KEYS.size(): tx(p + Vector2(0, i * 33), KEYS[i][0], 22, AMB, 0, -1, FB); tx(p + Vector2(205, i * 33), KEYS[i][1], 22, INK)
func _title(S: Vector2):
	c.draw_rect(Rect2(0, 0, S.x, S.y), Color(0, 0, 0, .22)); tx(Vector2(118, S.y * .36), "NIGHTINGALE", 124, INK, 0, -1, FB); tx(Vector2(124, S.y * .36 + 70), "S  T  A  T  I  O  N", 44, AMB); tx(Vector2(124, S.y * .36 + 130), "Steal their voices. Mind the thunder.", 28, Color(INK, .8))
	if fmod(G.time, 1.4) < 1.0: tx(Vector2(124, S.y * .72), "PRESS  ENTER" if not WEB else "CLICK  TO  PLAY", 34, INK, 0, -1, FB)
	tx(Vector2(124, S.y * .72 + 46), "[D]  Difficulty: %s" % G.d("EASY   gentler guards, map shows the way", "NORMAL   full patrols, sharper senses"), 24, AMB)
	tx(Vector2(124, S.y * .72 + 84), "[T]  Graphics: %s        %s        Headphones recommended" % [["PERFORMANCE", "BALANCED", "HIGH"][G.quality], "[ESC]  Quit" if not WEB else "[F]  Full screen"], 21, Color(INK, .65))
func _play(S: Vector2, m: Vector2):
	var P = G.player
	if not is_instance_valid(P) or cine: return
	if tipq.size() and help_t <= 0: # hint card
		var a := clampf(minf(tip_t, TIP - tip_t) * 4, 0, 1); var ts := F.get_multiline_string_size(tipq[0].t, 0, 430, 22); c.draw_rect(Rect2(48, 118, 470, ts.y + 26), Color(0, 0, 0, .6 * a)); c.draw_rect(Rect2(48, 118, 4, ts.y + 26), Color(AMB, a)); c.draw_multiline_string(F, Vector2(68, 150), tipq[0].t, 0, 430, 22, -1, Color(INK, a))
	# somewhere to put him: nearest free locker, nearest edge
	if P.dragging != null and is_instance_valid(G.level):
		var spots := []; var ls: Array = G.level.lockers.filter(func(l): return l.body == null and absf(l.pos.y - P.global_position.y) < 1.5 and G.is_indoors(l.pos) == G.is_indoors(P.global_position))
		if not ls.is_empty(): ls.sort_custom(func(a, b): return a.pos.distance_squared_to(P.global_position) < b.pos.distance_squared_to(P.global_position)); spots.append(["LOCKER", ls[0].pos + Vector3.UP * 1.5, ls[0].pos])
		var ed: Dictionary = G.level.sea_edge(P.global_position, 30.0) if not G.is_indoors(P.global_position) else {}
		if not ed.is_empty(): spots.append(["WATER", ed.at + Vector3.UP * .6, ed.at])
		for s in spots:
			var dd: float = Vector2(s[2].x - P.global_position.x, s[2].z - P.global_position.z).length()
			if dd < 1.6 or dd > 30 or P.cam.is_position_behind(s[1]): continue
			var q: Vector2 = P.cam.unproject_position(s[1]); if Rect2(Vector2(40, 90), S - Vector2(80, 200)).has_point(q): c.draw_rect(Rect2(q - Vector2(7, 7), Vector2(14, 14)), Color(.45, .7, 1, .9), false, 2.0); tx(q + Vector2(-80, 32), "%s  %d m" % [s[0], int(dd)], 17, Color(.6, .8, 1, .9), 1, 160)
	# goal marker in the world
	var gp = G.goal_pos()
	if G.easy and gp != null:
		var w3: Vector3 = (map.next_corner() if map != null and G.is_indoors(P.global_position) else gp) + Vector3.UP * 1.6; var cam: Camera3D = P.cam; var ds: float = P.global_position.distance_to(gp)
		if ds > 3 and not cam.is_position_behind(w3): var q := cam.unproject_position(w3); if Rect2(Vector2(40, 90), S - Vector2(80, 200)).has_point(q): var gc := Color(.35, .95, .75, .8); c.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -9), q + Vector2(8, 0), q + Vector2(0, 9), q + Vector2(-8, 0)]), gc); tx(q + Vector2(-50, 30), "%d m" % int(ds), 17, gc, 1, 100)
	# storm dial
	var w = G.weather; var o := Vector2(m.x, 66); c.draw_arc(o, 27, 0, TAU, 48, Color(0, 0, 0, .55), 8, true)
	var din := G.is_indoors(P.global_position)
	if w.state == "count" and not din: c.draw_arc(o, 27, -PI / 2, -PI / 2 + TAU * w.t / w.COUNT, 48, INK, 5, true); tx(o + Vector2(-40, 11), str(ceili(w.t)), 32, INK, 1, 80, FB); tx(o + Vector2(-200, 58), "LIGHTNING: YOU ARE VISIBLE", 18, INK, 1, 400)
	elif w.warn and not din: c.draw_arc(o, 27, 0, TAU, 48, Color(INK, .5 + .5 * sin(G.time * 22)), 4, true); tx(o + Vector2(-200, 58), "LIGHTNING COMING: FIND COVER", 18, INK, 1, 400)
	elif w.masking and not din: c.draw_arc(o, 27, -PI / 2, -PI / 2 + TAU * w.t / w.MASK, 48, AMB, 6, true); tx(o + Vector2(-200, 58), "THUNDER: MAKE NOISE", 20, AMB, 1, 400, FB)
	else: c.draw_arc(o, 27, 0, TAU, 48, Color(1, 1, 1, .13), 2, true)
	if w.state != "count" or din: var zz := PackedVector2Array([o + Vector2(4, -15), o + Vector2(-7, 3), o + Vector2(0, 3), o + Vector2(-4, 15), o + Vector2(8, -4), o + Vector2(1, -4)]); c.draw_colored_polygon(zz, AMB if w.masking and not din else Color(1, 1, 1, .3))
	# awareness arcs
	for g in G.guards:
		if g.state in ["down", "sleep"]: continue
		var a: float = g.aware; if g.state == "alert": a = 1
		if a < .04 or g.global_position.distance_to(P.global_position) > 40: continue
		var v: Vector3 = (g.global_position - P.global_position) * Basis(Vector3.UP, P.yaw); var ang := atan2(v.z, v.x); var col := RED if g.state == "alert" else AMB.lerp(RED, a * .6) if g.state != "patrol" else INK.lerp(AMB, a)
		c.draw_arc(m, 215, ang - .15, ang + .15, 16, Color(0, 0, 0, .4), 9, true); c.draw_arc(m, 215, ang - .15 * a, ang + .15 * a, 16, col, 6, true)
	var eyes: Array = get_tree().get_nodes_in_group("cctv").map(func(k): return [k, k.aware, Color(.4, 1, .6).lerp(RED, k.aware), "CAMERA"])
	if is_instance_valid(G.dog) and not G.dog.friend: eyes.append([G.dog, 1.0 if G.dog.state == "warn" else G.dog.aware, RED, "BACK OFF!" if G.dog.state == "warn" else "DOG"])
	for e in eyes:
		if e[1] < .04: continue
		var v: Vector3 = (e[0].global_position - P.global_position) * Basis(Vector3.UP, P.yaw); var ang := atan2(v.z, v.x); c.draw_arc(m, 215, ang - .15, ang + .15, 16, Color(0, 0, 0, .4), 9, true); c.draw_arc(m, 215, ang - .15 * e[1], ang + .15 * e[1], 16, e[2], 6, true); tx(m + Vector2.from_angle(ang) * 245 + Vector2(-60, 6), e[3], 16, e[2], 1, 120)
	for h in hits.duplicate():
		if G.time - h[1] > 1.2: hits.erase(h); continue
		var v: Vector3 = (h[0] - P.global_position) * Basis(Vector3.UP, P.yaw); var ang := atan2(v.z, v.x); c.draw_arc(m, 150, ang - .3, ang + .3, 20, Color(RED, 1.2 - (G.time - h[1])), 10, true)
	var calling := G.guards.any(func(g): return g.state == "alert" and g.call_t > 0)
	if G.phase == "alert" and G.cause != "": tx(Vector2(0, 190), G.cause, 21, INK, 1, S.x)
	if G.phase != "calm" and not calling: var col := RED if G.phase == "alert" else AMB; tx(Vector2(0, 160), ("ALERT" if G.phase == "alert" else "SEARCHING  %d" % ceili(G.phase_t)), 34, Color(col, .65 + .35 * sin(G.time * 8)), 1, S.x, FB)
	if G.radio_check != null and G.radio_check.asked: tx(Vector2(0, 206), "CONTROL IS WAITING FOR AN ANSWER  %d" % ceili(G.radio_check.t), 26, AMB, 1, S.x, FB); tx(Vector2(0, 236), "Play an ALL CLEAR tape" if "clear" in G.tapes else "Record someone saying all clear, or get away from the body", 20, INK, 1, S.x)
	for g in G.guards:
		if g.state == "alert" and g.call_t > 0: tx(Vector2(0, 160), "HE'S CALLING IT IN  %.1f" % g.call_t, 32, RED, 1, S.x, FB); tx(Vector2(0, 192), "stop him, or get out of sight", 20, INK, 1, S.x); break
	for g in G.guards: if g.state == "held": tx(Vector2(0, 160), "KEEP HIM COVERED  %.1f" % g.cover_t if g.cover_t < 2.5 else "HELD UP", 28, RED if g.cover_t < 2.5 else AMB, 1, S.x, FB); break
	if P.prompt == "" and P.hint_low: tx(Vector2(0, S.y * .67), "[X]  Crawl through", 26, Color(INK, .85), 1, S.x, FB)
	if P.cover != null: tx(Vector2(0, S.y * .67 + 32), "IN COVER    [F] knock", 18, Color(AMB, .8), 1, S.x)
	if P.wet > .1 and G.is_indoors(P.global_position) and not P.disguised and not G.easy: tx(Vector2(S.x - 330, S.y - 132), "WET BOOTS: LEAVING PRINTS", 16, AMB)
	var st_i := 2 if P.prone else (1 if P.crouch else 0); var sp := Vector2(S.x - 372, S.y - 60); var ic := Color(INK, .85)
	if st_i == 0: c.draw_circle(sp + Vector2(0, -26), 5, ic); c.draw_line(sp + Vector2(0, -20), sp + Vector2(0, 0), ic, 5); c.draw_line(sp, sp + Vector2(-5, 20), ic, 4); c.draw_line(sp, sp + Vector2(5, 20), ic, 4)
	elif st_i == 1: c.draw_circle(sp + Vector2(5, -10), 5, ic); c.draw_line(sp + Vector2(2, -5), sp + Vector2(-5, 8), ic, 5); c.draw_line(sp + Vector2(-5, 8), sp + Vector2(5, 10), ic, 4); c.draw_line(sp + Vector2(5, 10), sp + Vector2(2, 20), ic, 4)
	else: c.draw_circle(sp + Vector2(14, 6), 5, ic); c.draw_line(sp + Vector2(8, 9), sp + Vector2(-10, 9), ic, 5); c.draw_line(sp + Vector2(6, 9), sp + Vector2(8, 20), ic, 4); c.draw_line(sp + Vector2(-10, 9), sp + Vector2(-10, 20), ic, 4); c.draw_line(sp + Vector2(-10, 19), sp + Vector2(-20, 19), ic, 4)
	if P.aiming: c.draw_circle(m, 2.6, INK); c.draw_arc(m, 11, 0, TAU, 32, Color(INK, .5), 1.5, true)
	if P.prompt != "": tx(Vector2(0, S.y * .67), P.prompt, 28, INK, 1, S.x, FB)
	# recorder
	if P.recording:
		var ok: bool = P.rec_src != null; tx(Vector2(0, S.y * .60), "REC" if ok else "NO VOICE IN RANGE", 26, RED if ok else Color(INK, .7), 1, S.x, FB)
		if ok:
			for i in 40: var h := absf(sin(G.time * 13 + i * 1.7) * sin(G.time * 7.3 + i * .6)) * 26 + 3; c.draw_rect(Rect2(m.x - 160 + i * 8, S.y * .60 + 32 - h / 2, 4, h), RED if i / 40.0 < P.rec_t / .9 else Color(1, 1, 1, .25))
	elif P.rec_src != null and P.hidden == null: tx(Vector2(0, S.y * .60), "[HOLD R]  Record %s" % G.TAPE_NAMES[P.rec_src.kind], 24, Color(AMB, .75 + .25 * sin(G.time * 7)), 1, S.x)
	# tools
	var y := S.y - 62
	for i in 4:
		var x := 60 + i * 74; var on: bool = P.tool == i; c.draw_rect(Rect2(x, y - 34, 66, 58), Color(0, 0, 0, .55)); c.draw_rect(Rect2(x, y - 34, 66, 58), AMB if on else Color(1, 1, 1, .15), false, 2.5 if on else 1.0); _icon(i, Vector2(x + 33, y - 6), AMB if on else Color(INK, .6)); tx(Vector2(x + 5, y - 19), str(i + 1), 13, Color(INK, .6))
		var n: int = [G.darts, G.coins, -1, -1][i]; if n >= 0: tx(Vector2(x, y + 18), str(n), 18, INK if n > 0 else RED, 2, 60, FB)
	var hint: String = P.TOOLS[P.tool]
	if P.tool == 2 or P.parrot_state == "out": hint = "PARROT  " + ("deployed   [V] play   [G] recall" if P.parrot_state == "out" else "aim + throw")
	if P.disguised: hint = "YOU ARE A VENDING MACHINE.  Stay still.  [4] unfold"
	tx(Vector2(60, y - 48), hint, 20, INK)
	if G.tapes.size(): tx(Vector2(376, y - 14), "TAPE %d/%d   [Q] next  [V] play" % [G.tape_i % G.tapes.size() + 1, G.tapes.size()], 16, Color(INK, .65)); tx(Vector2(376, y + 14), G.TAPE_NAMES[G.cur_tape()], 24, AMB, 0, -1, FB)
	# noise and light
	vuv = lerpf(vuv, clampf(P.last_noise / 12.0, 0, 1), .3); var bx := S.x - 330
	tx(Vector2(bx, y - 30), "NOISE", 16, Color(INK, .7)); tx(Vector2(bx, y + 6), "LIGHT", 16, Color(INK, .7))
	for i in 22:
		var k := i / 22.0; c.draw_rect(Rect2(bx + 66 + i * 9, y - 43, 6, 14), (Color(.5, .95, .6) if k < .35 else (AMB if k < .7 else RED)) if k < vuv else Color(1, 1, 1, .13)); c.draw_rect(Rect2(bx + 66 + i * 9, y - 7, 6, 14), INK if k < P.exposure else Color(1, 1, 1, .13))
	if G.power and P.global_position.distance_to(G.level.generator_pos) < 7.5: tx(Vector2(bx, y + 34), "MASKED BY GENERATOR", 16, AMB)
	var oa := clampf(9 - (G.time - obj_t), .45, 1); tx(Vector2(60, 66), "OBJECTIVE", 15, Color(AMB, oa), 0, -1, FB); tx(Vector2(60, 94), obj, 23, Color(INK, oa))
	var ty := 330.0 if map != null and map.on else 170.0
	for t in toasts.duplicate():
		var a := clampf(5.5 - (G.time - t[1]), 0, 1); if a <= 0: toasts.erase(t); continue
		var ls: PackedStringArray = t[0].split("\n"); for i in ls.size(): tx(Vector2(S.x - 660, ty), ls[i], 26 if i == 0 else 20, Color(AMB if i == 0 else INK, a), 2, 600, FB if i == 0 else F); ty += 30
		ty += 14
	if help_t > 0: var a := minf(1, help_t); c.draw_rect(Rect2(48, 130, 560, 60 + KEYS.size() * 33), Color(0, 0, 0, .45 * a)); if a >= 1: _keys(Vector2(70, 170)); tx(Vector2(70, 172 + KEYS.size() * 33 - 14), "[H] show or hide", 17, Color(INK, .6))
func _icon(i: int, p: Vector2, k: Color):
	match i:
		0: c.draw_rect(Rect2(p + Vector2(-17, -7), Vector2(30, 7)), k); c.draw_rect(Rect2(p + Vector2(4, 0), Vector2(8, 13)), k)
		1: c.draw_circle(p, 11, k, false, 3, true); c.draw_line(p + Vector2(0, -5), p + Vector2(0, 5), k, 3)
		2: c.draw_circle(p + Vector2(0, 3), 9, k); c.draw_circle(p + Vector2(7, -7), 6, k); c.draw_colored_polygon(PackedVector2Array([p + Vector2(12, -9), p + Vector2(20, -6), p + Vector2(12, -4)]), k); c.draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 0), p + Vector2(-20, 6), p + Vector2(-6, 9)]), k)
		3: c.draw_rect(Rect2(p + Vector2(-10, -15), Vector2(20, 30)), k, false, 2.5); c.draw_rect(Rect2(p + Vector2(-6, -11), Vector2(9, 14)), k); c.draw_rect(Rect2(p + Vector2(-6, 7), Vector2(10, 4)), k)
func _rank(S: Vector2):
	var s: Dictionary = G.stats; tx(Vector2(0, S.y * .17), "THE LINE IS OPEN" if s.get("ending", 0) == 1 else "SILENCE, AT LAST", 34, Color(INK, .8), 1, S.x)
	if rk > .8: tx(Vector2(0, S.y * .17 + 60), "YOUR CALLSIGN", 20, AMB, 1, S.x); tx(Vector2(0, S.y * .17 + 142), G.rank(), 86, INK, 1, S.x, FB)
	var rows := [["Time", "%d:%02d" % [int(s.time) / 60, int(s.time) % 60]], ["Alerts", str(s.alerts)], ["Rewinds", str(s.rewinds)], ["Taken down", str(s.kos)], ["Voices stolen", "%d / 7" % G.tapes.size()], ["Dr. Hale's tapes", "%d / 3" % G.logs.size()], ["Time spent as a vending machine", "%d s" % int(s.vending)], ["Dissatisfied customers", str(s.fed)], ["Biscuit", "Good boy, came home with you" if G.dog_friend else "Still out in the rain"]]
	for i in rows.size(): if rk > 1.4 + i * .22: var y := S.y * .46 + i * 38; tx(Vector2(S.x / 2 - 380, y), rows[i][0], 25, Color(INK, .75)); tx(Vector2(S.x / 2 - 20, y), rows[i][1], 25, AMB, 2, 400, FB)
	if rk > 3.6: tx(Vector2(0, S.y * .92), "[ENTER]  Play again" + ("        [ESC]  Quit" if not WEB else ""), 23, Color(INK, .8), 1, S.x)
