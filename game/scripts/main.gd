extends Node3D
## Director: spawns the cast, runs the intro, objectives, the twist and both endings.
const SPAWN := [Vector3(0, .1, 66), Vector3(0, .1, 47.5), Vector3(9.2, .1, 3.8), Vector3(-4, .1, -24.5), Vector3(0, .1, -56)]
const START := [Vector3(-7, .05, 51), Vector3(0, .05, 13), Vector3(15, .05, 37), Vector3(2, .05, -6), Vector3(0, .1, -42)]
const OBJ := ["Get off the pier and into the container yard", "Get inside the Signals Block", "Cross the server hall to the courtyard", "Reach the lighthouse. Be quiet.", "Go in and find Choir"]
var hud; var built_easy := true; var orbit := 0.0; var tcam: Camera3D; var choir_t := false; var opts: Array = []
func _enter_tree(): G.reset_world()
func _ready():
	add_child(load("res://scripts/level.gd").new()); add_child(load("res://scripts/weather.gd").new())
	if G.checkpoint == 2: G.stats.erase("board")   # rewound: nobody has heard anything yet
	if G.checkpoint == 3: G.stats.erase("horn")
	if G.checkpoint == 3 and G.feeds.size() == 3 and not G.stats.get("refused", false): G.said.erase("lie")   # she has not got past it yet: it happens again
	built_easy = G.easy; hud = load("res://scripts/hud.gd").new(); add_child(hud); G.hud = hud
	var p = load("res://scripts/player.gd").new(); p.position = SPAWN[G.checkpoint]; if (G.easy or G.feeds.size() == 3 and G.checkpoint == 3) and G.safe_pos != null and G.safe_pos[0] == G.checkpoint and (START + ([Vector3(-4, .05, -19.3)] if not G.paged else [])).all(func(q): return q.distance_to(G.safe_pos[1]) > 9): p.position = G.safe_pos[1] + Vector3.UP * .1
	p.facing = PI; add_child(p); p.model.rotation.y = PI
	_cast()
	if G.checkpoint >= 1: for g in G.guards: if g.rank == "pier": g.position = Vector3(9, .05, 57); g.route = [{"p": Vector3(9, 0, 57), "w": 8.0, "f": 0.0}, {"p": Vector3(-7, 0, 57), "w": 8.0, "f": 0.0}]   # not breathing down your neck at the mark
	tcam = Camera3D.new(); tcam.fov = 50; tcam.far = 400; tcam.physics_interpolation_mode = 2; add_child(tcam)
	await get_tree().physics_frame; await get_tree().physics_frame
	for g in G.guards: if g.state == "patrol": g._go_route()
	_web_ready()
	for a in OS.get_cmdline_user_args(): if a.begins_with("--dev"): add_child(load("res://dev/dev.gd").new()); return
	if G.started:
		if G.get_meta("fresh", false): G.set_meta("fresh", false); _pose_title(0); open()
		else: begin()
	else: tcam.current = true; hud.title(); G.music("mus_title")

## the page keeps its loading screen up until the first real frames are out
func _web_ready():
	if not OS.has_feature("web"): return
	for i in 4: await get_tree().process_frame
	JavaScriptBridge.eval("window.readyEarly=1; window.gameReady&&gameReady()")
func guard(p: Vector3, f: float, route: Array, v: int, zone := "yard", st := "patrol", rank := ""):
	var g = load("res://scripts/guard.gd").new(); g.position = p; g.facing = f; g.voice = v; g.route = route; g.zone = zone; g.state = st; g.rank = rank; add_child(g); return g
func _cast():
	guard(Vector3(-7, .05, 51), 0, [{"p": Vector3(-7, 0, 56), "w": 6.0, "f": 0.0}, {"p": Vector3(9, 0, 56.5), "w": 5.0, "f": .3}, {"p": Vector3(2, 0, 50.5), "w": 3.0, "f": PI}, {"p": Vector3(-13, 0, 51), "w": 4.0, "f": 1.5}], 1, "yard", "patrol", "pier")
	guard(Vector3(0, .05, 13), 0, [{"p": Vector3(0, 0, 10.0), "w": 1.0, "f": PI, "act": "pass"}, {"p": Vector3(0, 0, G.d(10.5, 5)), "w": G.d(1.0, 6.0), "f": PI}, {"p": Vector3(0, 0, 12), "w": .5}, {"p": Vector3(0, 0, 28), "w": G.d(6.0, 4.0), "f": 0.0}, {"p": Vector3(0, 0, G.d(34, 41)), "w": G.d(6.0, 6.0), "f": G.d(0.0, PI / 2)}, {"p": Vector3(0.5, 0, 26), "w": .5}], 3, "yard", "patrol", "serg")
	if not G.easy: guard(Vector3(-16.5, .05, 33.5), 0, [{"p": Vector3(-23, 0, 33), "w": 3.0, "f": -1.5}, {"p": Vector3(-24, 0, 20), "w": 2.0, "f": -1.5}, {"p": Vector3(-17, 0, 11), "w": 4.0, "f": .7}, {"p": Vector3(-8, 0, 17), "w": 2.0, "f": 1.5}, {"p": Vector3(-9.5, 0, 25), "w": 3.0, "f": -1.5}, {"p": Vector3(-14, 0, 35), "w": 2.0}], 2)
	var h = guard(Vector3(15, .05, 37), 0, [{"p": Vector3(14, 0, 40), "w": 4.0, "f": 0.0}, {"p": Vector3(26, 0, 33), "w": 3.0, "f": PI}, {"p": Vector3(23, 0, 24), "w": 3.0, "f": -1.5}, {"p": Vector3(21, 0, G.d(22, 14)), "w": 4.0, "f": PI}, {"p": Vector3(15, 0, G.d(24, 18)), "w": 1.0}, {"p": Vector3(8, 0, 29), "w": 4.0, "f": -1.5}], 4); h.handler = true
	var d = load("res://scripts/dog.gd").new(); d.position = Vector3(16, .1, 38); d.handler = h; add_child(d)
	var a1 = guard(Vector3(-5.1, .05, -19.3), .65, [{"p": Vector3(-1.5, 0, -6), "w": 3.0, "f": PI}, {"p": Vector3(-1.5, 0, -18), "w": 4.0, "f": -1.5}, {"p": Vector3(-14, 0, -18.5), "w": 4.0, "f": 0.0}, {"p": Vector3(-14, 0, -5.6), "w": 3.0, "f": PI / 2}], 1, "inside")
	var a2 = guard(Vector3(-2.9, .05, -19.3), -.65, [{"p": Vector3(14.5, 0, -8), "w": G.d(9.0, 6.0), "f": 1.5}, {"p": Vector3(9, 0, -18.8), "w": 6.0, "f": PI}, {"p": Vector3(4.8, 0, -14.5), "w": 3.0, "f": -1.5}], 2, "inside")
	if G.checkpoint >= 2: _voss_out()
	_pair = [a1, a2]
	if G.checkpoint <= 2 and not G.paged: a1.post = true; a2.post = true; _gossip(a1, a2)
	guard(Vector3(16.8, .62, 2.35), PI, [], 3, "inside", "sleep", "sleeper")
	for c in [[Vector3(-17.6, 3.5, -5), .9, .75, .45], [Vector3(5.5, 3.5, -21.4), -.95, .55, .40]]: var k = load("res://scripts/cctv.gd").new(); k.position = c[0]; k.base = c[1]; k.sweep = c[2]; k.tilt = c[3]; add_child(k)
	var l = load("res://scripts/listener.gd").new(); l.position = Vector3(0, .1, -42); l.route = [Vector3(3, 0, -47), Vector3(-7, 0, -44), Vector3(-9, 0, -33), Vector3(-1.6, 0, -35.5), Vector3(0, 0, -29), Vector3(8, 0, -30), Vector3(5, 0, -39)]; add_child(l)

