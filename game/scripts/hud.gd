extends CanvasLayer
## HUD drawn in code. Rule: a panel earns its place on screen, then steps back.
var c: Control; var fx: ColorRect; var fm: ShaderMaterial; var cine := false; var subs := [null, null]; var story := false; var toasts: Array = []; var obj := ""; var obj_t := 0.0; var hits: Array = []; var hurt := 0.0; var mode := "title"; var sel := 0; var rk := 0.0; var F: Font; var FB: Font; var fade := 1.0; var fade_to := 0.0; var help_t := 0.0; var prev := ""; var vuv := 0.0; var hitmark := -9.0; var hithead := false; var spare := {}
const OVER := ["MARLOW", "CONTROL", "STATION P.A.", "CHOIR", "DR. HALE (TAPE)", "WREN"]   # voices in your ear keep their own line
const AMB := Color(1, .66, .26); const INK := Color(.95, .94, .90); const RED := Color(1, .25, .17); const GO := Color(.38, .95, .76); const DK := Color(.015, .025, .035, .72)
const KEYS := [["WASD", "Move", "L STICK"], ["SHIFT", "Run (loud)", "L STICK CLICK"], ["C", "Crouch", "B"], ["X", "Crawl", "HOLD B"], ["PUSH A WALL", "Take cover, lean past corners", "PUSH A WALL"], ["SPACE", "Climb, jump", "A"], ["E", "Interact, take down, drag, hide", "X"], ["RMB + LMB", "Aim, use tool", "LT + RT"], ["1-4 / WHEEL", "Pistol, coin, Parrot, vending machine", "D-PAD L / R"], ["HOLD R", "Record a nearby voice", "RB"], ["V", "Play the tape", "Y"], ["Q", "Next tape (hold: choose)", "LB"], ["G", "Call Parrot back", "D-PAD DOWN"], ["F", "Whistle (in cover: knock)", "D-PAD UP"], ["B", "Send Biscuit", "D-PAD DOWN"], ["ALT", "Walk quietly", "TILT L STICK"], ["TAB", "Swap shoulder", "R STICK CLICK"], ["M", "Map on / off", "BACK"]]
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; layer = 5; F = load("res://assets/font/BarlowCondensed-Medium.ttf"); FB = load("res://assets/font/BarlowCondensed-Bold.ttf")
	fx = ColorRect.new(); fx.set_anchors_preset(Control.PRESET_FULL_RECT); fx.mouse_filter = 2; fm = ShaderMaterial.new(); fm.shader = load("res://shaders/rewind.gdshader"); fx.material = fm; add_child(fx)
	c = Control.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = 2; add_child(c); c.draw.connect(_draw)
	G.subtitle.connect(func(w, t, d): subs[0 if w in OVER else 1] = {"w": w, "t": t, "b": G.time, "e": G.time + d + .5}); G.toast.connect(func(t): toasts.append([t, G.time]); if toasts.size() > 3: toasts.pop_front())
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
	if tipq.is_empty() or _talking() and tipq[0].id not in ["alert", "call", "move", "crouch", "ears"]: return   # nobody reads two things at once
	G.tips[tipq[0].id] = true; tip_t -= dt   # only counts as seen once it is on screen
	if tip_t <= 0 or tip_t < TIP - 1.8 and tipq[0].c != null and not tipq[0].c.call():
		tipq.pop_front(); tip_t = TIP
		while tipq.size() and tipq[0].c != null and not tipq[0].c.call(): tipq.pop_front()
func title(): mode = "title"; page = "main"; sel = 0; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
func start():
	mode = "play"
	if map == null: map = load("res://scripts/minimap.gd").new(); add_child(map); move_child(map, 1)
	help_t = 0.0; fade_to = 0
func objective(t: String): obj = t; obj_t = G.time
func hit(from: Vector3, d := 40.0): hits.append([from, G.time]); hurt = clampf(.35 + d / 80.0, 0, 1)
var _skip := false
func tape_end():
	mode = "dead"; rk = 0; _skip = false; G.end_reflex(); G.sfx("rewind", null, 0); await get_tree().create_timer(.7).timeout
	if G.stats.rewinds == 1: G.said.erase("m_dead"); G.radio("m_dead", false, true)
	var t := 0.0; var L := 3.6 if G.stats.rewinds == 1 else 1.7
	while t < L and not _skip: await get_tree().process_frame; t += get_process_delta_time(); rk = clampf(t / .9, 0, 1); if fmod(t, 1.3) < .02: G.sfx("rewind", null, -4)
	get_tree().paused = false; get_tree().reload_current_scene()
var res := {}; var _copied := false
func results(): res = Store.finish(); mode = "rank"; rk = 0; fade_to = .86; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
static var WEB := OS.has_feature("web")
var _had := false
func _full(): var w := get_window(); w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
func _pause(): prev = "play"; mode = "pause"; page = "main"; sel = 0; get_tree().paused = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
func _resume(): mode = "play"; Store.save_settings(); get_tree().paused = false; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
## Browsers take the mouse back on Esc (the game never sees that key) and may refuse to give it again for a second: pause on loss, retake on a click.
func _browser():
	var cap := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if mode == "play" and not cine and _had and not cap: _had = false; _pause()
	elif mode != "play": _had = false
	elif cap: _had = true

# ---------------------------------------------------------------- menus
var page := "main"; var _rects: Array = []
const DESC := {"NEW GAME": "Steal their voices. Mind the thunder.", "CONTINUE": "Pick up from your last marked tape.", "DIFFICULTY": "", "RESTART FROM MARK": "Rewind to the last checkpoint.", "RECORDS": "What you have pulled off, and what is left."}
func items() -> Array:
	var set_ := [["DIFFICULTY", func(): return G.d("EASY", "NORMAL"), func(_d): G.easy = not G.easy; if mode == "pause": hud_obj()],
		["GRAPHICS", func(): return ["PERFORMANCE", "BALANCED", "HIGH"][G.quality], func(d): G.quality = posmod(G.quality + d, 3); G.level.apply_quality()],
		["LOOK SPEED", func(): return str(int(round(G.sens * 10000))), func(d): G.sens = clampf(G.sens + .0003 * d, .0007, .0079) if not (d > 0 and G.sens > .0076) else .0007],
		["INVERT Y", func(): return "ON" if G.invert else "OFF", func(_d): G.invert = not G.invert],
		["VOLUME", func(): return "%d%%" % roundi(G.vol * 100), func(d): G.vol = _wrap(G.vol + .1 * d); Store.volumes()],
		["MUSIC", func(): return "%d%%" % roundi(G.vol_music * 100), func(d): G.vol_music = _wrap(G.vol_music + .1 * d); Store.volumes()],
		["CAMERA SHAKE", func(): return "ON" if G.shake_on else "OFF", func(_d): G.shake_on = not G.shake_on]]
	if WEB: set_.append(["FULL SCREEN", func(): return "", func(_d): _full()])
	set_.append(["BACK", null, func(_d): _back()])
	match page:
		"settings": return set_
		"controls": return [["CHANGE KEYS", null, func(_d): _page("keys")], ["BACK", null, func(_d): _back()]]
		"keys":
			var l := []; for b in Pad.BINDS: l.append([String(b[1]).to_upper(), func(): return Pad.kname(Pad.keys.get(b[0], b[0])), func(_d): binding = sel])
			l.append(["RESET ALL", null, func(_d): Pad.keys = {}]); l.append(["BACK", null, func(_d): _back()]); return l
		"records", "credits": return [["BACK", null, func(_d): _back()]]
	if mode == "title":
		var a := []
		if Store.has_run(): a.append(["CONTINUE", null, func(_d): Store.load_run(); _go()])
		a.append(["NEW GAME", null, func(_d): Store.drop_run(); G.new_game(); _go()])
		a.append(["DIFFICULTY", func(): return G.d("EASY", "NORMAL"), func(_d): G.easy = not G.easy; Store.save_settings()])
		a.append_array([["SETTINGS", null, func(_d): _page("settings")], ["CONTROLS", null, func(_d): _page("controls")], ["RECORDS", null, func(_d): _page("records")], ["CREDITS", null, func(_d): _page("credits")]])
		if not WEB: a.append(["QUIT", null, func(_d): get_tree().quit()])
		return a
	var b := [["RESUME", null, func(_d): _resume()], ["RESTART FROM MARK", null, func(_d): get_tree().paused = false; G.end_reflex(); get_tree().reload_current_scene()], ["SETTINGS", null, func(_d): _page("settings")], ["CONTROLS", null, func(_d): _page("controls")], ["QUIT TO TITLE", null, func(_d): get_tree().paused = false; G.end_reflex(); G.new_game(); G.started = false; G.music(""); get_tree().reload_current_scene()]]
	return b
