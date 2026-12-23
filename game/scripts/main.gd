extends Node3D
## Director: spawns the cast, runs the intro, objectives, the twist and both endings.
const SPAWN := [Vector3(0, .1, 66), Vector3(0, .1, 47.5), Vector3(9.2, .1, 3.8), Vector3(-4, .1, -24.5), Vector3(0, .1, -56)]
const START := [Vector3(-7, .05, 51), Vector3(0, .05, 13), Vector3(15, .05, 37), Vector3(2, .05, -6), Vector3(0, .1, -42)]
const OBJ := ["Get off the pier and into the container yard", "Get inside the Signals Block", "Cross the server hall to the courtyard", "Reach the lighthouse. Be quiet.", "Go in and find Choir"]
var hud; var built_easy := true; var orbit := 0.0; var tcam: Camera3D; var choir_t := false; var opts: Array = []
func _enter_tree(): G.reset_world()
func _ready():
	add_child(load("res://scripts/level.gd").new()); add_child(load("res://scripts/weather.gd").new())
	built_easy = G.easy; hud = load("res://scripts/hud.gd").new(); add_child(hud); G.hud = hud
	var p = load("res://scripts/player.gd").new(); p.position = SPAWN[G.checkpoint]; if G.easy and G.safe_pos != null and G.safe_pos[0] == G.checkpoint and START.all(func(q): return q.distance_to(G.safe_pos[1]) > 9): p.position = G.safe_pos[1] + Vector3.UP * .1
	p.facing = PI; add_child(p); p.model.rotation.y = PI
	_cast()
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
	var a1 = guard(Vector3(-1.5, .05, -17.6), .65 if not G.chatted else 0.0, [{"p": Vector3(-1.5, 0, -6), "w": 3.0, "f": PI}, {"p": Vector3(-1.5, 0, -18), "w": 4.0, "f": -1.5}, {"p": Vector3(-14, 0, -18.5), "w": 4.0, "f": 0.0}, {"p": Vector3(-14, 0, -5.6), "w": 3.0, "f": PI / 2}], 1, "inside")
	var a2 = guard(Vector3(.5, .05, -17.6), -.65, [{"p": Vector3(14.5, 0, -8), "w": G.d(9.0, 6.0), "f": 1.5}, {"p": Vector3(9, 0, -18.8), "w": 6.0, "f": PI}, {"p": Vector3(4.8, 0, -14.5), "w": 3.0, "f": -1.5}], 2, "inside")
	if G.checkpoint <= 2 and not G.chatted: _gossip(a1, a2)
	guard(Vector3(16.8, .62, 2.35), PI, [], 3, "inside", "sleep")
	for c in [[Vector3(-17.6, 3.5, -5), .9, .75, .45], [Vector3(5.5, 3.5, -21.4), -.95, .55, .40]]: var k = load("res://scripts/cctv.gd").new(); k.position = c[0]; k.base = c[1]; k.sweep = c[2]; k.tilt = c[3]; add_child(k)
	var l = load("res://scripts/listener.gd").new(); l.position = Vector3(0, .1, -42); l.route = [Vector3(3, 0, -47), Vector3(-7, 0, -44), Vector3(-9, 0, -33), Vector3(-1.6, 0, -35.5), Vector3(0, 0, -29), Vector3(8, 0, -30), Vector3(5, 0, -39)]; add_child(l)

## Two men who should be on patrol, talking about their dreams. Listen, tape them, or walk round them.
func _gossip(a, b):
	var free := func(g): return is_instance_valid(g) and g.state == "patrol" and is_instance_valid(a) and is_instance_valid(b) and a.global_position.distance_to(b.global_position) < 3.0
	for g in [a, b]: g.home_f = g.facing; g.wait_t = 9999; g.look_dir = Vector3(sin(g.facing), 0, cos(g.facing)); g.chat_t = 9999
	while is_inside_tree() and free.call(a) and free.call(b) and not (G.started and G.is_indoors(G.player.global_position) and G.player.global_position.z < -1 and G.player.global_position.distance_to(a.global_position) < 17): await get_tree().create_timer(.25).timeout; if not is_inside_tree(): return
	for i in 30: if G.radio_busy() and is_inside_tree(): await get_tree().create_timer(.2).timeout   # let Marlow finish first
	if not is_inside_tree(): return
	for i in 6:
		if not (free.call(a) and free.call(b)): break
		var L: float = G.speak("t%d" % (i + 1), [a, b][i % 2]); if G.started and G.player.global_position.distance_to(a.global_position) < 17: G.hush_radio(L + .5)
		await get_tree().create_timer(L + .45).timeout
		if not is_inside_tree(): return
		if i == 5: G.chatted = true
	for g in [a, b]: if free.call(g): g.wait_t = .1; g.chat_t = 20.0