## Two men who should be on patrol, talking about their dreams. Listen, tape them, or walk round them.
func _gossip(a, b):
	var free := func(g): return is_instance_valid(g) and g.state == "patrol" and is_instance_valid(a) and is_instance_valid(b) and a.global_position.distance_to(b.global_position) < 3.0
	for g in [a, b]: g.home_f = g.facing; g.wait_t = 9999; g.look_dir = Vector3(sin(g.facing), 0, cos(g.facing)); g.chat_t = 9999
	while is_inside_tree() and not G.chatted and free.call(a) and free.call(b) and not (G.started and G.is_indoors(G.player.global_position) and G.player.global_position.z < 4 and G.player.global_position.distance_to(a.global_position) < 24): await get_tree().create_timer(.25).timeout; if not is_inside_tree(): return
	for i in 30: if G.radio_busy() and is_inside_tree(): await get_tree().create_timer(.2).timeout   # let Marlow finish first
	if not is_inside_tree(): return
	var talk := ["t7", "t8", "t1", "t2", "t3", "t4", "t5", "t6"]
	for i in talk.size():
		if G.chatted or not (free.call(a) and free.call(b)): break
		var L: float = G.speak(talk[i], [a, b][i % 2]); if G.started and G.player.global_position.distance_to(a.global_position) < 17: G.hush_radio(L + .5)
		await get_tree().create_timer(L + .45).timeout
		if not is_inside_tree(): return
		if i == talk.size() - 1: G.chatted = true
	if not is_instance_valid(a) or not is_instance_valid(b): return
	if G.level.real_play() and not G.paged: # the way out is behind them, and there they stay. Send them off, or deal with them.
		_routes = [a.route, b.route]
		for g in [a, b]: g.route = [{"p": g.home, "w": 9999.0, "f": g.home_f}]; g.ri = 0; g.chat_t = 9.0 + 9.0 * float(g == b)
		return
	for g in [a, b]: if free.call(g): g.wait_t = .1; g.chat_t = 20.0
## once you are in, the sergeant keeps to the yard: his door round is over
func _voss_out():
	for g in G.guards: if g.rank == "serg" and g.state in ["patrol", "drink", "curious", "search"]:
		g.route = [{"p": Vector3(0, 0, 28), "w": 6.0, "f": 0.0}, {"p": Vector3(0, 0, G.d(34, 41)), "w": 6.0, "f": 0.0}, {"p": Vector3(.5, 0, 24), "w": 2.0, "f": 0.0}]; g.ri = 0; g.stage = 0; g.wait_t = 0
		if not G.player or not G.player.is_inside_tree() or G.time - _t0 < 1.0: g.position = Vector3(0, .05, 28); g.home = g.position
		elif g.state == "patrol": g._go_route()
var _t0: float = G.time
var _pair := []; var _routes := []; var _paging := false
## the joke is on them, so the camera goes and looks at them
var _shot := false; var _told := false
func _watch(men: Array):
	var P = G.player; var mid: Vector3 = (men[0].global_position + men[1].global_position) / 2; _shot = true; hud.skip = false; P.lock = 99.0; P.story = true; var t := 0.0; var gone := 0.0
	await get_tree().create_timer(.45).timeout
	if not is_inside_tree(): return
	tcam.fov = 38; tcam.current = true; hud.cine = true
	while t < 14.0 and gone < 1.3 and not hud.skip and not P.dead and G.phase == "calm":
		tcam.global_position = mid + Vector3(1.15 - t * .05, 1.62, 3.9 - t * .06); tcam.look_at(mid + Vector3(.1 + gone * .9, 1.42, 0))
		await get_tree().process_frame
		if not is_inside_tree(): return
		t += get_process_delta_time(); if G.paged or _told: gone += get_process_delta_time()
	hud.skip = false; hud.cine = false; P.lock = 0; P.story = false; tcam.current = false; P.cam.current = true; _shot = false