func _wrap(v: float) -> float: return 0.0 if v > 1.05 else (1.0 if v < -.05 else snappedf(v, .1))
func _page(p: String): page = p; sel = 0
func _back(): Store.save_settings(); sel = 0; page = "controls" if page == "keys" else "main"
func _go():
	Store.save_settings(); fade_to = 0; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if G.checkpoint > 0 or get_parent().built_easy != G.easy: G.started = true; G.set_meta("fresh", G.checkpoint == 0); get_tree().reload_current_scene()
	else: get_parent().open()
var binding := -1
func _menu_input(e) -> bool:
	if binding >= 0:
		if e is InputEventKey and e.pressed and not e.echo:
			var good: bool = e.physical_keycode != KEY_ESCAPE and Pad.bind(Pad.BINDS[binding][0], e.physical_keycode); G.sfx("ui_ok" if good else "ui", null, -6, 1.0 if good else .6)
			if good or e.physical_keycode == KEY_ESCAPE: binding = -1
		elif e is InputEventMouseButton and e.pressed or e is InputEventJoypadButton and e.pressed: binding = -1
		return e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton
	var it := items(); sel = clampi(sel, 0, it.size() - 1); var mv := 0; var lr := 0; var ok := false; var esc := false
	if e is InputEventKey and e.pressed:
		match e.physical_keycode:
			KEY_W, KEY_UP: mv = -1
			KEY_S, KEY_DOWN: mv = 1
			KEY_A, KEY_LEFT: lr = -1
			KEY_D, KEY_RIGHT: lr = 1
			KEY_ENTER, KEY_SPACE, KEY_E, KEY_KP_ENTER: ok = not e.echo
			KEY_ESCAPE: esc = not e.echo
	elif e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_DPAD_UP: mv = -1
			JOY_BUTTON_DPAD_DOWN: mv = 1
			JOY_BUTTON_DPAD_LEFT: lr = -1
			JOY_BUTTON_DPAD_RIGHT: lr = 1
			JOY_BUTTON_A, JOY_BUTTON_X: ok = true
			JOY_BUTTON_B, JOY_BUTTON_START: esc = true
	elif e is InputEventMouseMotion:
		var q: Vector2 = c.get_local_mouse_position(); for i in _rects.size(): if i < it.size() and _rects[i].has_point(q) and sel != i: sel = i; G.sfx("ui", null, -14)
		return false
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var q: Vector2 = c.get_local_mouse_position(); var on := false
		for i in _rects.size(): if i < it.size() and _rects[i].has_point(q): sel = i; on = true
		if on: ok = true
		elif page == "main" and mode == "pause" and WEB: _resume(); return true
	if mv: sel = posmod(sel + mv, it.size()); G.sfx("ui", null, -10)
	elif lr and it[sel][1] != null: it[sel][2].call(lr); G.sfx("ui", null, -8)
	elif ok: G.sfx("ui_ok" if it[sel][1] == null else "ui", null, -6); it[sel][2].call(1)
	elif esc:
		if page != "main": _back()
		elif mode == "pause": _resume()
	else: return false
	return true
func _input(e):
	Pad.watch(e)
	if WEB and mode == "play" and not cine and (e is InputEventMouseButton or e is InputEventKey) and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not (e is InputEventKey and e.physical_keycode == KEY_ESCAPE): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var key: int = e.physical_keycode if e is InputEventKey and e.pressed and not e.echo else 0; var joy: int = e.button_index if e is InputEventJoypadButton and e.pressed else -1; var click: bool = e is InputEventMouseButton and e.pressed and e.button_index == 1
	match mode:
		"title", "pause": if _menu_input(e): get_viewport().set_input_as_handled()
		"play":
			if key == KEY_ESCAPE or joy == JOY_BUTTON_START:
				if cine: skip = true
				else: _pause()
			elif (cine or story) and (key in [KEY_SPACE, KEY_ENTER] or joy == JOY_BUTTON_A or click): skip = true
			elif key == KEY_M or joy == JOY_BUTTON_BACK: if map: map.on = not map.on
			elif key == KEY_H: help_t = 0.0 if help_t > 0 else 12.0
		"dead": if rk >= 1 and (key or joy >= 0 or click): _skip = true
		"rank":
			if key == KEY_C: _copied = true; G.sfx("ui_ok"); DisplayServer.clipboard_set("I finished Nightingale Station as %s: %d:%02d, %d alarms, %d voices stolen, %d seconds spent as a vending machine.%s" % [G.rank(), int(G.stats.time) / 60, int(G.stats.time) % 60, G.stats.alerts, G.tapes.size(), int(G.stats.vending), "  https://sahar227.github.io/nightingale-station/" if WEB else ""])
			if rk > 3.6 and (key == KEY_ENTER or joy == JOY_BUTTON_A or click and Rect2(100, c.size.y - 112, 270, 62).has_point(c.get_local_mouse_position())): G.new_game(); G.started = false; G.music(""); get_tree().reload_current_scene()
