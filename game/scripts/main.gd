extends Node3D
## Director: spawns the cast, runs the intro, objectives, the twist and both endings.
const SPAWN := [Vector3(0, .1, 66), Vector3(0, .1, 47.5), Vector3(9.2, .1, 3.8), Vector3(-4, .1, -24.5), Vector3(0, .1, -56)]
const START := [Vector3(-7, .05, 51), Vector3(0, .05, 13), Vector3(15, .05, 37), Vector3(2, .05, -6), Vector3(0, .1, -42)]
const OBJ := ["Get off the pier and into the container yard", "Get inside the Signals Block", "Cross the server hall to the courtyard", "Reach the lighthouse. Be quiet.", "Find Choir"]
var hud; var orbit := 0.0; var tcam: Camera3D; var choir_t := false; var opts: Array = []
func _enter_tree(): G.reset_world()
func _ready():
	add_child(load("res://scripts/level.gd").new()); add_child(load("res://scripts/weather.gd").new())
	hud = load("res://scripts/hud.gd").new(); add_child(hud); G.hud = hud
	var p = load("res://scripts/player.gd").new(); p.position = SPAWN[G.checkpoint]; if G.easy and G.safe_pos != null and G.safe_pos[0] == G.checkpoint and START.all(func(q): return q.distance_to(G.safe_pos[1]) > 9): p.position = G.safe_pos[1] + Vector3.UP * .1
	p.facing = PI; add_child(p); p.model.rotation.y = PI
	_cast()
	tcam = Camera3D.new(); tcam.fov = 50; tcam.far = 400; tcam.physics_interpolation_mode = 2; add_child(tcam)
	await get_tree().physics_frame; await get_tree().physics_frame
	for g in G.guards: if g.state == "patrol": g._go_route()
	_web_ready()
	for a in OS.get_cmdline_user_args(): if a.begins_with("--dev"): add_child(load("res://dev/dev.gd").new()); return
	if G.started: begin()
	else: tcam.current = true; hud.title(); G.music("mus_calm")

## the page keeps its loading screen up until the first real frames are out
func _web_ready():
	if not OS.has_feature("web"): return
	for i in 4: await get_tree().process_frame
	JavaScriptBridge.eval("window.readyEarly=1; window.gameReady&&gameReady()")
func guard(p: Vector3, f: float, route: Array, v: int, zone := "yard", st := "patrol", rank := ""):
	var g = load("res://scripts/guard.gd").new(); g.position = p; g.facing = f; g.voice = v; g.route = route; g.zone = zone; g.state = st; g.rank = rank; add_child(g); return g