## The switchboard. It speaks in the room beside the two men at the way out, and whose voice you send matters:
## the sergeant's order moves them both (his password only makes them stand up straight), two different voices draw them one after the other, the lullaby makes them run, their own chatter makes them stare at the wall, anyone else's draws one of them. A voice they have heard before brings one to you.
const DRAWS := {"clear": 0, "come": 0, "snore": 1, "whistle": 1}
func orders(k: String) -> bool: return k == "come" and G.tape_audio.get("come", "") == "s_order1"
func page():
	var k: String = G.cur_tape()
	if k == "": G.toast.emit("No tape to play. Hold R near a voice"); return
	if _paging: G.toast.emit("They are still listening to the last one"); return
	var men := _pair.filter(func(g): return is_instance_valid(g) and g.can_task() and (g.state in ["patrol", "curious"]) and not g.board); _paging = true; _told = false; G.chatted = true
	var heard: Dictionary = G.stats.get("board", {}); var alone: bool = men.size() == 1 and _pair.any(func(g): return is_instance_valid(g) and g not in men and g.board); var again: bool = heard.has(k) and not orders(k) and k != "hum"; heard[k] = true; G.stats["board"] = heard
	for g in men: g.board = true; g.wait_t = 9999; G.hush(g)
	var nd := Node3D.new(); nd.position = Vector3(15.4, 2.8, -4.8); G.level.add_child(nd); G.sfx("lever", G.level.BOARD + Vector3.UP, -4, 1.5); G.hush_radio(12.0); G._radio.stop(); hud.subs = [null, null]; hud.tipq.clear(); G.tips["board"] = true; G.play_tape(k, nd, null)
	var pl: Dictionary = G.stats.get("played", {}); pl[k] = pl.get(k, 0) + 1; G.stats["played"] = pl; var ok := func(g): return is_instance_valid(g) and g.state in ["patrol", "curious"]
	var show: bool = men.size() == 2 and men[0].global_position.distance_to(men[1].global_position) < 3.5 and not G.player.bot and G.phase == "calm"
	if show: _watch(men)
	elif men.size(): G.player.glance(men[0], 1.6)
	for g in men: g.look_dir = nd.global_position - g.global_position
	_startle(men, k)
	await get_tree().create_timer(minf(2.6, G.stream(G.tape_audio[k]).get_length()) + .35).timeout
	if not is_inside_tree(): return
	if again: await _onto_you(men, ok); return
	if alone and k != "chat" and k != "hum": # a second voice in an empty room is one too many
		var g = men[0]; await get_tree().create_timer(G.speak("i_two%d" % (_pair.find(g) + 1), g) + .1).timeout
		if not is_inside_tree(): return
		_paging = false; _told = true; G._air = G.time + .3
		if not ok.call(g): return
		g.send(G.level.COMMS + Vector3(1.4, 0, -1.2)); G.paged_kind = k
		for q in _pair: if is_instance_valid(q) and q.board and q.stage == 2: q.st = maxf(q.st, G.d(32.0, 20.0))
		G.toast.emit("BOTH OF THEM ARE LOOKING\nbut they will be back"); G.radio("m_board2", true, false, 6); return
	for i in men.size(): # one works out what he heard, the other draws the wrong conclusion
		var g = men[i]; if not ok.call(g): continue
		var n: int = _pair.find(g) + 1; var id := ("g%d_yessir" % n) if k == "come" and G.tape_audio[k] == "s_order1" else "i%d_%s" % [n, k]; g.pose.jolt(Vector3(-.05, .12, 0)); if men.size() == 2: var o = men[1 - i]; g.face_to(o, 3.6); o.face_to(g, 3.6); _nod(o)
		await get_tree().create_timer(G.speak(id, g) + .15).timeout
		if not is_inside_tree(): return
	men = men.filter(ok)
	if men.is_empty(): _paging = false; G._air = G.time + .3; G.toast.emit("Nobody is listening"); return
	if k == "chat": # their own voices: they go very quiet, and stare at the wall it came from
		G.quiet_t = G.time + G.d(17.0, 11.0); _told = true; _paging = false; G._air = G.time + .3; G.toast.emit("THEY HAVE GONE VERY QUIET\nand both are staring at the wall"); G.radio("m_quiet", true, false, 6)
		for g in men: g.board = false; g.state = "patrol"; g.aware = 0; g.soothed = G.d(17.0, 11.0); g.look_dir = Vector3(1, 0, -.25); g.wait_t = G.d(17.0, 11.0)
		return
	if k == "pass": # a password is not an order
		await get_tree().create_timer(G.speak("i_pass3", men[0]) + .1).timeout
		if not is_inside_tree(): return
		_paging = false; _told = true; G._air = G.time + .3; for g in men: g.board = false; g.look_dir = Vector3(sin(g.home_f), 0, cos(g.home_f)); g.wait_t = 9999
		G.toast.emit("THEY STOOD UP VERY STRAIGHT\nand stayed where they are"); G.radio("m_pass", true, false, 6); return
	if not orders(k) and k != "hum": # curious, but orders are orders: one goes, one stays
		var go = null; for g in men: if _pair.find(g) == DRAWS.get(k, 0) or men.size() == 1: go = g
		if go == null: go = men[0]
		var stay = null; for g in men: if g != go: stay = g
		if stay != null: await get_tree().create_timer(G.speak("i_stay" if _pair.find(stay) == 1 else "i_stay1", stay) + .1).timeout
		if not is_inside_tree(): return
		_paging = false; _told = true; G._air = G.time + .3
		if ok.call(go): go.send(G.level.COMMS)
		if stay != null: stay.board = false; stay.look_dir = Vector3(sin(stay.home_f), 0, cos(stay.home_f)); G.toast.emit("ONE WENT TO LOOK\nfor now"); G.radio("m_half", true, false, 6)
		else: G.toast.emit("HE WENT TO LOOK\nhe will be back")
		return
	for i in men.size():
		var g = men[i]; g.send((Vector3(-16.2, 0, -18.6) + Vector3(.0, 0, 1.7 * i)) if k == "hum" else G.level.COMMS + Vector3(1.4 * i, 0, -1.2 * i))
	G.paged_kind = k; _paging = false; _told = true
	G._air = G.time + .3
	G.paged = true; G.stats["paged"] = k; G.toast.emit("THEY RAN FROM A LULLABY\nboth of them" if k == "hum" else "ORDERS ARE ORDERS\nthey have both gone"); G.radio("m_board2", true, false, 8)
	for g in men: # and afterwards they keep to that side of the building
		var ix: int = _pair.find(g); g.post = false; g.ri = 0
		g.route = ([{"p": Vector3(14.5, 0, -8), "w": 9.0, "f": 1.5}, {"p": Vector3(9, 0, -18.8), "w": 6.0, "f": PI}] if ix == 1 else [{"p": Vector3(9, 0, -10), "w": 9.0, "f": 0.0}, {"p": Vector3(14.5, 0, -17), "w": 6.0, "f": 1.5}]) if G.easy else (_routes[ix] if _routes.size() > ix else g.route)
	await get_tree().create_timer(13.0).timeout
	if is_inside_tree() and not G.thirsty_up() and k != "hum" and men.size() == 2 and ok.call(men[1]) and men[1].board:
		await get_tree().create_timer(G.speak("i_none", men[1]) + .5).timeout
		if is_inside_tree() and ok.call(men[0]) and men[0].board: G.speak("i_none2", men[0])

## With the two men gone the way out ought to be clear. It is not: Pell has woken up thirsty, and there is no drinks machine in this building.
## Unless somebody brought one. A coin, a dart or a quiet arm will do too, and in the end he gives up by himself.
var _pell = null; var _pell_t := 0.0; var _pell_k := 0
func _thirsty(p: Vector3, dt: float):
	if G.checkpoint != 2 or G.stats.has("pell") or not G.level.real_play(): return
	if _pell == null:
		if _paging or G.phase != "calm" or p.z > 3.0 or p.z < -17.0 or _pair.is_empty() or G.time < G.quiet_t or not (G.paged or _pair.all(func(g): return not is_instance_valid(g) or g.state == "down" or g.board)): return
		for g in G.guards: if g.rank == "sleeper" and g.state == "sleep" and g.global_position.distance_to(p) > 7.0: _pell = g
		if _pell == null: return
		var at := Vector3(14.5, .1, -17.0); for q in [Vector3(6.5, .1, -19.0), Vector3(9.0, .1, -18.8)]: if q.distance_to(p) > 9.0 and (_shot or not G.player.ray(p + Vector3.UP * 1.3, q + Vector3.UP * 1.2).is_empty()): at = q; break
		_pell.wake(); _pell.rank = "thirst"; _pell.dazed = .1; _pell.global_position = at; _pell.reset_physics_interpolation(); _pell.home = Vector3(-4, .1, -19.0); _pell.home_f = .5; _pell.route = [{"p": Vector3(-4, 0, -19.0), "w": G.d(34.0, 46.0), "f": .5}, {"p": Vector3(9, 0, -18.8), "w": 3.0, "f": PI}, {"p": Vector3(14.5, 0, -17), "w": 30.0, "f": 1.5}]; _pell.ri = 0; _pell.drink_cd = 0; _pell.chat_t = 9999; _pell._go_route(); _pell_t = 0; _pell_k = 0; return
	if not is_instance_valid(_pell) or _pell.state == "down": G.stats["pell"] = true; return
	if _pell.rank == "fed": G.stats["pell"] = true; G._air = G.time + 3.0; return
	if _pell.rank == "thirst" and _pell.ri == 1: _pell.rank = "fed"; G.speak("n_give", _pell); G.toast.emit("HE GAVE UP\nthe way out is clear"); G.stats["pell"] = true; return
	if _pell.state == "drink" and _pell.stage == 1 and not _shot and G.player.disguised and not G.player.bot: _served(_pell)
	if _pell.state != "patrol" or _shot: return
	_pell_t += dt
	if _pell_k == 0 and _pell_t > .8 and G.speaking.is_empty(): _pell_k = 1; G.hush_radio(4.0); G.speak("n_wake", _pell); _pell_t = 1.0
	elif _pell_k == 1 and _pell_t > 4.2: _pell_k = 2; G.radio("m_pell", true, false, 6)
	elif _pell_k == 2 and _pell_t > 5.0 and _pell.wait_t > 0 and not G.radio_busy(): _pell_k = 3; G.speak("n_where", _pell); _pell_t = 6.0
	elif _pell_k == 3 and _pell_t > 14.0 and not G.radio_busy(): _pell_k = 4; G.speak("n_wait", _pell); _pell_t = 14.0
	elif _pell_k == 4 and _pell_t > 18.0: _pell_k = 5; G.radio("m_pell2", true, false, 6)