var skip := false
func hud_obj(): obj = get_parent().obj(G.checkpoint)
var _tool := 0.0; var _last_tool := -1; var _busy := 0.0
func _process(dt):
	fade = move_toward(fade, fade_to, dt * .9); hurt = move_toward(hurt, 0, dt * 1.6); help_t = maxf(0, help_t - (0.0 if get_tree().paused else dt)); if mode == "rank": rk += dt
	if WEB: _browser()
	if mode == "play" and not cine: _tipstep(dt)
	if map != null: map.visible = mode == "play" and map.on and not cine and not story and is_instance_valid(G.player) and not G.player.staged; map.position = Vector2(c.size.x - 236 - 52, 48)
	var P = G.player; var low: float = 0.0 if not is_instance_valid(P) else (1 - P.hp / 100.0) * .8
	if is_instance_valid(P): # the tool panel comes forward when you use it
		var sig: int = P.tool * 1000 + G.darts * 40 + G.coins; if sig != _last_tool: _last_tool = sig; _tool = 4.0
		if P.aiming or P.disguised or P.parrot_state != "wrist": _tool = 1.5
		_tool = maxf(0, _tool - dt); _busy = lerpf(_busy, 1.0 if P.last_noise > 1.0 or P.exposure > .3 or G.phase != "calm" else 0.0, dt * 4)
	fm.set_shader_parameter("k", rk if mode == "dead" else (.10 if mode == "pause" else 0.0)); fm.set_shader_parameter("hurt", maxf(hurt, low) if mode in ["play", "dead"] else 0.0); fm.set_shader_parameter("focus", clampf(G.reflex_t * 5.0, 0, 1) if G.reflex_t > 0 else 0.0); c.queue_redraw()

# ---------------------------------------------------------------- drawing kit
func tx(p: Vector2, s: String, z: int, col := INK, al := 0, w := -1.0, f: Font = null):
	if col.a <= .01: return
	if f == null: f = F
	c.draw_string(f, p + Vector2(0, 2), s, al, w, z, Color(0, 0, 0, col.a * .6)); c.draw_string(f, p, s, al, w, z, col)
var _sb := {}
func panel(r: Rect2, col := DK, rad := 6, border := Color.TRANSPARENT, bw := 0):
	var k := "%s%d%s%d" % [col, rad, border, bw]
	if not _sb.has(k): var b := StyleBoxFlat.new(); b.bg_color = col; b.set_corner_radius_all(rad); b.border_color = border; b.set_border_width_all(bw); b.anti_aliasing = true; _sb[k] = b
	if _sb.size() > 240: _sb.clear()
	else: c.draw_style_box(_sb[k], r)
## text with key names drawn as keycaps: "[E]  Take down"
func keyed(p: Vector2, s: String, z: int, col := INK, centre := false, f: Font = null) -> float:
	s = Pad.text(s); if f == null: f = FB
	var parts := []; var i := 0; var W := 0.0
	while i < s.length():
		var a := s.find("[", i)
		if a < 0: parts.append([s.substr(i), false]); break
		if a > i: parts.append([s.substr(i, a - i), false])
		var b := s.find("]", a); if b < 0: b = s.length()
		parts.append([s.substr(a + 1, b - a - 1), true]); i = b + 1
	for q in parts: q.append(f.get_string_size(q[0], 0, -1, z if not q[1] else int(z * .82)).x + (z * .62 if q[1] else 0.0)); W += q[2]
	var x := p.x - (W / 2 if centre else 0.0)
	for q in parts:
		if q[1]: panel(Rect2(x, p.y - z * .90, q[2], z * 1.18), Color(col.r, col.g, col.b, snappedf(col.a, .05)), 5); c.draw_string(f, Vector2(x + z * .31, p.y - z * .02), q[0], 0, -1, int(z * .82), Color(.03, .04, .05, col.a))
		else: tx(Vector2(x, p.y), q[0], z, col, 0, -1, f)
		x += q[2]
	return W
## the same, wrapped to a width
func _wrapk(p: Vector2, s: String, z: int, col: Color, w: float):
	var line := ""; var y := p.y; var hold := ""
	for wd in s.split(" "):
		if hold != "": wd = hold + " " + wd; hold = ""   # never break inside a key name
		if wd.count("[") > wd.count("]"): hold = wd; continue
		var t: String = wd if line == "" else line + " " + wd
		if F.get_string_size(Pad.text(t), 0, -1, z).x > w: keyed(Vector2(p.x, y), line, z, col, false, F); y += z * 1.22; line = wd
		else: line = t
	keyed(Vector2(p.x, y), line, z, col, false, F)
func grad(r: Rect2, a: Color, b: Color, horiz := false):
	var q := PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]); c.draw_polygon(q, PackedColorArray([a, b, b, a] if horiz else [a, a, b, b]))
func _draw():
	var S := c.size; var m := S / 2
	if fade > 0 and mode == "rank": c.draw_rect(Rect2(Vector2.ZERO, S), Color(0, .005, .01, fade))
	match mode:
		"title": _title(S)
		"play": _play(S, m)
		"dead": tx(Vector2(0, m.y - 6), "TAPE ENDS", 110, RED, 1, S.x, FB); tx(Vector2(0, m.y + 44), "<<  rewinding to %s" % G.d("your last quiet moment", "the last mark"), 28, INK, 1, S.x); tx(Vector2(0, m.y - 124), G.cause, 32, AMB, 1, S.x); tx(Vector2(0, m.y + 84), "+15 seconds on the clock", 22, Color(INK, .6), 1, S.x)
		"pause": c.draw_rect(Rect2(Vector2.ZERO, S), Color(.0, .01, .02, .66)); tx(Vector2(118, 200), "PAUSED" if page == "main" else page.to_upper(), 84, INK, 0, -1, FB); _menu(Vector2(120, 290), S); if page == "main": tx(Vector2(120, S.y - 90), obj, 28, AMB)
		"rank": _rank(S)
	if cine and mode != "rank":
		var h := S.y * .105; c.draw_rect(Rect2(0, 0, S.x, h), Color.BLACK); c.draw_rect(Rect2(0, S.y - h, S.x, h + 1), Color.BLACK)
		if mode == "play" and G.started: keyed(Vector2(S.x - 200, S.y - h * .38), "[SPACE]  Skip", 22, Color(INK, .55), false, F)
	if fade > 0 and mode != "rank": c.draw_rect(Rect2(Vector2.ZERO, S), Color(0, 0, 0, fade))
	if mode in ["play", "end", "dead"]: _subs(S, m)
## a line that was cut off takes its words with it
func _live(q) -> bool: return q != null and G.time <= q.e and not (G._cur != "" and G.lines.has(G._cur) and q.t == G.lines[G._cur].t and not G._radio.playing and G.time - q.b > .3 and G.time < q.e - .6)
func _talking() -> bool: return subs.any(_live)
func _subs(S: Vector2, m: Vector2):
	var y0 := S.y * (.965 if cine else .86)
	for q in subs:
		if not _live(q): continue
		var a := clampf(minf((G.time - q.b) * 7, (q.e - G.time) * 4), 0, 1); var w := minf(1180, S.x - 200); var ts := F.get_multiline_string_size(q.t, 1, w, 36); var y := y0 - ts.y; var bw := maxf(ts.x, 90) + 60
		panel(Rect2(m.x - bw / 2, y - 60, bw, ts.y + 46), Color(0, 0, 0, snappedf(.55 * a, .05)), 8)
		tx(Vector2(0, y - 38), q.w, 22, Color(AMB if q.w in OVER else GO if q.w == "PARROT" else Color(.75, .8, .86), a), 1, S.x, FB)
		c.draw_multiline_string(F, Vector2(m.x - w / 2, y + 2), q.t, 1, w, 36, -1, Color(0, 0, 0, .8 * a)); c.draw_multiline_string(F, Vector2(m.x - w / 2, y), q.t, 1, w, 36, -1, Color(INK, a)); y0 = y - 70