func _cast():
	guard(Vector3(-7, .05, 51), 0, [{"p": Vector3(-7, 0, 56), "w": 6.0, "f": 0.0}, {"p": Vector3(9, 0, 56.5), "w": 5.0, "f": .3}, {"p": Vector3(2, 0, 50.5), "w": 3.0, "f": PI}, {"p": Vector3(-13, 0, 51), "w": 4.0, "f": 1.5}], 1)
	guard(Vector3(0, .05, 13), 0, [{"p": Vector3(0, 0, 10.0), "w": 1.0, "f": PI, "act": "pass"}, {"p": Vector3(0, 0, G.d(10.5, 5)), "w": G.d(1.0, 6.0), "f": PI}, {"p": Vector3(0, 0, 12), "w": .5}, {"p": Vector3(0, 0, 28), "w": G.d(12.0, 4.0), "f": 0.0}, {"p": Vector3(0, 0, G.d(34, 41)), "w": G.d(12.0, 6.0), "f": G.d(0.0, PI / 2)}, {"p": Vector3(0.5, 0, 26), "w": .5}], 3, "yard", "patrol", "serg")
	if not G.easy: guard(Vector3(-16.5, .05, 33.5), 0, [{"p": Vector3(-23, 0, 33), "w": 3.0, "f": -1.5}, {"p": Vector3(-24, 0, 20), "w": 2.0, "f": -1.5}, {"p": Vector3(-17, 0, 11), "w": 4.0, "f": .7}, {"p": Vector3(-8, 0, 17), "w": 2.0, "f": 1.5}, {"p": Vector3(-9.5, 0, 25), "w": 3.0, "f": -1.5}, {"p": Vector3(-14, 0, 35), "w": 2.0}], 2)
	var h = guard(Vector3(15, .05, 37), 0, [{"p": Vector3(14, 0, 40), "w": 4.0, "f": 0.0}, {"p": Vector3(26, 0, 33), "w": 3.0, "f": PI}, {"p": Vector3(23, 0, 24), "w": 3.0, "f": -1.5}, {"p": Vector3(21, 0, G.d(22, 14)), "w": 4.0, "f": PI}, {"p": Vector3(15, 0, G.d(24, 18)), "w": 1.0}, {"p": Vector3(8, 0, 29), "w": 4.0, "f": -1.5}], 4); h.handler = true
	var d = load("res://scripts/dog.gd").new(); d.position = Vector3(16, .1, 38); d.handler = h; add_child(d)
	guard(Vector3(2, .05, -6), 0, [{"p": Vector3(-1.5, 0, -6), "w": 3.0, "f": PI}, {"p": Vector3(-1.5, 0, -18), "w": 4.0, "f": -1.5}, {"p": Vector3(-14, 0, -18.5), "w": 4.0, "f": 0.0}, {"p": Vector3(-14, 0, -5.6), "w": 3.0, "f": PI / 2}], 1, "inside")
	if not G.easy: guard(Vector3(10, .05, -12), 0, [{"p": Vector3(14.5, 0, -8), "w": 6.0, "f": 1.5}, {"p": Vector3(9, 0, -18.8), "w": 6.0, "f": PI}, {"p": Vector3(4.8, 0, -14.5), "w": 3.0, "f": -1.5}], 2, "inside")
	guard(Vector3(16.8, .62, 2.35), PI, [], 3, "inside", "sleep")
	for c in [[Vector3(-17.6, 3.5, -5), .9, .75, .45], [Vector3(5.5, 3.5, -21.4), -.95, .55, .40]]: var k = load("res://scripts/cctv.gd").new(); k.position = c[0]; k.base = c[1]; k.sweep = c[2]; k.tilt = c[3]; add_child(k)
	var l = load("res://scripts/listener.gd").new(); l.position = Vector3(0, .1, -42); l.route = [Vector3(3, 0, -47), Vector3(-7, 0, -44), Vector3(-9, 0, -33), Vector3(-1.6, 0, -35.5), Vector3(0, 0, -29), Vector3(8, 0, -30), Vector3(5, 0, -39)]; add_child(l)

func begin():
	G.started = true; tcam.current = false; G.player.cam.current = true; G.player.yaw = 0; G.player.facing = PI; hud.start(); G.music("mus_calm"); Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; hud.objective(obj(G.checkpoint)); hud.tip("move", "WASD to move, mouse to look. " + G.d("Follow the green dots on the map.", "The diamond on the map is your goal.") + " [H] lists every key.")
	if G.checkpoint > 0: G.grace = 4.0
	if G.checkpoint == 0: G.radio("m_intro1"); G.radio("m_intro2"); G.radio("m_intro3")

func _process(dt):
	if tcam.current and not G.ending:
		orbit += dt * .05; var a := .55 + sin(orbit) * .35; tcam.global_position = Vector3(sin(a) * 40, 9 + sin(orbit * .7) * 2, 24 + cos(a) * 44); tcam.look_at(Vector3(0, 8.5, -30))
	if not G.started or G.ending or not is_instance_valid(G.player) or G.player.dead: return
	var p: Vector3 = G.player.global_position; _tips(dt, G.player)
	if G.checkpoint == 0 and p.z < 45: cp(1); G.radio("m_yard"); G.radio("m_parrot")
	if G.checkpoint <= 1:
		if p.distance_to(Vector3(0, 0, 8)) < 13: G.radio("m_door")
		if is_instance_valid(G.dog) and G.dog.global_position.distance_to(p) < 17 and not G.dog_friend and G.checkpoint == 1: G.radio("m_dog")
	if G.checkpoint < 2 and G.is_indoors(p) and p.y > -.4: cp(2); G.radio("m_inside")
	if G.checkpoint < 3 and p.z < -21 and p.z > -57 and absf(p.x) < 20: cp(3); G.radio("m_listener1", true, true); G.radio("m_listener2")
	if G.checkpoint == 3 and is_instance_valid(G.listener) and G.listener.state == "wander" and p.z < -28: G.radio("m_listener3")
	if G.checkpoint < 4 and p.z < -56.5: cp(4); G.radio("m_tower", true, true)
	if G.checkpoint == 4 and not choir_t and p.distance_to(Vector3(0, 0, -64)) < 5.4: choir_scene()
	if G.checkpoint == 4 and G.phase == "calm" and not choir_t: G.music("choir_low")