## what a voice from an empty room does to two men: a jump, a look at each other, and then whatever that voice deserves
func _startle(men: Array, k: String):
	await get_tree().create_timer(.35).timeout
	if not is_inside_tree(): return
	for g in men: if is_instance_valid(g) and g.state != "down": g.pose.jolt(Vector3(-.26 if k in ["pass", "come", "hum"] else -.16, .22 if g == men[0] else -.12, .06))
	await get_tree().create_timer(1.1).timeout
	if is_inside_tree() and men.size() == 2 and men.all(func(g): return is_instance_valid(g) and g.state != "down"):
		men[0].face_to(men[1], 1.2); await get_tree().create_timer(.35).timeout
		if is_inside_tree() and is_instance_valid(men[1]): men[1].face_to(men[0], .9); men[1].pose.jolt(Vector3(0, .12, .05))
func _nod(g):
	for i in 3:
		await get_tree().create_timer(.8 if i == 0 else .32).timeout
		if not is_inside_tree() or not is_instance_valid(g) or g.state == "down": return
		g.pose.jolt(Vector3(.11 if i % 2 == 0 else -.07, 0, 0))

## a man and his drinks machine
func _served(g):
	var P = G.player; _shot = true; hud.skip = false; P.lock = 99.0; P.story = true; var a: Vector3 = P.global_position; var f: Vector3 = P.fwd(); var r := f.cross(Vector3.UP); var at := Vector3.INF; var t := 0.0
	for q in [[2.5, 2.3], [-2.5, 2.3], [2.2, 1.5], [-2.2, 1.5]]:
		var w: Vector3 = a + r * q[0] + f * q[1] + Vector3.UP * 1.5
		if P.ray(a + f * .7 + Vector3.UP * 1.3, w).is_empty(): at = w; break
	if at != Vector3.INF:
		tcam.fov = 44; tcam.current = true; hud.cine = true
		while t < 9.5 and is_instance_valid(g) and g.state == "drink" and P.disguised and not hud.skip and not P.dead and G.phase == "calm":
			tcam.global_position = at - r * t * .03; tcam.look_at(a + f * .55 + Vector3.UP * 1.12)
			await get_tree().process_frame
			if not is_inside_tree(): return
			t += get_process_delta_time()
		tcam.current = false; P.cam.current = true
	hud.skip = false; hud.cine = false; P.lock = 0; P.story = false
	await get_tree().create_timer(1.0).timeout
	_shot = false

## the same tape twice: they are slow, not deaf
func _onto_you(men: Array, ok: Callable):
	men = men.filter(ok); if men.is_empty(): _paging = false; return
	var g = men[-1]; await get_tree().create_timer(G.speak("i_again" if _pair.find(g) == 1 else "i_again1", g) + .2).timeout
	if not is_inside_tree(): return
	_paging = false; _told = true; G._air = G.time + .3; for q in men: q.board = false; q.wait_t = 9999; q.look_dir = Vector3(sin(q.home_f), 0, cos(q.home_f))
	if ok.call(g): g.mark = "?"; g.mark_t = G.time; g.investigate(G.level.BOARD + Vector3(.4, 0, 1.2), false); G.toast.emit("THEY HAVE HEARD THAT ONE\none of them is coming to the switchboard")

## the title is a shot of the pier; starting the game is that same camera walking up behind her
func _pose_title(t: float):
	tcam.fov = 46; tcam.global_position = Vector3(-1.55 + sin(t * .7) * .12, 1.20 + sin(t * .5) * .05, 70.1 + sin(t * .31) * .15); tcam.look_at(Vector3(1.0 + sin(t * .4) * .10, 2.75, 40))
func open(): var x := tcam.global_transform; var f := tcam.fov; begin(); G.player.arrive(x, f, 3.4)
func begin():
	G.started = true; tcam.current = false; G.player.cam.current = true; G.player.yaw = 0; G.player.facing = PI; hud.start(); Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; hud.objective(obj(G.checkpoint)); hud.tip("move", "WASD to move, mouse to look. " + G.d("Follow the green dots on the map.", "The diamond on the map is your goal.") + " [H] lists every key.")
	if G.checkpoint > 0: G.grace = G.d(4.0 + mini(G.stats.get("rewinds", 0), 3), 3.0)
	if G.checkpoint == 0: G.radio("m_intro1")
	if G.checkpoint == 3 and G.feeds.size() == 3 and not G.said.has("lie") and G.level.real_play(): G.level.confront()

func _process(dt):
	if tcam.current and not G.started:
		orbit += dt; _pose_title(orbit)
	if not G.started or G.ending or not is_instance_valid(G.player) or G.player.dead: return
	var p: Vector3 = G.player.global_position; _tips(dt, G.player); _thirsty(p, dt)
	if G.checkpoint == 0 and not G.player.bot:
		if "clear" in G.tapes and not G.level.gate.open and p.z > 46.5: G.radio("m_give", true, false, 4)
		elif G.level.gate.open and G.guards.any(func(g): return g.soothed > 0): G.radio("m_self", true, false, 5)
		elif G.has_meta("pier_said") and G.time - G.get_meta("pier_said") > 2.0 and G.time - G.get_meta("pier_said") < 4 and G.tapes.is_empty() and G.guards.any(func(g): return g.rank == "pier" and g.can_task()): G.radio("m_take", true, false, 2)
	if G.checkpoint == 0 and p.z < 45: cp(1); _yard_t = G.time
	if G.checkpoint == 1 and not G.said.has("m_yard") and p.z < 45 and p.z > 29 and (G.said.has("m_boom") or G.player.bot or G.time - _yard_t > 14): G.radio("m_yard", true, false, 3)
	if G.checkpoint <= 1:
		if is_instance_valid(G.dog) and G.dog.global_position.distance_to(p) < 17 and not G.dog_friend and G.checkpoint == 1: G.radio("m_dog")
	if _pass_t < 0 and "pass" in G.tapes: _pass_t = G.time
	_summon(p)
	var at_door: bool = G.checkpoint == 1 and "pass" in G.tapes and G.level.voice_door.locked and p.distance_to(G.level.voice_door.p) < 6.5
	if at_door and not _at_door: G.tape_i = G.tapes.find("pass")   # the right tape is in the machine when you reach the door
	_at_door = at_door
	if G.checkpoint == 1 and "pass" in G.tapes and G.level.voice_door.locked and G.serg_up() and not G.door_clear() and p.z > 8 and _pass_t > 0 and G.time - _pass_t > 9.0 and G.time - _pass_t < 24.0: G.radio("m_send", true, false, 1)
	var hot: bool = G.phase == "alert" or G.guards.any(func(g): return g.state == "alert")   # no marking a tape in the middle of a chase
	if G.checkpoint < 2 and not hot and G.is_indoors(p) and p.y > -.4: cp(2); _voss_out(); G.tape_i = 0; G.radio("m_inside")
	if G.checkpoint == 2 and G.level.voice_door.locked and G.power and not G.said.has("m_detour"): G.radio("m_detour", true, false, 12)
	if G.checkpoint < 3 and not hot and p.z < -22.8 and p.z > -57 and absf(p.x) < 20: cp(3); G.radio("m_listener1", true, true)
	if G.checkpoint == 2 and G.pair_posted() and p.distance_to(G.level.BOARD) < 5.0: G.radio("m_board", true, false, 9)
	if G.checkpoint == 3 and G.horn_wanted() and p.distance_to(G.level.HORN) < 9.0 and G.said.has("pa1"): G.radio("m_horn", true, false, 6)
	if G.checkpoint == 3 and is_instance_valid(G.listener) and G.listener.state == "wander" and p.z < -28: G.radio("m_listener3")
	if G.checkpoint == 3 and G.feeds.size() == 2 and 2 not in G.feeds and G.stats.get("cdeaths", 0) >= 2 and p.x < -11: G.radio("m_wait", true, false, 4)
	if G.checkpoint < 4 and p.z < -56.5 and absf(p.x) < 6 and (G.feeds.size() == 3 or not G.level.real_play()) and not (is_instance_valid(G.listener) and (G.listener.state == "grab" or G.listener.state == "hunt" and G.listener._sure > 0 or G.time - G.listener._last_grab < (5.5 if G.stats.get("obeyed", false) else 3.0))): cp(4); G.radio("m_tower", true, true)
	if G.checkpoint == 4 and not choir_t and p.distance_to(Vector3(0, 0, -64)) < 5.4: choir_scene()