func _kn(i: int) -> String:
	if Pad.using: return "[~%s]" % KEYS[i][2]
	var k: String = KEYS[i][0]; if k == "WASD": return "[%s]" % "".join([KEY_W, KEY_A, KEY_S, KEY_D].map(func(q): return Pad.kname(Pad.keys.get(q, q))))
	return "[%s]" % k
func _menu(p: Vector2, S: Vector2):
	var it := items(); _rects = []
	if page == "controls":
		for i in KEYS.size(): var q := p + Vector2(0 if i < 9 else 620, (i % 9) * 48); keyed(q, _kn(i), 26, AMB); tx(q + Vector2(210, 0), KEYS[i][1], 27, INK)
		p.y += 9 * 48 + 40
	elif page == "records": _records(p, S); p.y += 470
	elif page == "credits":
		for i in CREDITS.size(): tx(p + Vector2(0, i * 58), CREDITS[i][0], 22, AMB, 0, -1, FB); tx(p + Vector2(330, i * 58), CREDITS[i][1], 27, INK)
		p.y += CREDITS.size() * 58 + 30
	if page == "keys":
		for i in it.size():
			var on := i == sel; var q := p + Vector2(0 if i < 10 else 640, (i % 10) * 54); var r := Rect2(q.x - 22, q.y - 36, 600, 50); _rects.append(r); if on: grad(r, Color(AMB, .26), Color(AMB, 0), true)
			tx(q, it[i][0], 31, INK if on else Color(INK, .65), 0, -1, FB); if it[i][1] != null: tx(q + Vector2(300, 0), "PRESS A KEY" if binding == i else it[i][1].call(), 29, RED if binding == i else (AMB if on else Color(INK, .7)))
		tx(p + Vector2(0, 580), "Pick an action, then press its new key. Esc cancels.", 25, Color(INK, .6)); return
	for i in it.size():
		var on := i == sel; var y := p.y + i * 56; var r := Rect2(p.x - 22, y - 38, 560, 52); _rects.append(r)
		if on: grad(Rect2(r.position, r.size), Color(AMB, .26), Color(AMB, 0), true); c.draw_rect(Rect2(p.x - 22, y - 38, 4, 52), AMB)
		tx(Vector2(p.x, y), it[i][0], 38, INK if on else Color(INK, .62), 0, -1, FB)
		if it[i][1] != null: tx(Vector2(p.x + 270, y), ("<  %s  >" if on else "%s") % it[i][1].call(), 32, AMB if on else Color(INK, .62), 0, -1, F)
const CREDITS := [["STORY, CODE, LEVEL, SCORE", "Made with Claude"], ["ENGINE", "Godot 4, MIT licence"], ["MOTION", "CMU Graphics Lab Motion Capture Database"], ["VOICES", "Piper, trained on LibriTTS-R (CC BY 4.0)"], ["SURFACES", "ambientCG (CC0)"], ["LETTERING", "Barlow Condensed by Jeremy Tribby (OFL)"], ["WITH THANKS", "to everyone who has ever hidden inside a vending machine"]]
func _records(p: Vector2, _S: Vector2):
	var r := Store.records(); var n := 0
	for f in Store.FEATS:
		var ok: bool = r.got.has(f[0]); var q := p + Vector2(0, n * 44); n += 1; c.draw_circle(q + Vector2(8, -9), 8, AMB if ok else Color(INK, .3), ok, -1.0 if ok else 2.0, true); tx(q + Vector2(34, 0), f[1], 28, INK if ok else Color(INK, .5), 0, -1, FB); tx(q + Vector2(330, 0), f[2], 25, Color(INK, .85 if ok else .45))
	tx(p + Vector2(860, 0), "WAYS IN   %d / 5" % r.ways.size(), 28, AMB, 0, -1, FB); n = 1
	for w in Store.WAYS: var ok: bool = r.ways.has(w); tx(p + Vector2(860, n * 40 + 4), Store.WAYS[w] if ok else "?  ?  ?", 25, INK if ok else Color(INK, .4)); n += 1
	tx(p + Vector2(860, 262), "CALLSIGNS   %d / 8" % r.ranks.size(), 28, AMB, 0, -1, FB); n = 0
	for k in RANKS: var ok: bool = r.ranks.has(k); tx(p + Vector2(860 + 270 * (n / 4), 300 + (n % 4) * 36), k if ok else HINT[k], 24, INK if ok else Color(INK, .4)); n += 1
	if r.best > 0: tx(p + Vector2(0, 8 * 44 + 30), "BEST TIME (%s)   %d:%02d" % [G.d("EASY", "NORMAL"), int(r.best) / 60, int(r.best) % 60], 28, AMB, 0, -1, FB)
func _title(S: Vector2):
	grad(Rect2(0, 0, S.x * .62, S.y), Color(0, .01, .02, .80), Color(0, .01, .02, 0), true)
	if page == "main":
		tx(Vector2(114, S.y * .27), "NIGHTINGALE", 168, INK, 0, -1, FB); tx(Vector2(120, S.y * .27 + 66), "S T A T I O N", 58, AMB, 0, -1, F); _menu(Vector2(122, S.y * .46), S)
		var it := items(); var d: String = G.d("Gentler guards, and the map shows the way.", "Full patrols, sharper senses, radio checks.") if it[sel][0] == "DIFFICULTY" else DESC.get(it[sel][0], "")
		tx(Vector2(122, S.y - 96), d, 26, Color(INK, .8)); tx(Vector2(122, S.y - 58), "Headphones recommended", 21, Color(INK, .45))
	else: c.draw_rect(Rect2(Vector2.ZERO, S), Color(0, .01, .02, .55)); tx(Vector2(118, 200), page.to_upper(), 84, INK, 0, -1, FB); _menu(Vector2(120, 290), S)

# ---------------------------------------------------------------- in play
func _edge(ang: float, a: float, col: Color, m: Vector2, r := 230.0):
	c.draw_arc(m, r, ang - .16, ang + .16, 18, Color(0, 0, 0, .35), 7, true); c.draw_arc(m, r, ang - .16 * a, ang + .16 * a, 18, col, 5, true)
func _head(cam: Camera3D, p: Vector3, S: Vector2):
	if cam.is_position_behind(p): return null
	var q := cam.unproject_position(p); return q if Rect2(Vector2(30, 60), S - Vector2(60, 130)).has_point(q) else null