## the title is a shot of the pier; starting the game is that same camera walking up behind her
func _pose_title(t: float):
	tcam.fov = 46; tcam.global_position = Vector3(-1.55 + sin(t * .7) * .12, 1.20 + sin(t * .5) * .05, 70.1 + sin(t * .31) * .15); tcam.look_at(Vector3(1.0 + sin(t * .4) * .10, 2.75, 40))
func open(): var x := tcam.global_transform; var f := tcam.fov; begin(); G.player.arrive(x, f, 3.4)
func begin():
	G.started = true; tcam.current = false; G.player.cam.current = true; G.player.yaw = 0; G.player.facing = PI; hud.start(); Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; hud.objective(obj(G.checkpoint)); hud.tip("move", "WASD to move, mouse to look. " + G.d("Follow the green dots on the map.", "The diamond on the map is your goal.") + " [H] lists every key.")
	if G.checkpoint > 0: G.grace = 4.0 + 1.5 * mini(G.stats.get("rewinds", 0), 4)
	if G.checkpoint == 0: G.radio("m_intro1")

func _process(dt):
	if tcam.current and not G.started:
		orbit += dt; _pose_title(orbit)
	if not G.started or G.ending or not is_instance_valid(G.player) or G.player.dead: return
	var p: Vector3 = G.player.global_position; _tips(dt, G.player)
	if G.checkpoint == 0 and not G.player.bot:
		if "clear" in G.tapes and not G.level.gate.open and p.z > 46.5: G.radio("m_give", true, false, 4)
		elif G.level.gate.open and G.guards.any(func(g): return g.soothed > 0): G.radio("m_self", true, false, 5)
		elif G.has_meta("pier_said") and G.time - G.get_meta("pier_said") > 2.0 and G.time - G.get_meta("pier_said") < 4 and G.tapes.is_empty(): G.radio("m_take", true, false, 2)
	if G.checkpoint == 0 and p.z < 45: cp(1); _yard_t = G.time
	if G.checkpoint == 1 and not G.said.has("m_yard") and p.z < 45 and p.z > 29 and (G.said.has("m_boom") or G.player.bot or G.time - _yard_t > 14): G.radio("m_yard", true, false, 3)
	if G.checkpoint <= 1:
		if is_instance_valid(G.dog) and G.dog.global_position.distance_to(p) < 17 and not G.dog_friend and G.checkpoint == 1: G.radio("m_dog")
	if _pass_t < 0 and "pass" in G.tapes: _pass_t = G.time
	var at_door: bool = G.checkpoint == 1 and "pass" in G.tapes and G.level.voice_door.locked and p.distance_to(G.level.voice_door.p) < 6.5
	if at_door and not _at_door: G.tape_i = G.tapes.find("pass")   # the right tape is in the machine when you reach the door
	_at_door = at_door
	if G.checkpoint == 1 and "pass" in G.tapes and G.level.voice_door.locked and G.serg_up() and not G.door_clear() and p.z > 8 and _pass_t > 0 and G.time - _pass_t < 8.0: G.radio("m_send", true, false, 1)
	if G.checkpoint < 2 and G.is_indoors(p) and p.y > -.4: cp(2); G.radio("m_inside")
	if G.checkpoint == 2 and G.level.voice_door.locked and G.power and not G.said.has("m_detour"): G.radio("m_detour", true, false, 12)
	if G.checkpoint < 3 and p.z < -21 and p.z > -57 and absf(p.x) < 20: cp(3); G.radio("m_listener1", true, true)
	if G.checkpoint == 3 and is_instance_valid(G.listener) and G.listener.state == "wander" and p.z < -28: G.radio("m_listener3")
	if G.checkpoint == 3 and G.feeds.size() == 2 and 2 not in G.feeds and G.stats.get("cdeaths", 0) >= 2 and p.x < -11: G.radio("m_wait", true, false, 4)
	if G.checkpoint < 4 and p.z < -56.5 and not (is_instance_valid(G.listener) and (G.listener.state == "grab" or G.listener.state == "hunt" and G.listener._sure > 0 or G.time - G.listener._last_grab < (5.5 if G.stats.get("obeyed", false) else 3.0))): cp(4); G.radio("m_tower", true, true)
	if G.checkpoint == 4 and not choir_t and p.distance_to(Vector3(0, 0, -64)) < 5.4: choir_scene()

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
		return "Hide behind the barriers and record the sergeant at the door  [HOLD R]" if "pass" not in G.tapes else ("The way is clear. Play his tape at the front door  [V]" if G.door_clear() else "Send the sergeant away: throw a coin past him [2], or wait")
	if i == 3 and is_instance_valid(G.level) and not (G.player.bot and not G.level.real):
		if G.feeds.size() < 3:
			var nf: int = G.level.FEEDS.find(G.level.next_feed(G.player.global_position)); return "Cut the tower's power feeds  %d / 3" % G.feeds.size() + ["\nThis one is by the generator. Its noise covers you", "\nThe Listener stands guard by the boat. Lure it off", "\nThe last one is a hand crank. Slow, and it clanks"][nf]
		return "It stands between you and the tower" if is_instance_valid(G.listener) and G.listener.state == "sentry" else "The tower is open. Go in"
	return OBJ[i]