func obj(i: int) -> String:
	if i == 1 and G.easy and is_instance_valid(G.level) and is_instance_valid(G.player):
		var p: Vector3 = G.player.global_position
		if G.boxed(p): return "Follow the drain, then climb up into the stores"
		if p.y > 4 and absf(p.x) < 18.5 and p.z < 8.5: return "Drop through the skylight"
		if not G.level.voice_door.locked or not G.power: return "The front door is open. Go in"
		if not G.level.grille.on: return "Crawl through the air intake  [X]"
		if "pass" not in G.tapes and not G.serg_up(): return "The sergeant is out cold. Pry open the air intake, right of the door"
		return "Hide behind the barriers and record the sergeant at the door  [hold R]" if "pass" not in G.tapes else ("The way is clear. Play his tape at the front door  [V]" if G.door_clear() else "Stay hidden until he walks away")
	return OBJ[i]
var _tt := 0.0
## One hint at a time, when it matters
func _tips(dt, P):
	_tt -= dt
	if _tt > 0: return
	_tt = .25; var p: Vector3 = P.global_position; var near = null; var nd := 99.0
	for g in G.guards: if g.state != "down" and g.state != "sleep": var q: float = g.global_position.distance_to(p); if q < nd: nd = q; near = g
	var o := obj(G.checkpoint)
	if o != hud.obj: hud.objective(o)
	if G.phase == "alert": hud.tip("alert", "Spotted! Break his line of sight, then hide: a locker [E], or crawl under a raised container [X].", func(): return G.phase == "alert", true)
	elif near != null and near.call_t > 0: hud.tip("call", "He's calling for help. Get out of his sight before the count ends, dart him, or take him down.", func(): return G.guards.any(func(g): return g.state == "alert" and g.call_t > 0), true)
	elif near != null and near.state == "curious" and nd < 16: hud.tip("curious", "He noticed something. Leave the spot he's looking at and he'll give up.", func(): return G.guards.any(func(g): return g.state == "curious"))
	elif G.guards.any(func(g): return g.state == "down" and not g.stashed): hud.tip("body", "Guards wake up a friend they find. Drag him [E] to a locker or the water's edge and press [E] again.")
	elif near != null and nd < 7 and near.can_task() and near.fwd().dot((p - near.global_position).normalized()) < -.2: hud.tip("behind", "You're behind him. Get close and press [E], or hold right mouse to aim and hold him up.", func(): return is_instance_valid(near) and near.can_task() and near.global_position.distance_to(G.player.global_position) < 9)
	elif G.checkpoint == 0 and p.z < 64 and nd < 20: hud.tip("crouch", "[C] crouches: quieter and harder to see. The cones on the map shrink when you stay low and dark.")
	elif G.checkpoint == 1 and p.z < 43 and not G.tips.has("tools"): hud.tip("tools", "[1] Dart pistol: a head shot drops a guard at once. [2] A coin draws them away.")
	elif G.checkpoint == 1 and p.z < 34 and not G.tips.has("map"): hud.tip("map", "On the map, blue squares are lockers to hide in and teal outlines are gaps you can crawl under [X].")
	elif G.checkpoint == 1 and p.z < 24 and G.easy: hud.tip("other", "Waiting for the sergeant? [4] turns you into a vending machine. Nobody suspects one that stands still.", func(): return G.checkpoint == 1)
	elif G.checkpoint == 2: hud.tip("server", "Doors open by themselves. Wait for the camera's green cone to swing away.", func(): return G.checkpoint == 2)
	elif G.checkpoint == 3 and p.z > -30: hud.tip("listener", "It is blind. Crouch, keep to the boards, and stop when it stops. Never run.", func(): return G.checkpoint == 3)
	elif G.checkpoint == 3: hud.tip("crane", "The lever by the generator drops the cargo. Lure the Listener under it with a coin [2].", func(): return G.checkpoint == 3)
func cp(i: int):
	G.checkpoint = i; G.safe_pos = null; hud.objective(obj(i)); G.toast.emit("TAPE MARKED  (checkpoint)")
	if i == 4: 
		if G.stats.alerts == 0: G.radio("m_ghost")