## what a guard is thinking, over his head
func _minds(S: Vector2, m: Vector2):
	var P = G.player; var cam: Camera3D = P.cam
	for g in G.guards:
		if g.state in ["down", "sleep", "held", "seized"]: continue
		var a: float = 1.0 if g.state == "alert" else g.aware; var since: float = G.time - g.mark_t; var d: float = g.global_position.distance_to(P.global_position)
		if a < .05 and since > 1.2 or d > 42: continue
		var hot: bool = g.state == "alert"; var col := RED if hot else INK.lerp(AMB, clampf(a * 2.2, 0, 1)); var q = _head(cam, g.global_position + Vector3.UP * (2.12 + d * .012), S)
		if q == null:
			var v: Vector3 = (g.global_position - P.global_position) * Basis(Vector3.UP, P.yaw); _edge(atan2(v.z, v.x), a, col, m); continue
		var pop := 1.0 + 1.5 * exp(-since * 9.0) * cos(since * 26.0) if since < .8 else 1.0; var z := clampf(46.0 - d * .8, 24, 46) * pop
		if hot or g.mark == "!" and since < 1.4: q.y -= 4.0; tx(q + Vector2(-60, z * .1), "!", int(z * 1.75), Color(RED, 1), 1, 120, FB)
		elif g.state in ["curious", "search", "wakebody"]: tx(q + Vector2(-60, z * .1), "?", int(z * 1.25), AMB, 1, 120, FB); if g.state == "curious": c.draw_arc(q + Vector2(0, -z * .33), z * .66, -PI / 2, -PI / 2 + TAU * a, 28, RED, 3, true)
		else: # filling up: a small eye that opens
			var w := z * .62; var o: float = clampf(a * 1.6, .12, 1); var e := PackedVector2Array(); for i in 13: var t := i / 12.0; e.append(q + Vector2(lerpf(-w, w, t), -sin(t * PI) * w * .62 * o))
			for i in 13: var t := i / 12.0; e.append(q + Vector2(lerpf(w, -w, t), sin(t * PI) * w * .62 * o))
			c.draw_polyline(e, Color(0, 0, 0, .6), 6, true); c.draw_polyline(e, col, 2.5, true); c.draw_circle(q, w * .34 * o, col)
	var eyes: Array = get_tree().get_nodes_in_group("cctv").map(func(k): return [k, k.aware, GO.lerp(RED, k.aware), "CAMERA"])
	if is_instance_valid(G.dog) and not G.dog.friend: eyes.append([G.dog, 1.0 if G.dog.state == "warn" else G.dog.aware, RED, "STOP AND CROUCH" if G.dog.state == "warn" else "BISCUIT"])
	for e in eyes:
		if e[1] < .04: continue
		var v: Vector3 = (e[0].global_position - P.global_position) * Basis(Vector3.UP, P.yaw); var ang := atan2(v.z, v.x); _edge(ang, e[1], e[2], m); tx(m + Vector2.from_angle(ang) * 262 + Vector2(-60, 6), e[3], 19, e[2], 1, 120, FB)
func _side(P, at: Vector3) -> String: var v: Vector3 = (at - P.global_position) * Basis(Vector3.UP, P.yaw); return "behind you" if v.z > absf(v.x) else ("on your right" if v.x > 0 else "on your left")
func _call_say(P, S: Vector2, caller) -> String: return "stop him, or get out of his sight" if _head(P.cam, caller.global_position + Vector3.UP * 1.4, S) != null else "he is %s: get out of his sight" % _side(P, caller.global_position)
func _spot_say(P, S: Vector2) -> String:
	if not is_instance_valid(G.reflex_g): return "get out of sight"
	if _head(P.cam, G.reflex_g.global_position + Vector3.UP * 1.4, S) == null:
		return "he is %s: get out of sight" % _side(P, G.reflex_g.global_position)
	return Pad.text("aim [RMB] and dart him, or dive out of sight") if G.darts > 0 else "dive out of sight"
func caller_on() -> bool: return G.guards.any(func(g): return g.state == "alert" and g.call_t > 0)
func _banner(S: Vector2, t: String, sub: String, col: Color, k := -1.0):
	var y := 128.0; grad(Rect2(S.x * .22, y, S.x * .28, 62), Color(col, 0), Color(col.darkened(.72), .78), true); grad(Rect2(S.x * .5, y, S.x * .28, 62), Color(col.darkened(.72), .78), Color(col, 0), true)
	tx(Vector2(0, y + 45), t, 44, col, 1, S.x, FB); if k >= 0: c.draw_rect(Rect2(S.x / 2 - 170 * k, y + 62, 340 * k, 3), col)
	if sub != "": tx(Vector2(0, y + 94), sub, 25, INK, 1, S.x)