## how long this problem has been in front of you: hints wait their turn
var _seen := {}
func _stuck(key: String, secs: float) -> bool:
	if not _seen.has(key): _seen[key] = G.time
	return G.time - _seen[key] > secs or G.player.bot
## the sergeant does not keep you waiting: come near the door, or knock there, and he makes his round
var _sum := -99.0
func _summon(p: Vector3):
	if G.checkpoint != 1 or "pass" in G.tapes or p.z > 24 or p.distance_to(Vector3(0, 0, 10)) > 15 or G.time - _sum < 40 or G.radio_busy() or G.time < G._lesson or G.phase != "calm" or not G.level.real_play(): return
	for g in G.guards: if g.rank == "serg" and g.state == "patrol" and g.route.size() and g.route[g.ri].get("act", "") != "pass" and g.global_position.z > 13.5: _sum = G.time; g.ri = 0; g.stage = 0; g.wait_t = 0; g._go_route()
func obj(i: int) -> String:
	if i == 0 and is_instance_valid(G.level) and is_instance_valid(G.player) and not G.player.bot:
		if G.level.gate.open: return "Go through the gate, into the container yard"
		if "clear" in G.tapes: return "Play his voice at the gate  [V]"
		return "Steal the pier guard's voice  [HOLD R]" if G.guards.any(func(g): return g.rank == "pier" and g.state != "down") else "Crawl under the fence on the left  [X]"
	if i == 1 and G.easy and is_instance_valid(G.level) and is_instance_valid(G.player):
		var p: Vector3 = G.player.global_position
		if G.boxed(p): return "Follow the drain, then climb up into the stores"
		if p.y > 4 and absf(p.x) < 18.5 and p.z < 8.5: return "Drop through the skylight"
		if not G.level.voice_door.locked or not G.power: return "The front door is open. Go in"
		if not G.level.grille.on: return "Crawl through the air intake  [X]"
		if "pass" not in G.tapes and not G.serg_up(): return "The sergeant is out cold. Pry open the air intake, right of the door"
		if "pass" not in G.tapes and not _stuck("serg", 14.0): return "The front door only opens for Sergeant Voss's voice"
		return "Hide behind the barriers and record the sergeant at the door  [HOLD R]" if "pass" not in G.tapes else ("The way is clear. Play his tape at the front door  [V]" if G.door_clear() else ("The sergeant is standing in front of the door" if not _stuck("serg2", 12.0) else "Send the sergeant away: throw a coin past him [2], or wait"))
	if i == 3 and is_instance_valid(G.level) and not (G.player.bot and not G.level.real):
		if G.feeds.size() < 3:
			var nf: int = G.level.FEEDS.find(G.level.next_feed(G.player.global_position)); return "Cut the tower's power feeds  %d / 3" % G.feeds.size() + ("" if not G.easy and G.stats.get("cdeaths", 0) + G.stats.get("grabs", 0) == 0 else ["\nThis one is by the generator. Its noise covers you", ("\nThe Listener stands guard over the next one" if not _stuck("horn", 18.0) else "\nThe Listener stands guard over the next one. It goes to voices: try the yard speakers") if G.horn_wanted() else "\nThis one is behind the boat. Go while the Listener is busy" if is_instance_valid(G.listener) and G.listener.state == "lull" else ("\nThe next one is behind the boat" if G.tapes.size() else "\nThe Listener stands guard by the boat. Lure it off"), "\nThe last one is a hand crank. Slow, and it clanks"][nf])
		if is_instance_valid(G.listener) and G.listener._sure > 0: return "It heard you running"
		if is_instance_valid(G.listener) and G.listener.state == "grab": return "Hold on"
		return "It stands between you and the tower" if is_instance_valid(G.listener) and G.listener.state == "sentry" else "The tower is open. Go in"
	if i == 2 and is_instance_valid(G.level) and is_instance_valid(G.player) and G.level.real_play():
		if _paging: return "Listen to them"
		if is_instance_valid(_pell) and _pell.state == "alert": return "He has woken up properly\nGet out of his sight"
		if G.thirsty_up() and not G.pair_posted():
			if G.player.disguised: return "Stand still. He is thirsty"
			return "A sleepy man is standing in the way out\n" + ("You are carrying a vending machine  [4]" if _pell_k >= 4 else "He is looking for the drinks machine")
		if G.time < G.quiet_t: return "They are staring at the wall. Slip out behind them"
		if _pair.size() and not G.paged and _pair.any(func(g): return is_instance_valid(g) and g.board) and _pair.all(func(g): return not is_instance_valid(g) or g.board or g.state == "down"): return "The way out is clear. Go"
		if G.pair_posted():
			var a := "Two men stand in front of the way out\n" if _pair.all(func(g): return is_instance_valid(g) and g.can_task() and not g.board) else "One man left at the way out\n"
			if G.tapes.is_empty(): return a + "Record their chatter  [HOLD R], and use it at the switchboard"
			if not _stuck("board", G.d(50.0, 80.0)) and G.stats.get("board", {}).size() < 2: return a + ("The switchboard rings in the room beside them" if not G.stats.has("board") else "What else have you got on tape?")
			return a + ("They would leave for an order. Send the sergeant's from the switchboard  [Q] [E]" if G.tapes.any(orders) else ("Send a different voice while the first man is away  [Q] [E]" if _pair.any(func(g): return is_instance_valid(g) and g.board) and G.tapes.size() > 1 else "One voice draws one man. Send one, then quickly another  [Q] [E]" if G.tapes.any(func(t): return t not in ["pass", "chat"]) and G.tapes.size() > 1 else "Send them their own chatter from the switchboard  [Q] [E]" if "chat" in G.tapes else "Record their chatter  [HOLD R] and send it back to them, or throw a coin  [2]"))
		if G.paged or _pair.any(func(g): return is_instance_valid(g) and g.board): return "The way out is clear. Go"
	return OBJ[i]
var _tt := 0.0; var _yard_t := 0.0; var _pass_t := -1.0; var _at_door := false
## One hint at a time, when it matters, and never on top of somebody speaking
var _gap := 0.0
func _hush_tips() -> bool:
	if hud.tipq.size() or G.radio_busy(): _gap = G.time + (5.0 if hud.tipq.size() else 1.0)
	return G.time < _gap