var _tt := 0.0; var _yard_t := 0.0; var _pass_t := -1.0; var _at_door := false
## One hint at a time, when it matters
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
	elif near != null and nd < 7 and near.can_task() and not near.ordered and near.fwd().dot((p - near.global_position).normalized()) < -.2: hud.tip("behind", "You're behind him. Get close and press [E], or hold right mouse to aim and hold him up.", func(): return is_instance_valid(near) and near.can_task() and near.global_position.distance_to(G.player.global_position) < 9)
	elif G.checkpoint == 0 and p.z < 64 and nd < 18: hud.tip("crouch", "[C] crouches: quieter and harder to see. The cones on the map shrink when you stay low and dark.")
	elif G.checkpoint == 1 and p.z < 43 and not G.tips.has("tools"): hud.tip("tools", "[1] Dart pistol: a head shot drops a guard at once. [2] A coin draws them away.")
	elif G.checkpoint == 1 and p.z < 34 and not G.tips.has("map"): hud.tip("map", "On the map, blue squares are lockers to hide in and teal outlines are gaps you can crawl under [X].")
	elif G.checkpoint == 1 and p.z < 24 and G.easy: hud.tip("other", "Waiting for the sergeant? [4] turns you into a vending machine. Nobody suspects one that stands still.", func(): return G.checkpoint == 1)
	elif G.checkpoint == 2: hud.tip("order", "You have the sergeant's order. Throw Parrot [3] into a far corner and play it [V]: the men in here will run to it.", func(): return G.checkpoint == 2) if G.tape_audio.get("come", "") == "s_order1" else hud.tip("pair", "Two men, and Dr. Hale's last tape on the desk behind them. Any stolen voice played far from here will move them.", func(): return G.checkpoint == 2) if p.z < -7 and p.x < 6 and "log3" not in G.logs and G.tapes.size() else hud.tip("server", "Doors open by themselves. Wait for the camera's green cone to swing away.", func(): return G.checkpoint == 2)
	elif G.checkpoint == 3 and G.feeds.size() < 3 and G.stats.get("grabs", 0) > 0 and not G.tips.has("ears"): hud.tip("ears", "It is blind and hunts by sound. [C] Crouch, and it will not hear your steps.", func(): return G.checkpoint == 3 and not G.player.crouch, true)
	elif G.checkpoint == 3 and p.z > -30: hud.tip("listener", "It is blind. Crouch, keep to the boards, and stop when it stops. Never run.", func(): return G.checkpoint == 3)
	elif G.checkpoint == 3 and G.feeds.is_empty() and G.level.next_feed(p).distance_to(p) < 16: hud.tip("feeds", "Beside the running generator nobody can hear you. Not even it.", func(): return G.checkpoint == 3)
	elif G.checkpoint == 3 and G.feeds.size() == 3 and G.stats.get("obeyed", false) and G.grab_grace > 0: hud.tip("lie", "Never run near the Listener. Whoever tells you to.", func(): return G.checkpoint == 3, true)
	elif G.checkpoint == 3 and 1 not in G.feeds and G.feeds.size() > 0 and p.z < -44 and p.x > 2: hud.tip("boat", "Throw a coin [2] far from the boat, or play its own lullaby back to it. Then go round.", func(): return G.checkpoint == 3 and 1 not in G.feeds)
	elif G.checkpoint == 3 and 2 not in G.feeds and G.feeds.size() > 0 and p.x < -12 and p.z < -34: hud.tip("crank", "Four seconds of clanking. Thunder hides it. Step away to stop, the crank keeps its place.", func(): return G.checkpoint == 3 and 2 not in G.feeds)
	elif G.checkpoint == 3 and G.feeds.size() > 0 and G.feeds.size() < 3: hud.tip("crane", "The lever by the generator drops the cargo. Lure the Listener under it with a coin [2].", func(): return G.checkpoint == 3)