func _want_voice(P) -> bool: return P.rec_src != null and P.hidden == null and G.reflex_t <= 0 and (P.rec_src.kind not in G.tapes or P.rec_src.id == "s_order1" and G.tape_audio.get("come", "") != "s_order1")
func _play(S: Vector2, m: Vector2):
	var P = G.player
	if not is_instance_valid(P) or cine or P.staged: return
	if story:
		var ol := obj.split("\n"); for i in ol.size(): tx(Vector2(70, 84 + i * 34), ol[i], 27, Color(INK, .9))
		for it in G.level.inter: if it.on and it.has("tag"): var q = _head(P.cam, it.pos + Vector3.UP * it.get("up", .75), S); if q != null and P.prompt == "": tx(q + Vector2(-120, 0), it.tag, 24, Color(AMB, .95), 1, 240, FB); c.draw_line(q + Vector2(0, 10), q + Vector2(0, 34), Color(AMB, .8), 2)
		if G._radio.playing: keyed(Vector2(S.x - 200, 84), "[SPACE]  Skip", 22, Color(INK, .5), false, F)
		if P.prompt != "": keyed(Vector2(m.x, S.y * .62), P.prompt, 34, INK, true)
		return
	if G.reflex_t > 0: # held breath
		var k: float = G.reflex_t / G.reflex_len; c.draw_arc(m, 330, -PI / 2, -PI / 2 + TAU * k, 90, Color(RED, .55), 3, true); _banner(S, "SPOTTED", _spot_say(P, S), RED, k)
	grad(Rect2(0, S.y - 170, S.x, 170), Color(0, 0, 0, 0), Color(0, 0, 0, .42)); grad(Rect2(0, 0, S.x, 130), Color(0, 0, 0, .34), Color(0, 0, 0, 0))
	var hot: bool = G.phase == "alert" or G.reflex_t > 0 or caller_on() or P.words != null
	if tipq.size() and help_t <= 0 and G.reflex_t <= 0 and not (hot and tipq[0].id not in ["alert", "call"]) and not (_talking() and tipq[0].id not in ["alert", "call", "move", "crouch", "ears"]): # hint card
		var a := clampf(minf(tip_t, TIP - tip_t) * 4, 0, 1); var t := Pad.text(tipq[0].t); var ts := F.get_multiline_string_size(t, 0, 470, 30); c.draw_set_transform(Vector2(0, 24 if obj.contains("\n") else 0)); panel(Rect2(48, 122, 512, ts.y + 34), Color(.015, .025, .035, snappedf(.74 * a, .06)), 6); c.draw_rect(Rect2(48, 128, 4, ts.y + 18), Color(AMB, a)); _wrapk(Vector2(70, 162), tipq[0].t, 30, Color(INK, a), 470); c.draw_set_transform(Vector2.ZERO)
	# somewhere to put him: nearest free locker, nearest edge
	if P.dragging != null and is_instance_valid(G.level):
		var spots := []; var ls: Array = G.level.lockers.filter(func(l): return l.body == null and absf(l.pos.y - P.global_position.y) < 1.5 and G.is_indoors(l.pos) == G.is_indoors(P.global_position))
		if not ls.is_empty(): ls.sort_custom(func(a, b): return a.pos.distance_squared_to(P.global_position) < b.pos.distance_squared_to(P.global_position)); spots.append(["LOCKER", ls[0].pos + Vector3.UP * 1.5, ls[0].pos])
		var ed: Dictionary = G.level.sea_edge(P.global_position, 30.0) if not G.is_indoors(P.global_position) else {}
		if not ed.is_empty(): spots.append(["WATER", ed.at + Vector3.UP * .6, ed.at])
		for s in spots:
			var dd: float = Vector2(s[2].x - P.global_position.x, s[2].z - P.global_position.z).length(); var q = _head(P.cam, s[1], S)
			if dd < 1.6 or dd > 30 or q == null: continue
			c.draw_rect(Rect2(q - Vector2(7, 7), Vector2(14, 14)), Color(.5, .75, 1, .95), false, 2.0); tx(q + Vector2(-80, 34), "%s  %d m" % [s[0], int(dd)], 21, Color(.65, .85, 1, .95), 1, 160, FB)
	# goal marker in the world
	var gp = G.goal_pos()
	if G.easy and gp != null:
		var w3: Vector3 = (map.next_corner() if map != null and G.is_indoors(P.global_position) else gp) + Vector3.UP * 1.6; var ds: float = P.global_position.distance_to(gp); var q = _head(P.cam, w3, S)
		if ds > 3 and q != null: var gc := Color(GO, .85); c.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -10), q + Vector2(9, 0), q + Vector2(0, 10), q + Vector2(-9, 0)]), Color(0, 0, 0, .4)); c.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -8), q + Vector2(7, 0), q + Vector2(0, 8), q + Vector2(-7, 0)]), gc); tx(q + Vector2(-50, 34), "%d m" % int(ds), 21, gc, 1, 100)
	_minds(S, m); _storm(S, m)
	for h in hits.duplicate():
		if G.time - h[1] > 1.2: hits.erase(h); continue
		var v: Vector3 = (h[0] - P.global_position) * Basis(Vector3.UP, P.yaw); var ang := atan2(v.z, v.x); c.draw_arc(m, 150, ang - .3, ang + .3, 20, Color(RED, 1.2 - (G.time - h[1])), 10, true)
	# one banner at a time, the most urgent
	var caller = null; var heldg = null
	for g in G.guards:
		if g.state == "alert" and g.call_t > 0: caller = g
		if g.state == "held": heldg = g
	if G.reflex_t > 0: pass
	elif caller != null: _banner(S, "HE'S CALLING IT IN   %.1f" % caller.call_t, _call_say(P, S, caller), RED, clampf(caller.call_t / G.d(3.2, 1.7), 0, 1))
	elif G.phase == "alert": _banner(S, "ALERT", G.cause, RED, clampf(G.phase_t / G.d(5.0, 9.0), 0, 1))
	elif G.phase == "search": _banner(S, "THEY ARE SEARCHING", "", AMB, clampf(G.phase_t / G.d(9.0, 24.0), 0, 1))
	elif G.radio_check != null and G.radio_check.asked: _banner(S, "CONTROL WANTS AN ANSWER   %d" % ceili(G.radio_check.t), Pad.text("play an ALL CLEAR tape [V]" if "clear" in G.tapes else "record someone saying all clear, or get away from the body"), AMB, clampf(G.radio_check.t / G.d(30.0, 15.0), 0, 1))
	elif heldg != null: _banner(S, "HELD UP" if heldg.cover_t > 2.4 else "KEEP HIM COVERED   %.1f" % heldg.cover_t, "step in close" if not heldg.robbed else "he will talk: hold the recorder on him", AMB if heldg.cover_t > 1.4 else RED)
	var py := S.y * (.565 if subs.all(_live) else .64)
	if G.level.crank.on: c.draw_arc(m + Vector2(0, 60), 34, 0, TAU, 48, Color(0, 0, 0, .5), 9, true); c.draw_arc(m + Vector2(0, 60), 34, -PI / 2, -PI / 2 + TAU * G.level.crank.k, 48, AMB, 6, true); tx(Vector2(0, S.y * .5 + 122), "CRANKING", 22, AMB, 1, S.x, FB)
	if P.prompt != "" and not G.level.crank.on and not P.recording and not _want_voice(P): keyed(Vector2(m.x, py), P.prompt, 32, INK, true)
	elif P.hint_low: keyed(Vector2(m.x, py), "[X]  Crawl through", 30, INK, true)
	elif P.cover != null: keyed(Vector2(m.x, py), "[F]  Knock", 24, Color(INK, .7), true)
	if P.words != null:
		if P.recording: tx(Vector2(0, S.y * .60), "STEALING HIS VOICE", 32, RED, 1, S.x, FB); c.draw_rect(Rect2(m.x - 120, S.y * .60 + 14, 240 * P.rec_t / .9, 4), RED)
		else: keyed(Vector2(m.x, S.y * .60), "[HOLD R]  Steal his last words", 30, AMB, true)
	elif P.recording:
		var ok: bool = P.rec_src != null; tx(Vector2(0, S.y * .60), "REC" if ok else "GOT IT" if G.time - P.rec_got < 2.5 else ("TOO LATE. HE WILL SAY IT AGAIN" if G.time - P.rec_seen < 3.0 else "NO VOICE IN RANGE"), 30, RED if ok else Color(INK, .7), 1, S.x, FB)
		if ok: for i in 40: var h := absf(sin(G.time * 13 + i * 1.7) * sin(G.time * 7.3 + i * .6)) * 30 + 3; c.draw_rect(Rect2(m.x - 160 + i * 8, S.y * .60 + 32 - h / 2, 4, h), RED if i / 40.0 < P.rec_t / .9 else Color(1, 1, 1, .25))
	elif _want_voice(P): keyed(Vector2(m.x, S.y * .60), "[HOLD R]  Steal " + ("the sergeant's order" if P.rec_src.id == "s_order1" else G.tape_name(P.rec_src.kind).to_lower()), 28, Color(AMB, .75 + .25 * sin(G.time * 7)), true)
	if P.aiming:
		var rc := INK if P.tool != 0 or P.aim_on == 0 else (AMB if P.aim_on == 1 else RED); c.draw_circle(m, 2.6, rc); c.draw_arc(m, 12.0 if P.aim_on < 2 else 9.0, 0, TAU, 32, Color(rc, .6 if P.aim_on == 0 else 1.0), 1.5 if P.aim_on == 0 else 2.5, true)
		if P.tool == 0 and P.aim_on == 1: tx(m + Vector2(-100, 44), "body: stuns him", 19, Color(AMB, .8), 1, 200)
	if G.time - hitmark < .28: var hk: float = 1 - (G.time - hitmark) / .28; for a in 4: var dv := Vector2.from_angle(PI / 4 + a * PI / 2); c.draw_line(m + dv * (9 + 6 * hk), m + dv * (20 + 8 * hk), Color(RED if hithead else INK, hk), 3, true)
	_kit(S)
	if P.wheel: _tapes(S, m)
	var oa := (clampf(8 - (G.time - obj_t), .0, 1) * .25 + .75) * (0.0 if hot else 1.0); c.draw_rect(Rect2(52, 52, 4, 50), Color(AMB, oa)); tx(Vector2(70, 70), "OBJECTIVE", 18, Color(AMB, oa), 0, -1, FB); var ol := obj.split("\n"); keyed(Vector2(70, 98), ol[0], 32, Color(INK, oa), false, F); if ol.size() > 1: keyed(Vector2(70, 130), ol[1], 28, Color(INK, oa * .9), false, F)
	var ty := 348.0 if map != null and map.on else 170.0
	for t in toasts.duplicate():
		if hot and G.time - t[1] < 4 and t[0].begins_with("TAPE MARKED"): t[1] += get_process_delta_time(); continue
		var a := clampf(5.0 - (G.time - t[1]), 0, 1) * clampf((G.time - t[1]) * 8, 0, 1); if G.time - t[1] > 5.0: toasts.erase(t); continue
		var ls: PackedStringArray = Pad.text(t[0]).split("\n"); var sl := (1 - clampf((G.time - t[1]) * 6, 0, 1)) * 30; for i in ls.size(): tx(Vector2(S.x - 652 + sl, ty), ls[i], 34 if i == 0 else 27, Color(AMB if i == 0 else INK, a), 2, 600, FB if i == 0 else F); ty += 32
		ty += 12
	if help_t > 0:
		var a := minf(1, help_t); panel(Rect2(48, 122, 560, 40 + KEYS.size() * 36), Color(.015, .025, .035, snappedf(.8 * a, .08)), 8); for i in KEYS.size(): var q := Vector2(70, 164 + i * 36); keyed(q, _kn(i), 21, Color(AMB, a)); tx(q + Vector2(170, 0), KEYS[i][1], 23, Color(INK, a))