func _tips(dt, P):
	_tt -= dt
	if _tt > 0 or choir_t: return
	_tt = .25; var p: Vector3 = P.global_position; var near = null; var nd := 99.0
	for g in G.guards: if g.state != "down" and g.state != "sleep": var q: float = g.global_position.distance_to(p); if q < nd: nd = q; near = g
	var o := obj(G.checkpoint)
	if o != hud.obj: hud.objective(o)
	if G.phase == "alert": hud.tip("alert", "Spotted! Break his line of sight, then hide: a locker [E], or crawl under a raised container [X].", func(): return G.phase == "alert", true)
	elif near != null and near.call_t > 0: hud.tip("call", "He's calling for help. Get out of his sight before the count ends, dart him, or take him down.", func(): return G.guards.any(func(g): return g.state == "alert" and g.call_t > 0), true)
	elif near != null and near.state == "curious" and not near.ordered and nd < 16: hud.tip("curious", "He noticed something. Leave the spot he's looking at and he'll give up.", func(): return G.guards.any(func(g): return g.state == "curious"))
	elif G.guards.any(func(g): return g.state == "down" and not g.stashed): hud.tip("body", "Guards wake up a friend they find. Drag him [E] to a locker or the water's edge and press [E] again.")
	elif near != null and nd < 7 and near.can_task() and not P.disguised and not near.ordered and near.fwd().dot((p - near.global_position).normalized()) < -.2 and G.checkpoint != 3 and P.ray(p + Vector3.UP * 1.2, near.global_position + Vector3.UP * 1.2).is_empty(): hud.tip("behind", "You're behind him. Get close and press [E], or hold right mouse to aim and hold him up.", func(): return is_instance_valid(near) and near.can_task() and near.global_position.distance_to(G.player.global_position) < 9)
	elif G.checkpoint <= 1 and "clear" in G.tapes and G.level.gate.open and not P.crouch and not P.prone: hud.tip("crouch", "[C] crouches: quieter and harder to see. The cones on the map shrink when you stay low and dark.", func(): return not G.player.crouch)
	elif G.checkpoint <= 2 and _hush_tips(): pass
	elif G.checkpoint == 1 and p.z < 43 and not G.tips.has("tools"): hud.tip("tools", "[1] Dart pistol: a head shot puts a guard to sleep for a minute. [2] A coin draws them away.")
	elif G.checkpoint == 1 and p.z < 24 and p.z > 9 and G.easy and not ("pass" in G.tapes and G.door_clear()) and G.level.voice_door.locked: hud.tip("other", "Waiting for the sergeant? [4] turns you into a vending machine. Nobody suspects one that stands still.", func(): return G.checkpoint == 1 and G.level.voice_door.locked)
	elif G.checkpoint == 2 and G.pair_posted() and G.tapes.size() > 1 and p.distance_to(G.level.BOARD) < 6: hud.tip("board", "[Q] changes the tape. It matters whose voice they hear, and nobody falls for the same one twice.", func(): return G.pair_posted())
	elif G.checkpoint == 2 and G.pair_posted() and not _pair.any(func(g): return is_instance_valid(g) and g.board) and p.z < -8 and _stuck("board", 25.0): hud.tip("server", "They stand between you and the door. A voice in the next room, a coin, or a dart will move them.", func(): return G.pair_posted())
	elif G.checkpoint == 3 and G.feeds.size() < 3 and G.stats.get("grabs", 0) > 0 and not G.tips.has("ears"): hud.tip("ears", "It felt you brush past. Keep an arm's length away, or stand still until it has gone." if G.stats.get("brushed", false) else "It is blind and hunts by sound. [C] Crouch, and it will not hear your steps.", func(): return G.checkpoint == 3, true)
	elif G.checkpoint == 3 and p.z > -30: hud.tip("listener", "It is blind. Crouch, and stop when it stops. Never run, and never let it touch you.", func(): return G.checkpoint == 3)
	elif G.checkpoint == 3 and G.feeds.is_empty() and G.level.next_feed(p).distance_to(p) < 16: hud.tip("feeds", "Beside the running generator nobody can hear you. Not even it.", func(): return G.checkpoint == 3 and G.feeds.is_empty())
	elif G.checkpoint == 3 and G.feeds.size() == 3 and G.stats.get("obeyed", false) and G.grab_grace > 0: hud.tip("lie", "Never run near the Listener. Whoever tells you to.", func(): return G.checkpoint == 3, true)
	elif G.checkpoint == 3 and 1 not in G.feeds and G.feeds.size() > 0 and p.z < -44 and p.x > 2 and is_instance_valid(G.listener) and G.listener.state != "lull": hud.tip("boat", "It wants to hear them all again. The yard speakers by the generator will do it, or a coin [2] thrown far from the boat.", func(): return G.checkpoint == 3 and 1 not in G.feeds)
	elif G.checkpoint == 3 and 2 not in G.feeds and G.feeds.size() > 0 and p.x < -12 and p.z < -34: hud.tip("crank", "Four seconds of clanking. Thunder hides it. Step away to stop, the crank keeps its place.", func(): return G.checkpoint == 3 and 2 not in G.feeds)
	elif G.checkpoint == 3 and G.feeds.size() > 0 and G.feeds.size() < 3 and _stuck("crane", 45.0) and not G.horn_wanted(): hud.tip("crane", "The lever by the generator drops the cargo. Lure the Listener under it with a coin [2].", func(): return G.checkpoint == 3)
func _way() -> String:
	var p: Vector3 = G.player.global_position
	if Vector2(p.x + 10, p.z + 13).length() < 3.5: return "roof"
	if p.x < -11 and p.z < 2.5 and p.z > -4: return "drain"
	if p.x > 11 and p.z > 5: return "intake"
	return "voice" if G.power else "dark"
func cp(i: int):
	if i > 1: hud.tipq.clear()
	G.checkpoint = i; G.safe_pos = null; if i == 2 and not G.stats.has("way"): G.stats["way"] = _way()
	Store.save_run(); hud.objective(obj(i)); G.toast.emit("TAPE MARKED  (checkpoint)")
	if i == 4: 
		if G.stats.alerts == 0: G.radio("m_ghost")

## The last room. Two shots for the lie, then the room is yours: walk round it, and answer with your hands.
var _feed: Array = []
func _say(id: String, cut := []) -> bool:
	G.radio(id, false); var L: float = G.lines[id].d + .5; var t := 0.0; var C := Vector3(0, 0, -64); hud.skip = false
	while t < L:
		await get_tree().process_frame
		if not is_inside_tree(): return false
		if hud.skip and t > .4: hud.skip = false; G._radio.stop(); break
		t += get_process_delta_time(); _glow(1.0)
		if cut.size(): var k := smoothstep(0, 1, t / L); tcam.global_position = C + cut[0].lerp(cut[2], k); tcam.look_at(C + cut[1])
	return is_inside_tree()