func choir_scene():
	choir_t = true; G.phase = "calm"; for g in G.guards: g.stand_down()
	if is_instance_valid(G.listener): G.listener.state = "lull"; G.listener.st = 9999
	G.radio_check = null; hud.cine = true; G.player.lock = 9999; G.music("choir_low"); G.player.recording = false
	if G.player.crouch: G.player.toggle_crouch()
	if G.player.disguised: G.player.lock = 0; G.player.toggle_disguise(); G.player.lock = 9999
	tcam.current = true; tcam.fov = 40; G._radio_q.clear(); G._radio.stop()
	var C := Vector3(0, 0, -64); G.player.global_position = C + Vector3(.5, .06, 3.4); G.player.facing = PI; G.player.model.rotation.y = PI; G.player.model.show()
	var shots := [["e1", Vector3(1.6, 1.6, 6.2), Vector3(0, 1.75, 0), Vector3(1.0, 1.7, 4.6)], ["e2", Vector3(-2.6, 2.4, 2.2), Vector3(0, 1.9, 0), Vector3(-1.8, 2.1, 1.7)], ["e3", Vector3(.3, 1.15, 1.9), Vector3(0, 1.07, 0), Vector3(.1, 1.1, 1.15)], ["e4", Vector3(-.55, 1.75, 1.7), Vector3(.5, 1.68, 3.4), Vector3(-.1, 1.72, 2.3)], ["e5", Vector3(2.8, 1.2, 4.6), Vector3(0, 1.8, 0), Vector3(2.2, 1.5, 4.2)]]
	for s in shots:
		G.radio(s[0], false); var L: float = G.lines[s[0]].d + .9; var t := 0.0
		while t < L:
			await get_tree().process_frame
			if not is_inside_tree(): return
			if Input.is_action_just_pressed("ui_accept") and t > .6: G._radio.stop(); break
			t += get_process_delta_time(); var k := smoothstep(0, 1, t / L); tcam.global_position = C + s[1].lerp(s[3], k); tcam.look_at(C + s[2]); G.level.glows.amber.emission_energy_multiplier = 1.5 + 3.5 * absf(sin(G.time * 7) * sin(G.time * 3.1)); G.level.glows.slot.emission_energy_multiplier = 3 + 5 * absf(sin(G.time * 2))
	hud.choice("PULL THE CABLE", "let it be quiet", "OPEN THE LINE", "let it sing", _end)

func _end(which: int):
	G.ending = true; G.stats["ending"] = which; G.sfx("lever", null, 0); var C := Vector3(0, 0, -64)
	if which == 0:
		G.radio("e_sil1", false); var t := 0.0; var L: float = G.lines["e_sil1"].d + .5
		while t < L:
			await get_tree().process_frame
			if not is_inside_tree(): return
			t += get_process_delta_time(); var k := t / L; G.level.glows.amber.emission_energy_multiplier = 3 * (1 - k); G.level.glows.slot.emission_energy_multiplier = 6 * (1 - k); G._music.choir_low.pitch_scale = maxf(.3, 1 - k * .7)
			for i in G.level.fixtures.size(): G.level.fixtures[i].visible = k < (i + 1) / 5.5
			tcam.global_position = C + Vector3(1.4 + k, 1.6, 4.6 + k * 1.0); tcam.look_at(C + Vector3(0, 1.6, 0))
		G.music(""); G._music.choir_low.pitch_scale = 1.0; G.sfx("powerdown", null, 0); await get_tree().create_timer(3).timeout
	else:
		G.radio("e_free1", false); G.music("choir_full")
		for g in G.guards: if g.state != "down" and g.state != "sleep": g.dazed = 9999
		G.radio("e_free2", false); var t := 0.0; var L: float = G.lines["e_free1"].d + G.lines["e_free2"].d + 5
		for l in G.lights: if l.on: l.node.light_color = Color(1, .72, .4)
		while t < L:
			await get_tree().process_frame
			if not is_inside_tree(): return
			t += get_process_delta_time(); var k := smoothstep(0, 1, t / L); G.level.glows.amber.emission_energy_multiplier = 7 + 3 * sin(G.time * 5); G.level.beacon.rotation.y += get_process_delta_time() * 1.6 * k
			tcam.global_position = Vector3(sin(t * .13) * (16 + 26 * k), 4 + 26 * k, -64 + cos(t * .13) * (16 + 26 * k)); tcam.look_at(Vector3(0, 6 + 14 * k, -64)); tcam.fov = 55
	if is_inside_tree(): hud.results()