func _storm(S: Vector2, m: Vector2):
	var P = G.player; var w = G.weather; var o := Vector2(m.x, 62); if G.is_indoors(P.global_position): return
	var t := ""; var col := INK; var k := 0.0
	if w.state == "count": t = "LIGHTNING: STAY LOW"; k = w.t / w.COUNT
	elif w.warn: t = "LIGHTNING COMING"; k = 1.0; col = Color(INK, .5 + .5 * sin(G.time * 22))
	elif w.masking: t = "THUNDER: MAKE NOISE"; k = w.t / w.MASK; col = AMB
	else: return
	c.draw_arc(o, 27, 0, TAU, 48, Color(0, 0, 0, .55), 8, true); c.draw_arc(o, 27, -PI / 2, -PI / 2 + TAU * k, 48, col, 5, true); tx(o + Vector2(-200, 58), t, 23, col, 1, 400, FB)
	if w.state == "count": tx(o + Vector2(-40, 12), str(ceili(w.t)), 36, INK, 1, 80, FB)
	else: c.draw_colored_polygon(PackedVector2Array([o + Vector2(4, -15), o + Vector2(-7, 3), o + Vector2(0, 3), o + Vector2(-4, 15), o + Vector2(8, -4), o + Vector2(1, -4)]), col)
func _tapes(S: Vector2, m: Vector2):
	c.draw_rect(Rect2(Vector2.ZERO, S), Color(0, .01, .02, .45)); var P = G.player; var n := G.tapes.size()
	for i in n:
		var an := -PI / 2 + i * TAU / n; var on: bool = i == P.wheel_i; c.draw_arc(m, 150, an - PI / n + .03, an + PI / n - .03, 32, Color(AMB, .9) if on else Color(.1, .13, .16, .85), 70, true)
		var q := m + Vector2.from_angle(an) * 262; tx(q + Vector2(-170, 8), G.tape_name(G.tapes[i]), 32 if on else 25, AMB if on else Color(INK, .8), 1, 340, FB)
	var k: String = G.tapes[P.wheel_i]; tx(m + Vector2(-110, -2), "PLAY AS", 20, Color(INK, .6), 1, 220); c.draw_multiline_string(F, m + Vector2(-95, 24), G.TAPE_HELP[k], 1, 190, 21, -1, INK)
func _kit(S: Vector2):
	var P = G.player; var y := S.y - 58; var a := .45 + .55 * clampf(_tool, 0, 1); var x := 52.0
	for i in 4:
		var on: bool = P.tool == i; var w := 74.0 if on else 54.0; var h := 58.0 if on else 46.0; panel(Rect2(x, y + 22 - h, w, h), Color(.015, .025, .035, .72 if on else .5), 6, Color(AMB, 1.0) if on else Color(1, 1, 1, .10), 2 if on else 1); _icon(i, Vector2(x + w / 2 - (6 if i < 2 else 0), y - h / 2 + 22), Color(AMB, a) if on else Color(INK, a * .7))
		var n: int = [G.darts, G.coins, -1, -1][i]; if n >= 0: tx(Vector2(x, y + 16), str(n), 22 if on else 18, Color(INK if n > 0 else RED, a), 2, w - 7, FB)
		x += w + 8
	var hint: String = ["DART PISTOL", "COIN", "PARROT", "VENDING MACHINE"][P.tool]
	if P.tool == 2 or P.parrot_state == "out": hint = "PARROT" if P.parrot_state != "out" else "PARROT IS OUT   [V] play through it   [G] call back"
	if P.disguised: hint = "STAY STILL, YOU ARE A VENDING MACHINE   [4] unfold"
	if _tool > 0: keyed(Vector2(54, y - 52), hint, 23, Color(INK, clampf(_tool, 0, 1)), false, FB)
	if G.tapes.size(): # the cassette
		var r := Rect2(x + 14, y - 36, 326, 60); panel(r, Color(.05, .045, .04, .82), 6, Color(1, 1, 1, .16), 1); var k: String = G.cur_tape(); var spin: float = P._reel * 2.0
		for e in [r.position + Vector2(26, 29), r.position + Vector2(62, 29)]:
			c.draw_circle(e, 14, Color(INK, .16)); c.draw_circle(e, 13, Color(INK, .75), false, 2, true); for j in 3: c.draw_line(e + Vector2.from_angle(spin + j * TAU / 3) * 4, e + Vector2.from_angle(spin + j * TAU / 3) * 11, Color(INK, .75), 2.5, true)
		tx(r.position + Vector2(88, 27), G.tape_name(k), 25, AMB, 0, 232, FB); keyed(r.position + Vector2(88, 49), "[V] play   [Q] next  %d/%d" % [G.tape_i % G.tapes.size() + 1, G.tapes.size()], 20, Color(INK, .75), false, F)
	# how visible, how loud
	vuv = lerpf(vuv, clampf(P.last_noise / 12.0, 0, 1), .3); var bx := S.x - 330; var va := .5 + .5 * _busy; var lit: bool = P.exposure > .45; var word := "HIDDEN" if P.hidden != null or P.disguised else ("IN THE LIGHT" if lit else ("DIM" if P.exposure > .22 else "IN THE DARK"))
	var near: bool = P.hidden == null and not P.disguised and G.guards.any(func(g): return g._los and g.state not in ["down", "sleep", "held"] and g.aware > .04 and g.global_position.distance_to(P.global_position) < 9.0)
	if near and not lit: word = "TOO CLOSE TO HIDE"
	tx(Vector2(bx, y - 22), word, 22, RED if near else Color(AMB if lit else (INK if P.exposure > .22 else GO), va), 0, -1, FB)
	c.draw_rect(Rect2(bx, y - 12, 278, 6), Color(1, 1, 1, .14)); c.draw_rect(Rect2(bx, y - 12, 278 * clampf(P.exposure, 0, 1), 6), Color(AMB if lit else INK, va))
	for i in 56: var t := i / 56.0; var amp := vuv * 13.0 * absf(sin(i * .9 + G.time * 21) * sin(i * .37 - G.time * 13)) + .8; c.draw_line(Vector2(bx + i * 5, y + 10 - amp), Vector2(bx + i * 5, y + 10 + amp), Color(RED if vuv > .7 else (AMB if vuv > .35 else INK), va * (.35 + .65 * minf(1, vuv * 3))), 2)
	if G.power and P.global_position.distance_to(G.level.generator_pos) < 7.5: tx(Vector2(bx, y - 48), "MASKED BY THE GENERATOR", 20, AMB, 0, -1, FB)
	elif P.wet > .1 and G.is_indoors(P.global_position) and not P.disguised and not G.easy: tx(Vector2(bx, y - 48), "WET BOOTS: LEAVING PRINTS", 20, AMB, 0, -1, FB)
	var st_i := 2 if P.prone else (1 if P.crouch else 0); var sp := Vector2(bx - 36, y - 2); var ic := Color(INK, va)
	if st_i == 0: c.draw_circle(sp + Vector2(0, -26), 5, ic); c.draw_line(sp + Vector2(0, -20), sp + Vector2(0, 0), ic, 5); c.draw_line(sp, sp + Vector2(-5, 20), ic, 4); c.draw_line(sp, sp + Vector2(5, 20), ic, 4)
	elif st_i == 1: c.draw_circle(sp + Vector2(5, -10), 5, ic); c.draw_line(sp + Vector2(2, -5), sp + Vector2(-5, 8), ic, 5); c.draw_line(sp + Vector2(-5, 8), sp + Vector2(5, 10), ic, 4); c.draw_line(sp + Vector2(5, 10), sp + Vector2(2, 20), ic, 4)
	else: c.draw_circle(sp + Vector2(14, 6), 5, ic); c.draw_line(sp + Vector2(8, 9), sp + Vector2(-10, 9), ic, 5); c.draw_line(sp + Vector2(6, 9), sp + Vector2(8, 20), ic, 4); c.draw_line(sp + Vector2(-10, 9), sp + Vector2(-10, 20), ic, 4); c.draw_line(sp + Vector2(-10, 19), sp + Vector2(-20, 19), ic, 4)