func _glow(k: float): G.level.glows.amber.emission_energy_multiplier = (1.5 + (3.5 if G._radio.playing else 1.0) * absf(sin(G.time * 7) * sin(G.time * 3.1))) * k; G.level.glows.slot.emission_energy_multiplier = (3 + 5 * absf(sin(G.time * 2))) * k
func choir_scene():
	choir_t = true; G.phase = "calm"; for g in G.guards: g.stand_down()
	if is_instance_valid(G.listener): G.listener.state = "lull"; G.listener.st = 9999
	var P = G.player; G.radio_check = null; hud.cine = true; P.recording = false; P.lock = 0
	if P.disguised: P.toggle_disguise()
	if P.crouch or P.prone: P.stance(false, false)
	P.lock = 9999; P.story = true; tcam.current = true; tcam.fov = 40; G._radio_q.clear(); G._radio.stop()
	var C := Vector3(0, 0, -64); P.global_position = C + Vector3(.5, .06, 3.6); P.velocity = Vector3.ZERO; P.facing = PI; P.model.rotation.y = PI; P.model.show(); P.yaw = 0; P.pitch = -.05; P.reset_physics_interpolation(); P.play("idle", .6, 0.0)   # upright and still, however you came in
	if not await _say("e1", [Vector3(-.5, 1.75, 5.1), Vector3(0, 1.85, 0), Vector3(-.75, 1.85, 4.2)]): return
	if not await _say("e2m", [Vector3(.95, 1.62, 2.45), Vector3(.42, 1.60, 3.6), Vector3(.80, 1.62, 2.75)]): return
	if not await _say("e2", [Vector3(-2.6, 2.4, 2.2), Vector3(0, 1.9, 0), Vector3(-1.8, 2.1, 1.7)]): return
	# yours again
	hud.cine = false; hud.story = true; var x := tcam.global_transform; tcam.current = false; P.cam.current = true; P.lock = 0; P.arrive(x, 40, 1.6); hud.objective("Listen")
	for id in ["e3", "r_ran" if G.stats.get("obeyed", false) else ("r_still" if G.stats.get("refused", false) else ""), "e4"]: if id != "" and not await _say(id): return
	var s: Dictionary = G.stats; var r := "r_hale" if G.logs.size() >= 3 else "r_vend" if s.vending > 60 else ("r_none" if s.kos == 0 else ("r_many" if s.kos >= 4 else ("r_dog" if G.dog_friend else "")))
	hud.objective("Behind Choir, the cable: pull it, and the voices stop\nBeside Choir, the microphone: speak, and set them free")
	var cab: Dictionary = G.level.add_inter(C + Vector3(0, .9, -4.0), 2.0, "Pull the cable", _pull); var mic: Dictionary = G.level.add_inter(C + Vector3(3.3, 1.0, 1.5), 1.8, "Give the voices back" if G.tapes.size() else "Speak", _mic); cab["tag"] = "CABLE"; cab["up"] = 1.75; mic["tag"] = "MICROPHONE"; _feed = [cab, mic]; _react = r; if r != "": G.radio(r, false)
	while is_inside_tree() and not G.ending: _glow(1.0 - .28 * _pulls); _near_answers(P, C); await get_tree().process_frame
var _pulls := 0; var _mics := 0
## she walks the last step herself; the camera comes round to see her face
func _near_answers(P, C: Vector3): # each answer explains itself when you come close
	if P.lock > 0 or G.radio_busy() and not (G._cur.begins_with("e_") or G._cur.begins_with("e4")) and G._cur != _react or G.radio_busy() and G._radio.get_playback_position() < 2.2: return
	if cable_far(P, C) < 2.6 and _pulls == 0: G.radio("e5a", true, true)
	elif P.global_position.distance_to(C + Vector3(3.3, 0, 1.5)) < 2.3 and _mics == 0: G.radio("e5b", true, true)
func cable_far(P, C: Vector3) -> float: return P.global_position.distance_to(C + Vector3(0, 0, -4.0))
## a mask lights up for every voice that comes home
func _mask(i: int):
	var o := OmniLight3D.new(); var a := .9 - i * .55; o.position = Vector3(sin(a) * 1.25, 1.3 + .55 * (i % 3), -64 + cos(a) * 1.25); o.omni_range = 1.5; o.light_color = Color(1, .78, .45); o.light_energy = 0; o.shadow_enabled = false; add_child(o); var t := o.create_tween(); t.tween_property(o, "light_energy", 5.0, .25); t.tween_property(o, "light_energy", 1.2, 1.4)
func _take_place(at: Vector3, look: Vector3, cam_yaw: float, tilt := -.04, far := 1.75) -> void:
	hud.subs = [null, null]; var P = G.player; P.lock = 9999; P.stage(cam_yaw, far, 46.0, tilt, .12); var a: Vector3 = P.global_position; var t := 0.0; var f := atan2(look.x - at.x, look.z - at.z)
	if _key == null: _key = OmniLight3D.new(); _key.omni_range = 2.6; _key.light_energy = 0; _key.light_color = Color(1, .80, .58); _key.shadow_enabled = false; add_child(_key)
	_key.global_position = at + Vector3(sin(cam_yaw), 0, cos(cam_yaw)) * .95 + Vector3.UP * 1.95
	while t < .55:
		await get_tree().process_frame
		if not is_inside_tree(): return
		t += get_process_delta_time(); var k := smoothstep(0, 1, t / .55); P.global_position = Vector3(lerpf(a.x, at.x, k), P.global_position.y, lerpf(a.z, at.z, k)); P.facing = lerp_angle(P.facing, f, k); P.model.rotation.y = P.facing; _key.light_energy = lerpf(_key.light_energy, _bright, k); P.play("walk" if k < .9 and a.distance_to(at) > .3 else "idle", .8, .2)
	P.play("idle", .6, .3)
func _let_go(): var P = G.player; P.yaw = P._tk_yaw; P.pitch = -.06; P.unstage(); P.pose.r_w = 0; P.pose.l_w = 0; P.pose.look_w = 0; P.lock = 0; if _key != null: _key.light_energy = 0
func _hands(r: Vector3, l: Vector3, w: float): var p = G.player.pose; p.r_target = r; p.l_target = l; p.r_w = w; p.l_w = w; p.grip_r = .95; p.grip_l = .95
var _react := ""; var _key: OmniLight3D; var _bright := 1.5; var _tug: Array = []
func _pull(it):
	var P = G.player; it.on = false; _feed[1].on = false; var C := Vector3(0, 0, -64); var back := .24 * _pulls; var z0 := -3.62 + back; G._radio_q.clear(); G._radio.stop(); hud.skip = false
	await _take_place(C + Vector3(.05, 0, z0), C + Vector3(.05, 0, -5), 2.0, -.30, 2.0)
	if not is_inside_tree(): return
	if _tug.is_empty():
		for i in 10: var ts := MeshInstance3D.new(); var bm := CylinderMesh.new(); bm.top_radius = .026; bm.bottom_radius = .026; bm.height = 1; ts.mesh = bm; ts.material_override = Mats.plain(Color(.26, .13, .03), .7); add_child(ts); _tug.append(ts)
	_pulls += 1; var t := 0.0; var hit := false
	while t < 1.15:   # take hold, lean, and heave
		await get_tree().process_frame
		if not is_inside_tree(): return
		t += get_process_delta_time(); var g := clampf(t / .35, 0, 1); var hv := smoothstep(.5, .85, t); var z := z0 + .24 * hv; P.global_position.z = C.z + z; var hd := C + Vector3(.05, 1.02 + .06 * hv, z - .40); _hands(hd + Vector3(.07, .02, -.07), hd + Vector3(-.07, -.02, .07), g); P.pose.lean = -.10 * clampf((t - .3) / .2, 0, 1) - .16 * hv
		var root := C + Vector3(.05, .98, -4.42); _rope(root, hd, .16 * (1.0 - hv) + .03, .5 + .3 * hv)
		if t > .72 and not hit:
			hit = true; P.shake = .35; P.pose.jolt(Vector3(-.2, 0, 0)); G.sfx("struggle", P.global_position, -8, .8); G.sfx("lever", it.pos, 3, .7); G.sfx("powerdown", null, -8, 1.3 - .15 * _pulls); Pad.rumble(.6, .8, .3); G.level.spark(root, Vector3(0, 0, 1))
			var fx: Array = G.level.fixtures; if _pulls - 1 < fx.size(): fx[_pulls - 1].hide()
			G._music.choir_low.pitch_scale = 1.0 - .11 * _pulls
	if _pulls >= 3: _end(0); return
	G._radio_q.clear(); G._radio.stop(); if not await _say(["c1", "c2"][_pulls - 1]): return
	_let_go(); _feed[1].on = _mics == 0 or G.tapes.is_empty() or _mics == 1
	it.text = ["Keep pulling", "Tear it out"][_pulls - 1]; it.on = not G.ending