func _way() -> String:
	var p: Vector3 = G.player.global_position
	if Vector2(p.x + 10, p.z + 13).length() < 3.5: return "roof"
	if p.x < -11 and p.z < 2.5 and p.z > -4: return "drain"
	if p.x > 11 and p.z > 5: return "intake"
	return "voice" if G.power else "dark"
func cp(i: int):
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
	var C := Vector3(0, 0, -64); P.global_position = C + Vector3(.5, .06, 3.6); P.velocity = Vector3.ZERO; P.facing = PI; P.model.rotation.y = PI; P.model.show(); P.yaw = 0; P.pitch = -.05; P.reset_physics_interpolation()
	if not await _say("e1", [Vector3(-.5, 1.75, 5.1), Vector3(0, 1.85, 0), Vector3(-.75, 1.85, 4.2)]): return
	if not await _say("e2m", [Vector3(.95, 1.62, 2.45), Vector3(.42, 1.60, 3.6), Vector3(.80, 1.62, 2.75)]): return
	if not await _say("e2", [Vector3(-2.6, 2.4, 2.2), Vector3(0, 1.9, 0), Vector3(-1.8, 2.1, 1.7)]): return
	# yours again
	hud.cine = false; hud.story = true; var x := tcam.global_transform; tcam.current = false; P.cam.current = true; P.lock = 0; P.arrive(x, 40, 1.6); hud.objective("Listen")
	for id in ["e3", "e4"]: if not await _say(id): return
	var s: Dictionary = G.stats; var r := "r_hale" if G.logs.size() >= 3 else "r_vend" if s.vending > 60 else ("r_none" if s.kos == 0 else ("r_many" if s.kos >= 4 else ("r_dog" if G.dog_friend else "")))
	hud.objective("Behind Choir, the cable: pull it, and the voices stop\nBeside Choir, the microphone: speak, and set them free")
	var cab: Dictionary = G.level.add_inter(C + Vector3(0, .9, -4.0), 2.0, "Pull the cable", _pull); var mic: Dictionary = G.level.add_inter(C + Vector3(3.3, 1.0, 1.5), 1.8, "Give the voices back" if G.tapes.size() else "Speak", _mic); cab["tag"] = "CABLE"; mic["tag"] = "MICROPHONE"; _feed = [cab, mic]; _react = r; if r != "": G.radio(r, false)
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
		t += get_process_delta_time(); var k := smoothstep(0, 1, t / .55); P.global_position = Vector3(lerpf(a.x, at.x, k), P.global_position.y, lerpf(a.z, at.z, k)); P.facing = lerp_angle(P.facing, f, k); P.model.rotation.y = P.facing; _key.light_energy = maxf(_key.light_energy, 1.5 * k); P.play("walk" if k < .9 and a.distance_to(at) > .3 else "idle", .8, .2)
	P.play("idle", .6, .3)