func _icon(i: int, p: Vector2, k: Color):
	match i:
		0: c.draw_rect(Rect2(p + Vector2(-17, -7), Vector2(30, 7)), k); c.draw_rect(Rect2(p + Vector2(4, 0), Vector2(8, 13)), k)
		1: c.draw_circle(p, 11, k, false, 3, true); c.draw_line(p + Vector2(0, -5), p + Vector2(0, 5), k, 3)
		2: c.draw_circle(p + Vector2(0, 3), 9, k); c.draw_circle(p + Vector2(7, -7), 6, k); c.draw_colored_polygon(PackedVector2Array([p + Vector2(12, -9), p + Vector2(20, -6), p + Vector2(12, -4)]), k); c.draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 0), p + Vector2(-20, 6), p + Vector2(-6, 9)]), k)
		3: c.draw_rect(Rect2(p + Vector2(-10, -15), Vector2(20, 30)), k, false, 2.5); c.draw_rect(Rect2(p + Vector2(-6, -11), Vector2(9, 14)), k); c.draw_rect(Rect2(p + Vector2(-6, 7), Vector2(10, 4)), k)
func _rank(S: Vector2):
	var s: Dictionary = G.stats; tx(Vector2(118, 130), "THE LINE IS OPEN" if s.get("ending", 0) == 1 else "SILENCE, AT LAST", 36, Color(INK, .8)); tx(Vector2(118, 190), "YOUR CALLSIGN", 24, AMB, 0, -1, FB)
	if rk > .6: var z := int(128 + 60 * exp(-(rk - .6) * 9)); tx(Vector2(114, 306), G.rank(), z, INK, 0, -1, FB); tx(Vector2(120, 350), RANKS.get(G.rank(), ""), 28, Color(INK, .75))
	var rows := [["Time", "%d:%02d%s" % [int(s.time) / 60, int(s.time) % 60, "   NEW BEST" if res.get("new_best", false) else ""]], ["Alarms", str(s.alerts)], ["Rewinds", str(s.rewinds) + ("   +%ds on the clock" % (15 * s.rewinds) if s.rewinds > 0 else "")], ["Put to sleep", str(s.kos)], ["Voices stolen", "%d / 7" % G.tapes.size()], ["Dr. Hale's tapes", "%d / 3" % G.logs.size()], ["Way in", Store.WAYS.get(s.get("way", ""), "-")], ["Seconds spent as a vending machine", "%d" % int(s.vending)], ["When he said run", "you ran" if s.get("obeyed", false) else ("you stood still" if s.get("refused", false) else "-")], ["Biscuit", "came home with you" if G.dog_friend else "still out in the rain"]]
	for i in rows.size(): if rk > 1.2 + i * .14: var y := 430 + i * 46; tx(Vector2(120, y), rows[i][0], 29, Color(INK, .7)); tx(Vector2(540, y), rows[i][1], 29, INK, 0, -1, FB)
	var x := S.x * .56; if rk > 2.4: tx(Vector2(x, 190), "FEATS", 24, AMB, 0, -1, FB)
	var n := 0
	for f in Store.FEATS:
		if rk < 2.5 + n * .12: break
		var ok: bool = res.get("got", {}).has(f[0]); var nw: bool = f[0] in res.get("feats", []); var y := 240 + n * 66; n += 1
		if nw: grad(Rect2(x - 20, y - 34, 620, 62), Color(AMB, .28), Color(AMB, 0), true)
		c.draw_circle(Vector2(x + 8, y - 8), 9, AMB if ok else Color(INK, .3), ok, -1.0 if ok else 2.0, true); tx(Vector2(x + 34, y), f[1] + ("   NEW" if nw else ""), 30, (AMB if nw else INK) if ok else Color(INK, .5), 0, -1, FB); tx(Vector2(x + 34, y + 24), f[2], 22, Color(INK, .7 if ok else .42))
	if rk > 3.6: tx(Vector2(x, 240 + 8 * 66 + 20), "Ways in found: %d of 5" % res.get("ways", {}).size(), 28, AMB, 0, -1, FB); keyed(Vector2(120, S.y - 70), "[ENTER]  Play again        [C]  " + ("Copied" if _copied else "Copy result"), 32, INK); tx(Vector2(x, 240 + 8 * 66 + 56), "Callsigns earned: %d of 8        Ending %s of 2" % [res.get("ranks", {}).size(), "1" if res.get("ends", {}).size() < 2 else "2"], 28, AMB, 0, -1, FB)
const HINT := {"VENDING MACHINE": "stand very still", "NIGHTINGALE": "leave no trace", "LYREBIRD": "let them do the talking", "MOCKINGBIRD": "take every voice", "SHRIKE": "leave them sleeping", "SWIFT": "be quick", "FOGHORN": "wake everyone", "STARLING": "just get through"}
const RANKS := {"VENDING MACHINE": "Nobody suspected a thing. Several were disappointed.", "NIGHTINGALE": "Unseen, unheard, and nobody hurt. The rarest bird there is.", "LYREBIRD": "You were every voice but your own.", "MOCKINGBIRD": "You left with everybody's voice.", "SHRIKE": "A small bird with a long list.", "SWIFT": "Gone before the echo.", "FOGHORN": "They heard you on the mainland.", "STARLING": "Clever, noisy, and out before dawn."}