## the cable sags between the box and her hands, goes taut as she leans, and trails off behind them
func _rope(a: Vector3, b: Vector3, sag: float, tail: float):
	var q := []; for i in 7: var k := i / 6.0; q.append(a.lerp(b, k) + Vector3(sin(k * PI * 2.0) * sag * .35, -sin(k * PI) * sag, 0))
	for i in range(1, 5): var k := i / 4.0; q.append(b + Vector3(-.10 * sin(k * 3.0), -(.95 * k * k), tail * .55 * k))
	for i in 10: var v: Vector3 = q[i + 1] - q[i]; _tug[i].global_transform = Transform3D(Basis.looking_at(v.normalized(), Vector3.RIGHT if absf(v.normalized().y) > .95 else Vector3.UP) * Basis.from_scale(Vector3(1, 1, v.length() + .02)) * Basis(Vector3.RIGHT, PI / 2), q[i] + v / 2)
func _mic(it):
	var P = G.player; it.on = false; _feed[0].on = false; G._radio_q.clear(); G._radio.stop(); _mics += 1; hud.skip = false; var mp := Vector3(3.26, 1.50, -62.58)
	_bright = .5; await _take_place(Vector3(2.72, 0, -62.55), mp, .62, -.02, 1.9); _bright = 1.5
	if not is_inside_tree(): return
	var hold := create_tween(); hold.tween_method(func(k: float): _hands(mp + Vector3(-.05, -.22, .04), P.bone_pos("Chest") + Vector3(.12, .02, .16), k); P.pose.look = mp; P.pose.look_w = k * .8; P.pose.lean = .07 * k, 0.0, 1.0, .5)
	if _mics == 1 and G.tapes.size():
		_feed[0].on = false; if not await _say("f1"): return
		var mi := 0
		for k in G.tapes: # every voice you stole tonight, given back
			_mask(mi); mi += 1; G.sfx("tape_on", it.pos, 2); G.sfx(G.tape_audio[k], null, -3); hud.objective("Giving back:  " + G.tape_name(k)); P.shake = .06; G.level.glows.amber.emission_energy_multiplier = 9
			await get_tree().create_timer(minf(1.7, G.stream(G.tape_audio[k]).get_length())).timeout
			if not is_inside_tree(): return
		hud.objective("One place left"); if not await _say("f2"): return
		_let_go(); it.text = "Speak"; it.on = true; _feed[0].on = _pulls < 3; return
	_feed[0].on = false; hud.objective(""); await get_tree().create_timer(.6).timeout
	if not is_inside_tree(): return
	_mask(5); _mask(6); G.level.glows.slot.emission_energy_multiplier = 22   # the twelfth place
	if not await _say("wren"): return
	await get_tree().create_timer(.7).timeout
	if is_inside_tree(): _end(1)

## the last broadcast reaches the men on the ground: the pier, the server hall, the front door
func _singers() -> Array:
	var up := func(g): return is_instance_valid(g) and g.state not in ["down", "sleep"]
	var put := func(g, p: Vector3, f: float, id: String):
		g.stand_down(); g.route = []; g.home = p; g.home_f = f; g.global_position = p; g.velocity = Vector3.ZERO; g.reset_physics_interpolation(); g.facing = f; g.model.rotation.y = f; g.dazed = 9999.0; g.aware = 0; G.sfx(id, null, -9); G.sfx("tape_on", null, -4)
	var out := []; var pier = null; var serg = null
	for g in G.guards:
		if up.call(g) and g.rank == "pier": pier = g
		if up.call(g) and g.rank == "serg": serg = g
	if pier != null: out.append({"at": Vector3(1.1, 1.35, 55.6), "look": Vector3(.35, 1.75, 52.0), "set": func(): put.call(pier, Vector3(-.2, .05, 52.4), .25, "g1_clear")})
	var two := _pair.filter(up)
	if two.size(): out.append({"at": Vector3(-3.6, 1.62, -15.6), "look": Vector3(-4, 1.42, -19.3), "set": func(): for g in two: var i: int = _pair.find(g); put.call(g, Vector3([-4.8, -3.2][i], .05, -19.3), [.35, -.35][i], ["t1", "t2"][i])})
	if serg != null: out.append({"at": Vector3(1.5, 1.45, 15.2), "look": Vector3(.1, 1.7, 11.6), "set": func(): put.call(serg, Vector3(-.1, .05, 11.8), .3, "s_pass")})
	return out
func _end(which: int):
	G.ending = true; G.hold_music = true; G.stats["ending"] = which; hud.cine = true; hud.story = false; hud.mode = "end"; G.player.lock = 9999; tcam.current = true; tcam.fov = 40; G._radio_q.clear(); G._radio.stop(); var C := Vector3(0, 0, -64)
	if which == 0:
		G.radio("e_sil1", false); var t := 0.0; var L: float = G.lines["e_sil1"].d + .5
		while t < L:
			await get_tree().process_frame
			if not is_inside_tree(): return
			t += get_process_delta_time(); var k := t / L; G.level.glows.amber.emission_energy_multiplier = 3 * (1 - k); G.level.glows.slot.emission_energy_multiplier = 6 * (1 - k); G._music.choir_low.pitch_scale = maxf(.3, 1 - k * .7)
			for i in G.level.fixtures.size(): G.level.fixtures[i].visible = k < (i + 1) / 5.5
			for i in G.level.room.size(): G.level.room[i].visible = k < (i + 1) / 4.5
			tcam.global_position = C + Vector3(1.4 + k, 1.6, 4.6 + k * 1.0); tcam.look_at(C + Vector3(0, 1.6, 0))
		G.music(""); G._music.choir_low.pitch_scale = 1.0; G.sfx("powerdown", null, 0); for q in [G.weather._out, G.weather._in, G.weather._wind]: q.stop()   # the storm stops too
		hud.fade_to = 1.0; await get_tree().create_timer(3).timeout
	else:
		G.radio("e_free1", false); G.music("choir_full")
		for g in G.guards: if g.state != "down" and g.state != "sleep": g.dazed = 9999
		G.radio("e_free2", false); var t := 0.0; var L: float = G.lines["e_free1"].d + G.lines["e_free2"].d + 5
		for l in G.lights: if l.on: l.node.light_color = Color(1, .72, .4)
		var sung: float = G.lines["e_free1"].d + G.lines["e_free2"].d + 1.0; var si := 0
		var shots := _singers(); var sh := -1
		while t < L:
			await get_tree().process_frame
			if not is_inside_tree(): return
			t += get_process_delta_time()
			var on := int((t - 1.2) / 3.3) if t > 1.2 else -1
			if on >= 0 and on < shots.size(): # the ones whose voices you took, hearing themselves
				var q: Dictionary = shots[on]
				if on != sh:
					sh = on; q.set.call()
				var u := fposmod(t - 1.2, 3.3) / 3.3; tcam.fov = 38; tcam.global_position = q.at.lerp(q.at + (q.look - q.at) * .10, u); tcam.look_at(q.look); G.level.beacon.rotation.y += get_process_delta_time() * .6; continue
			if t > sung and G.tapes.size() and si < 6: sung += .8; var kd: String = G.tapes[si % G.tapes.size()]; G.sfx(G.tape_audio[kd], null, -13, [.75, 1.0, 1.335, 1.5, .89, 1.0][si]); si += 1   # your voices, in the chord
			var k := smoothstep(0, 1, t / L); G.level.glows.amber.emission_energy_multiplier = 7 + 3 * sin(G.time * 5); G.level.beacon.rotation.y += get_process_delta_time() * 1.6 * k
			var a := .35 + t * .06; tcam.global_position = Vector3(sin(a) * (30 + 26 * k), 9 + 20 * k, -64 + cos(a) * (30 + 26 * k)); tcam.look_at(Vector3(0, 13 + 6 * k, -64)); tcam.fov = 55
	if is_inside_tree(): hud.results()