func _let_go(): var P = G.player; P.unstage(); P.pose.r_w = 0; P.pose.l_w = 0; P.pose.look_w = 0; P.lock = 0; if _key != null: _key.light_energy = 0
func _hands(r: Vector3, l: Vector3, w: float): var p = G.player.pose; p.r_target = r; p.l_target = l; p.r_w = w; p.l_w = w; p.grip_r = .95; p.grip_l = .95
var _react := ""; var _key: OmniLight3D; var _tug: MeshInstance3D
func _pull(it):
	var P = G.player; it.on = false; _feed[1].on = false; var C := Vector3(0, 0, -64); var back := .24 * _pulls; var z0 := -3.62 + back; G._radio_q.clear(); G._radio.stop(); hud.skip = false
	await _take_place(C + Vector3(.05, 0, z0), C + Vector3(.05, 0, -5), 2.0, -.30, 2.0)
	if not is_inside_tree(): return
	if _tug == null: _tug = MeshInstance3D.new(); var bm := CylinderMesh.new(); bm.top_radius = .024; bm.bottom_radius = .024; bm.height = 1; _tug.mesh = bm; _tug.material_override = Mats.plain(Color(.26, .13, .03), .7); add_child(_tug)
	_pulls += 1; var t := 0.0; var hit := false
	while t < 1.15:   # take hold, lean, and heave
		await get_tree().process_frame
		if not is_inside_tree(): return
		t += get_process_delta_time(); var g := clampf(t / .35, 0, 1); var hv := smoothstep(.5, .85, t); var z := z0 + .24 * hv; P.global_position.z = C.z + z; var hd := C + Vector3(.05, 1.02 + .06 * hv, z - .40); _hands(hd + Vector3(.07, .02, -.07), hd + Vector3(-.07, -.02, .07), g); P.pose.lean = -.10 * clampf((t - .3) / .2, 0, 1) - .16 * hv
		var root := C + Vector3(.05, .98, -4.42); var v := hd - root; _tug.global_transform = Transform3D(Basis.looking_at(v.normalized()) * Basis.from_scale(Vector3(1, 1, v.length() + .1)) * Basis(Vector3.RIGHT, PI / 2), root + v / 2); _tug.visible = true
		if t > .72 and not hit:
			hit = true; P.shake = .35; P.pose.jolt(Vector3(-.2, 0, 0)); G.sfx("struggle", P.global_position, -8, .8); G.sfx("lever", it.pos, 3, .7); G.sfx("powerdown", null, -8, 1.3 - .15 * _pulls); Pad.rumble(.6, .8, .3); G.level.spark(root, Vector3(0, 0, 1))
			var fx: Array = G.level.fixtures; if _pulls - 1 < fx.size(): fx[_pulls - 1].hide()
			G._music.choir_low.pitch_scale = 1.0 - .11 * _pulls
	if _pulls >= 3: _end(0); return
	G._radio_q.clear(); G._radio.stop(); if not await _say(["c1", "c2"][_pulls - 1]): return
	_let_go(); _feed[1].on = _mics == 0 or G.tapes.is_empty() or _mics == 1
	it.text = ["Keep pulling", "Tear it out"][_pulls - 1]; it.on = not G.ending
func _mic(it):
	var P = G.player; it.on = false; _feed[0].on = false; G._radio_q.clear(); G._radio.stop(); _mics += 1; hud.skip = false; var mp := Vector3(3.26, 1.50, -62.58)
	await _take_place(Vector3(2.72, 0, -62.55), mp, .62, -.02, 1.9)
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
		while t < L:
			await get_tree().process_frame
			if not is_inside_tree(): return
			t += get_process_delta_time()
			if t > sung and G.tapes.size() and si < 6: sung += .8; var kd: String = G.tapes[si % G.tapes.size()]; G.sfx(G.tape_audio[kd], null, -13, [.75, 1.0, 1.335, 1.5, .89, 1.0][si]); si += 1   # your voices, in the chord
			var k := smoothstep(0, 1, t / L); G.level.glows.amber.emission_energy_multiplier = 7 + 3 * sin(G.time * 5); G.level.beacon.rotation.y += get_process_delta_time() * 1.6 * k
			tcam.global_position = Vector3(sin(t * .13) * (16 + 26 * k), 4 + 26 * k, -64 + cos(t * .13) * (16 + 26 * k)); tcam.look_at(Vector3(0, 6 + 14 * k, -64)); tcam.fov = 55
	if is_inside_tree(): hud.results()
