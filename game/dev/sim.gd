extends Node
## Gameplay simulation: --dev sim <group>. Runs headless and accelerated.
var ok_n := 0; var bad := 0; var M; var P
func check(n: String, c: bool, extra = ""):
	if c: ok_n += 1
	else: bad += 1
	print("  %s %s %s" % ["PASS" if c else "FAIL", n, str(extra)])
func wait(t: float): await get_tree().create_timer(t, true, true).timeout
func until(f: Callable, t: float) -> bool:
	for k in int(t * 60):
		if f.call(): return true
		await get_tree().physics_frame
	return f.call()
func start(keep := true):
	M = get_tree().current_scene; P = G.player; M.begin(); G._radio_q.clear(); P.bot = true
	if not keep: solo([])
func solo(keep: Array):
	for i in range(G.guards.size() - 1, -1, -1):
		if i in keep: continue
		var g = G.guards[i]; G.guards.remove_at(i); g.queue_free()
	if "dog" not in keep and is_instance_valid(G.dog): G.dog.queue_free(); G.dog = null
	if "listener" not in keep and is_instance_valid(G.listener): G.listener.queue_free(); G.listener = null
func path(a: Vector3, b: Vector3) -> PackedVector3Array: return NavigationServer3D.map_get_path(P.get_world_3d().navigation_map, a, b, true)
func reach(a: Vector3, b: Vector3) -> bool:
	var p := path(a, b); return p.size() > 0 and Vector2(p[-1].x - b.x, p[-1].z - b.z).length() < 1.0
func step_to(q: Vector3, tol := .35, t := 12.0) -> bool:
	var r := await until(func():
		var v: Vector3 = q - P.global_position; v.y = 0; P.bot_dir = v.normalized() if v.length() > tol else Vector3.ZERO; return v.length() <= tol, t)
	P.bot_dir = Vector3.ZERO; return r
func walk(q: Vector3, tol := .5) -> bool:
	for tries in 3:
		for w in path(P.global_position, q):
			if not await step_to(w, .4, 10): break
		if Vector2(P.global_position.x - q.x, P.global_position.z - q.z).length() < tol + .6: return true
	print("    stuck at ", P.global_position, " wanting ", q); return false
func climb(d: Vector3) -> bool:
	P.bot_dir = Vector3.ZERO; await wait(.4); P.facing = atan2(d.x, d.z); var y: float = P.global_position.y; P.jump(); var m: bool = P.mantling; await until(func(): return not P.mantling, 2); await wait(.2); print("    climb ", m, " ", snappedf(y, .01), " -> ", P.global_position.snapped(Vector3.ONE * .01)); return m
func tp(p: Vector3): P.global_position = p; P.velocity = Vector3.ZERO; P.reset_physics_interpolation(); await wait(.15)
func run(group: String):
	Engine.time_scale = 5; Engine.max_physics_steps_per_frame = 40; await wait(.5)
	if group.begins_with("pt_"): # playtest scripts: dev/pt/<name>.gd, extends res://dev/sim.gd, entry point play()
		Engine.time_scale = 4; Engine.physics_ticks_per_second = 240; var q = load("res://dev/pt/%s.gd" % group.substr(3)).new(); add_child(q); await q.play(); print("PLAYTEST DONE"); return
	await call("g_" + group); print("SIM %s: %d passed, %d failed" % [group, ok_n, bad])

func g_nav():
	start(); G.started = false
	for i in G.guards.size():
		var g = G.guards[i]
		for k in g.route.size(): check("guard %d leg %d" % [i, k], reach(g.route[k].p, g.route[(k + 1) % g.route.size()].p), "" )
	for k in G.listener.route.size(): check("listener leg %d" % k, reach(G.listener.route[k], G.listener.route[(k + 1) % G.listener.route.size()]))
	check("breaker reachable", reach(Vector3(0, 0, 30), G.level.breaker_pos))
	check("pier to choir", reach(Vector3(0, 0, 66), Vector3(0, 0, -60)))
	var visited := {}; var stuck := {}; var t0: float = G.time
	while G.time < t0 + 170:
		await get_tree().physics_frame
		for i in G.guards.size():
			var g = G.guards[i]
			if g._stuck > 2.4: stuck["%d@%s->%s" % [i, g.global_position.snapped(Vector3.ONE * .1), g.tgt]] = 1
			if g.route.size() and g.wait_t > 0: visited["%d/%d" % [i, g.ri]] = 1
	for i in G.guards.size():
		var g = G.guards[i]
		if g.route.size(): check("guard %d completes its patrol" % i, range(g.route.size()).all(func(k): return visited.has("%d/%d" % [i, k]) or g.route[k].get("w", 1.0) < .1), visited.keys().filter(func(k): return k.begins_with(str(i))))
	check("no stuck guards", stuck.is_empty(), stuck.keys().slice(0, 6))

func g_detect():
	start(); solo([1, 2]); var g = G.guards[0]; var g2 = G.guards[1]; g2.global_position = Vector3(-24, .1, 12); g.route = []; g.global_position = Vector3(0, .1, 27); g.home = g.global_position; g.home_f = 0.0; g.facing = 0.0; g.goto(g.home)
	await tp(Vector3(0, .1, 5)); G.checkpoint = 2; await wait(1); await tp(Vector3(1.0, .1, 41)); check("unseen far in dark", g.state == "patrol", [g.aware, P.exposure])
	P.global_position = Vector3(0, .1, 34); var t: float = G.time; var a := await until(func(): return G.phase == "alert", 8); check("spotted in the open -> alert", a, snappedf(G.time - t, .01))
	var h := await until(func(): return P.hp < 100, 8); check("guards shoot", h, P.hp)
	P.hp = 1000; G.level.lockers[0].body = null; await tp(Vector3(-25.0, .1, 8)); P.hp = 100; P._find_target(); check("locker prompt", P.prompt.contains("Hide"), P.prompt); P.interact(); check("hidden", P.hidden != null)
	check("alert decays to search", await until(func(): return G.phase == "search", 25)); check("search ends", await until(func(): return G.phase == "calm", 60), P.hp); check("guards back on patrol", await until(func(): return G.guards.all(func(x): return x.state in ["patrol", "drink"]), 25), G.guards.map(func(x): return x.state))
	print("    before stepping out: ", G.phase, G.guards.map(func(x): return [x.state, x.global_position])); g2.global_position = Vector3(20, .1, 20); P.interact(); check("stepped out", P.hidden == null)
	# disguise
	g.global_position = Vector3(20, .1, 14); await wait(.3); G.phase = "calm"; for x in G.guards: x.state = "patrol"; x.aware = 0; x.wait_t = 5
	await tp(Vector3(-1.0, .1, 33)); g.global_position = Vector3(-24, .1, 20); P.toggle_disguise(); await wait(.6); P.seen_deploy = 0; g.global_position = Vector3(0, .1, 27); g.facing = 0; g.goto(g.home); g.drink_cd = 99; g.aware = 0; print("    phase before disguise test ", G.phase, " ", g.state); await wait(5); check("disguise fools guard", P.disguised and G.phase == "calm" and g.aware < .3, [g.aware, g.state])
	P.toggle_disguise(); await wait(.5); G.phase = "calm"
	await tp(Vector3(0, .1, 20)); P.hurt(500, Vector3.ZERO); check("death", P.dead); G.set_meta("after_death", true); await wait(12); check("rewind reloads scene", false, "still in old scene")

func g_after():
	start(); check("rewind reloads scene", true); check("checkpoint respawn", G.checkpoint == 2 and G.player.global_position.distance_to(M.SPAWN[2]) < 1.5, [G.checkpoint, G.player.global_position]); check("tapes kept / alive", not P.dead and G.stats.rewinds >= 1, G.stats)

func g_tools():
	start(); solo([1, 2, 3, 6, "dog"]); var serg = G.guards[0]; var w = G.guards[1]; var h = G.guards[2]; var sl = G.guards[3]
	# record the sergeant's passphrase while disguised, then open the door with it
	await tp(Vector3(3.2, .1, 11.5)); P.toggle_disguise(); await wait(.5); P.bot_rec = true; var r := await until(func(): return "pass" in G.tapes, 90); P.bot_rec = false; check("recorded passphrase", r, G.tapes)
	check("sergeant walks away", await until(func(): return serg.global_position.z > 27, 60), serg.global_position); P.toggle_disguise(); await wait(.5); await tp(Vector3(0, .1, 9.6)); await until(func(): return G.level.voice_door.k <= 0, 12); check("door locked before", G.level.voice_door.locked, G.level.voice_door.k)
	G.tape_i = G.tapes.find("pass"); P.play_tape(); var o := await until(func(): return G.level.voice_door.k > .95, 9); check("voice door opens", o, [P.hp, P.exposure, G.phase, G.guards.map(func(x): return [x.state, x.global_position.snapped(Vector3.ONE * .1), snappedf(x.aware, .01), x.look_dir])]); check("walk in", await walk(Vector3(0, .1, 5))); await wait(.3); check("checkpoint 2", G.checkpoint == 2, G.checkpoint)
	# snore + coin
	await tp(Vector3(14, .1, 2.5)); P.bot_rec = true; check("recorded a snore", await until(func(): return "snore" in G.tapes, 20), G.tapes); P.bot_rec = false
func g_tools2():
	start(); solo([1, 2, 3, 6, "dog"]); var serg = G.guards[0]; var w = G.guards[1]; var h = G.guards[2]; var sl = G.guards[3]
	serg.queue_free(); G.guards.erase(serg); await tp(Vector3(-13, .1, 24)); P.facing = PI; w.global_position = Vector3(-13, .1, 28); w.goto(w.global_position); P.yaw = 0; P.toggle_disguise(); await wait(.6); w.global_position = P.global_position + P.fwd() * 4; w.drink_cd = 0; w.wait_t = 5; var c: int = G.coins
	var dr := await until(func(): return P.guest != null, 20); check("thirsty guard visits", dr, [w.state, w.global_position, P.global_position]); check("pays a coin", await until(func(): return G.coins > c, 14), G.coins); w.drink_cd = 0; w.wait_t = 5; w.global_position = P.global_position + P.fwd() * 4
	await until(func(): return P.guest != null, 20); await wait(.3); P._find_target(); check("vending grab prompt", P.prompt.contains("Dispense"), P.prompt); P.interact(); await wait(1); check("guest swallowed", w.state == "down" and w.stashed)
	P.toggle_disguise(); await wait(.5)
	# radio check in
	check("control asks", await until(func(): return G.radio_check != null and G.radio_check.asked, 30)); G.add_tape("clear", "g1_clear"); G.tape_i = G.tapes.find("clear"); P.play_tape(); await wait(.2); check("control satisfied", G.radio_check == null)
	# dog
	await tp(Vector3(10, .1, 34)); h.whistle_t = 1; h.global_position = Vector3(14, .1, 40); P.toggle_disguise(); P.bot_rec = true; check("recorded whistle", await until(func(): return "whistle" in G.tapes, 25), G.tapes); P.bot_rec = false; P.toggle_disguise(); await wait(.5); G.tape_i = G.tapes.find("whistle"); P.play_tape(); check("Biscuit tamed", G.dog_friend and G.dog.friend, G.dog.state)
	h.state = "patrol"; h.aware = 0; G.phase = "calm"; await tp(Vector3(20, .1, 45)); h.global_position = Vector3(26, .1, 33); G.dog.fetch(); check("Biscuit distracts guard", await until(func(): return h.dazed > 0, 12), [G.dog.state, h.state])
func g_tools3():
	start(); solo([3, 6]); var h = G.guards[0]; var sl = G.guards[1]; h.global_position = Vector3(26, .1, 33); await wait(.5)
	h.state = "patrol"; h.dart(h.global_position + Vector3.UP * 1.0); check("body dart is delayed", h.state != "down"); check("dart drops guard", await until(func(): return h.state == "down", 5))
	await wait(2); await tp(h.global_position + Vector3(.9, .05, 0)); P._find_target(); check("drag prompt", P.prompt.contains("Drag"), P.prompt); P.interact(); await walk(Vector3(26, .1, 35), .6); var lk = G.level.lockers.filter(func(l): return l.pos.distance_to(P.global_position) < 1.7); P._find_target(); check("stash prompt", P.prompt.contains("Hide body"), [P.prompt, lk.size(), P.global_position, h.global_position]); P.interact(); await until(func(): return not P.busy() and P.dragging == null, 4); check("stashed", h.stashed)
	if P.dragging != null: P.dragging = null
	# takedown
	sl.wake(); sl.dazed = 0; await wait(1.8); var gp: Vector3 = sl.global_position; await tp(gp - sl.fwd() * 1.0); P._find_target(); check("takedown prompt", P.prompt.contains("Take down"), [P.prompt, gp, P.global_position]); P.interact(); await wait(1.2); await wait(1.2); check("takedown works", sl.state == "down", [sl.state, P.dead, G.phase, P.global_position, sl.global_position, P.dragging != null])
	# blackout, light, coin, parrot
	check("power on", G.power); G.level.set_power(false); await wait(1); check("blackout: door unlocked", not G.power); await tp(Vector3(0, .1, 9.5)); check("door opens in blackout", await until(func(): return G.level.voice_door.k > .9, 4), [P.global_position, G.power, P.lock]); G.level.set_power(true)
	var l = G.lights[0]; G.level.break_light(l); check("lamp breaks", not l.on)
	await tp(Vector3(0, .1, 30)); P.yaw = 0; P.pitch = 0; var n: int = G.coins; P.tool = 1; P.use_tool(); await wait(2); check("coin thrown", G.coins == n - 1); P.tool = 2; P.use_tool(); check("parrot lands", await until(func(): return P.parrot_state == "out", 5), P.parrot.global_position); P.recall(); check("parrot returns", await until(func(): return P.parrot_state == "wrist", 6))

func g_drain():
	start(false); await tp(Vector3(0, .1, 60)); var t: float = G.time
	check("dock walk", await walk(Vector3(-27.8, .1, 48.5))); await step_to(Vector3(-27.75, 0, 43)); check("dropped into drain", P.global_position.y < -.9, P.global_position); P.toggle_crouch() if not P.crouch else null
	check("under grate & along", await step_to(Vector3(-27.75, 0, -1.75), .4, 60), P.global_position); check("east branch", await step_to(Vector3(-16.75, 0, -1.75), .4, 30), P.global_position); check("climb into stores", await climb(Vector3(1, 0, 0)), P.global_position); check("inside at floor level", G.is_indoors(P.global_position) and P.global_position.y > -.1, P.global_position); await wait(.3); check("checkpoint 2", G.checkpoint == 2, G.checkpoint); print("    drain time ", snappedf(G.time - t, .1))
	check("stores to courtyard", await walk(Vector3(-4, .1, -25))); await wait(.3); check("checkpoint 3", G.checkpoint == 3, G.checkpoint); check("boards to tower", await walk(Vector3(0, .1, -57.6))); print("    total sneaking time ", snappedf(G.time - t, .1))

func g_roof():
	start(false); await tp(Vector3(5.75, .1, 9.6)); check("mantle vending machine", await climb(Vector3(0, 0, -1)))
	check("on machine", P.global_position.y > 1.6, P.global_position); await step_to(Vector3(6.1, 0, 8.6), .2, 3); check("mantle container", await climb(Vector3(1, 0, 0)), P.global_position); check("on container", P.global_position.y > 2.4)
	await step_to(Vector3(9, 0, 9.0), .3, 5); check("mantle roof", await climb(Vector3(0, 0, -1)), P.global_position); check("on roof", P.global_position.y > 4.2, P.global_position)
	await step_to(Vector3(-10, 0, 2), .4, 30); await step_to(Vector3(-10, 0, -11.2), .4, 20); await climb(Vector3(0, 0, -1)); await step_to(Vector3(-10, 0, -13), .3, 6); await wait(1); check("through skylight", G.is_indoors(P.global_position) and P.global_position.y < 3, P.global_position); check("survived", P.hp > 0, P.hp)
	await step_to(Vector3(-10, 0, -15.5), .4, 6); check("floor", P.global_position.y < .5, P.global_position); check("skylight to courtyard", await walk(Vector3(-4, .1, -25)))
	# container tops in the yard
	await tp(Vector3(-13.6, .1, 14.6)); print("    crate stack test"); await tp(Vector3(-14.8, .1, 13.2)); check("crate", await climb(Vector3(1, 0, 0))); await step_to(Vector3(-13.55, 0, 13.2), .2, 3); check("container from crate", await climb(Vector3(1, 0, 0)), P.global_position)

func g_front():
	start(false); G.level.voice_door.locked = false; await tp(M.SPAWN[0]); var t: float = G.time; var legs := [Vector3(0, 0, 47), Vector3(0, 0, 12), Vector3(0, 0, 5), Vector3(0, 0, -6), Vector3(-4, 0, -20), Vector3(-4, 0, -25), Vector3(0, 0, -57.6)]
	for q in legs: check("front leg %s" % q, await walk(q)); 
	print("    straight walk time ", snappedf(G.time - t, .1)); check("checkpoint 4", G.checkpoint == 4, G.checkpoint)
	for q in [Vector3(-12, 0, 3), Vector3(12, 0, 3), Vector3(12, 0, -10), Vector3(-9.3, 0, 5.4), Vector3(3.2, 0, -1.5), Vector3(9.6, 0, -19.6), Vector3(-19, 0, -38), Vector3(10.2, 0, -31.8), Vector3(19.5, 0, 2), Vector3(26.5, 0, 9)]: check("reachable %s" % q, reach(Vector3(0, 0, 5), q))

func g_boss():
	start(); solo(["listener"]); var L = G.listener; G.checkpoint = 3; await tp(Vector3(-4, .1, -24)); await wait(1); check("listener wanders", L.state in ["wander", "scan"], L.state)
	G.add_tape("hum", "listener_hum"); L.global_position = Vector3(-3, .1, -33); L.state = "wander"; P.play_tape(); check("lullaby soothes", L.state == "lull", L.state); L.state = "wander"
	L.global_position = Vector3(6, .1, -34); G.weather.masking = false; G.noise(Vector3(-4, 0, -26), 12, "step", P); check("hears running", L.state == "hunt", L.state); await wait(4); check("moves toward noise", L.global_position.distance_to(Vector3(6, 0, -34)) > 2, L.global_position)
	L.state = "wander"; L.goto(L.route[0]); L.global_position = Vector3(-8, .1, -45); G.weather.t = 99; G.weather.state = "wait"; G.weather.masking = false; await tp(Vector3(8, .1, -28)); if not P.crouch: P.toggle_crouch()
	await step_to(Vector3(10, 0, -31.7), .4, 12); check("crouching far away is safe", L.state in ["wander", "scan"], L.state)
	L.scan_t = 99; L.state = "scan"; L.st = 60; L.global_position = Vector3(-1.6, .1, -36.5); P._find_target(); check("cargo prompt", P.prompt.contains("cargo"), [P.prompt, P.global_position]); P.interact(); await wait(2); check("cargo stuns it", L.state == "stun", L.state)
	L.state = "wander"; L.clip = ""; if P.crouch: P.toggle_crouch()
	P.hp = 100; P.global_position = L.global_position + Vector3(.9, 0, 0); await until(func(): return L.state == "grab", 3); await until(func(): return L.state != "grab", 5); check("first grab is survivable", not P.dead and P.hp < 60 and G.grab_grace > 0, P.hp); await wait(.5); P.hp = 40; G.grab_grace = 0; P.global_position = L.global_position + Vector3(.9, 0, 0); check("grabs you", await until(func(): return L.state == "grab", 3), L.state); check("grab kills", await until(func(): return P.dead, 5)); G.set_meta("after_death", false)

func g_ending(w := 0):
	start(false); G.checkpoint = 3; await tp(Vector3(0, .1, -58.4)); check("checkpoint 4", await until(func(): return G.checkpoint == 4, 3), G.checkpoint); P.bot_dir = Vector3(0, 0, -1); check("choir scene starts", await until(func(): return M.choir_t, 4)); P.bot_dir = Vector3.ZERO
	var t: float = G.time; check("choice appears", await until(func(): return G.hud.mode == "choice", 120), [G.hud.mode, G.time - t]); M._end(w); check("results screen", await until(func(): return G.hud.mode == "rank", 120), G.hud.mode); print("    rank ", G.rank())
func g_ending1(): await g_ending(1)
func key(k: int, down: bool): var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
func tap(k: int): key(k, true); await wait(.15); key(k, false); await wait(.25)
func btn(b: int, down: bool): var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = down; e.position = Vector2(800, 450); Input.parse_input_event(e); Input.flush_buffered_events()
func g_input():
	Engine.time_scale = 1; M = get_parent().get_parent(); P = G.player; check("title", G.hud.mode == "title"); await tap(KEY_ENTER); check("Enter starts game", G.started and G.hud.mode == "play"); solo([]); await wait(.5)
	var z: float = P.global_position.z; key(KEY_W, true); await wait(1.2); var walkd: float = z - P.global_position.z; check("W walks forward", walkd > 1.2, walkd); z = P.global_position.z; key(KEY_SHIFT, true); await wait(1.2); key(KEY_SHIFT, false); key(KEY_W, false); check("Shift runs", z - P.global_position.z > walkd * 1.4, z - P.global_position.z)
	await tap(KEY_C); check("C crouches", P.crouch); await tap(KEY_C); check("C stands", not P.crouch); await tap(KEY_4); await wait(.5); check("4 disguises", P.disguised); await tap(KEY_4); await wait(.5); check("4 unfolds", not P.disguised)
	P.global_position = Vector3(0, .1, 52); await wait(.3); await tap(KEY_1); btn(MOUSE_BUTTON_RIGHT, true); await wait(.4); check("RMB aims", P.aiming); var d: int = G.darts; btn(MOUSE_BUTTON_LEFT, true); await wait(.1); btn(MOUSE_BUTTON_LEFT, false); check("LMB fires", G.darts == d - 1, G.darts); btn(MOUSE_BUTTON_RIGHT, false); await wait(.2)
	var y := 0.0; key(KEY_SPACE, true); for i in 20: await get_tree().physics_frame; y = maxf(y, P.global_position.y)
	key(KEY_SPACE, false); check("Space jumps", y > .3, y); await wait(.8); G.add_tape("chat", "g1_chat"); G.add_tape("come", "g1_come"); await tap(KEY_Q); check("Q cycles tapes", G.cur_tape() == "chat", G.cur_tape()); await tap(KEY_V)
	await tap(KEY_ESCAPE); check("Esc pauses", get_tree().paused); await tap(KEY_ESCAPE); check("Esc resumes", not get_tree().paused); await tap(KEY_T); 
	P.global_position = Vector3(-2.6, .1, 48.9); await wait(.3); check("locker prompt", P.prompt.contains("Hide"), P.prompt); await tap(KEY_E); check("E hides", P.hidden != null); await wait(3); check("still alive in locker", not P.dead and P.global_position.y > -.5, P.global_position); await tap(KEY_E); check("E steps out", P.hidden == null)
	G.hud.choice("a", "b", "c", "d", func(i): set_meta("c", i)); await tap(KEY_D); await tap(KEY_E); check("choice keys", get_meta("c", -1) == 1)

func _unused_far(): for g in G.guards: g.route = []; g.global_position = Vector3(26, .1, 40); g.goto(g.global_position)
func g_crawl():
	start(false); await tp(Vector3(-20, .1, 47.2)); P.toggle_prone(); check("prone", P.prone and P.cap.height < .7, P.cap.height)
	await wait(.4); check("fence hole", await step_to(Vector3(-20, 0, 44.6), .3, 8), P.global_position); P.toggle_crouch(); check("back to crouch", P.crouch and not P.prone); P.toggle_crouch(); check("stands", not P.crouch)
	await step_to(Vector3(-20, 0, 47.0), .3, 3); check("standing can't use the hole", P.global_position.z < 46, P.global_position)
	await tp(Vector3(4, .1, 24.2)); P.toggle_prone(); await wait(.4); check("under raised container", await step_to(Vector3(4, 0, 22), .3, 8), P.global_position); P.toggle_crouch(); check("can't stand up underneath", P.prone); check("guards can't path underneath", not reach(Vector3(0, 0, 28), Vector3(4, 0, 22)) or path(Vector3(0, 0, 28), Vector3(4, 0, 22))[-1].distance_to(Vector3(4, 0, 22)) > .9, path(Vector3(0, 0, 28), Vector3(4, 0, 22))[-1])
	check("out the other side", await step_to(Vector3(4, 0, 19.6), .3, 8), P.global_position); P.toggle_crouch(); check("up again", not P.prone)
	# intake -> barracks -> comms
	await tp(Vector3(14, .1, 9.3)); if P.crouch: P.toggle_crouch()
	P.facing = PI; await wait(.3); P._low_hint(Vector3(0, 0, -1)); P._find_target(); check("grille prompt", P.prompt.contains("grille"), P.prompt); P.interact(); await wait(1.4); P._low_hint(Vector3(0, 0, -1)); check("crawl hint shows", P.hint_low); P.toggle_prone(); await wait(.4)
	check("through the intake", await step_to(Vector3(14, 0, 6.2), .3, 8), P.global_position); check("indoors", G.is_indoors(P.global_position)); check("stand in barracks", P.headroom(1.85)); await step_to(Vector3(14.9, 0, 3), .4, 9); await step_to(Vector3(16.2, 0, -2.6), .35, 9); check("barracks to comms", await step_to(Vector3(16.2, 0, -5.4), .3, 9), P.global_position)
	# stores duct
	await tp(Vector3(-15.6, .1, -3.5)); await step_to(Vector3(-17.2, 0, -3.5), .15, 6); check("into the duct", await step_to(Vector3(-17.2, 0, -10), .3, 14), P.global_position); check("roofed in", not P.headroom(1.1)); check("duct end", await step_to(Vector3(-17.0, 0, -18.4), .3, 14), P.global_position); check("stand at the end", P.headroom(1.85)); P.toggle_crouch()
	check("no floor falls", P.global_position.y > -.1, P.global_position)
func g_stealth():
	start(); solo([1]); var g = G.guards[0]; g.route = []; g.drink_cd = 999; G.checkpoint = 2; await tp(Vector3(0, .1, 5)); var T := {}
	for st in ["stand", "crouch", "prone"]:
		G.phase = "calm"; g.state = "patrol"; g.aware = 0; g.sees = 0; g.global_position = Vector3(0, .1, 13); g.home = g.global_position; g.home_f = 0.0; g.facing = 0.0; g.goto(g.home); await tp(Vector3(.8, .1, 27)); P.stance(st == "crouch", st == "prone"); var t0: float = G.time; await until(func(): return g.aware > .5 or g.state != "patrol", 7); T[st] = G.time - t0; await tp(Vector3(20, .1, 46)); P.stance(false, false); await wait(.3)
	check("lower stance is harder to see", T.stand < T.crouch and T.crouch < T.prone, T)
	# low cover hides a crouching player, not a standing one
	g.state = "patrol"; g.aware = 0; g.global_position = Vector3(2.5, .1, 12); g.home = g.global_position; g.home_f = 0.0; g.facing = 0.0; g.goto(g.home); await tp(Vector3(2.5, .1, 15.6)); g.state = "patrol"
	G.phase = "calm"; await tp(Vector3(-3.25, .1, 38.5)); P.stance(true, false); g.global_position = Vector3(1.8, .1, 38.5); g.home = g.global_position; g.home_f = -PI / 2; g.facing = -PI / 2; g.goto(g.home); g.aware = 0; g.state = "patrol"; await wait(3); check("low wall hides you crouched", g.aware < .3, g.aware)
	P.stance(false, false); check("but not standing", await until(func(): return g.aware > .5 or g.state != "patrol", 5), g.aware)
func g_cover():
	start(false); await tp(Vector3(-15.0, .1, 9.4)); P.yaw = 0; P.bot_dir = Vector3(0, 0, -1); check("snaps to wall", await until(func(): return P.cover != null, 4), P.global_position); P.bot_dir = Vector3(1, 0, 0); var x: float = P.global_position.x; await wait(1.2); check("slides along", P.cover != null and P.global_position.x > x + .4, P.global_position.x - x); P.bot_dir = Vector3(0, 0, 1); await wait(.6); check("steps off", P.cover == null, [P.cover, P.cover_t, P.global_position]); P.bot_dir = Vector3.ZERO
	await tp(Vector3(-10, .1, 12.0) + Vector3(0, 0, 3.4)); P.bot_dir = Vector3(0, 0, -1); await until(func(): return P.cover != null, 4); check("cover on container", P.cover != null, P.global_position); P.bot_dir = Vector3(1, 0, 0); check("peeks at the corner", await until(func(): return absf(P.peek) > .8, 8), [P.peek, P.global_position]); P.bot_dir = Vector3.ZERO
func g_holdup():
	start(); solo([1, 2]); var g = G.guards[0]; var o = G.guards[1]; o.route = []; o.global_position = Vector3(-24, .1, 12); o.goto(o.global_position); g.route = []; g.drink_cd = 999; g.global_position = Vector3(0, .1, 20); g.home = g.global_position; g.home_f = 0.0; g.facing = 0.0; g.goto(g.home); await tp(Vector3(0, .1, 17.4)); P.facing = 0; P.yaw = PI; P.bot_aim = true
	check("freezes", await until(func(): return g.state == "held", 4), [g.state, g.aware]); await wait(1); check("stays put while covered", g.state == "held"); check("no alarm", G.phase == "calm"); await step_to(Vector3(0, 0, 18.8), .15, 4); var d: int = G.darts; P._find_target(); check("shake down prompt", P.prompt.contains("Shake"), P.prompt); P.interact(); check("darts gained", G.darts > d, [d, G.darts]); P._find_target(); check("then sleep prompt", P.prompt.contains("sleep"), P.prompt); P.bot_aim = false; P.interact(); check("put to sleep", await until(func(): return g.state == "down", 4), g.state)
	check("ragdoll running", g.rag != null and g.rag.on); check("ragdoll settles and bakes", await until(func(): return not g.rag.on, 9)); var hp: Vector3 = g.bone_pos("Hips"); check("lying on the floor", hp.y < .45 and hp.y > .02, hp); check("body near its spot", hp.distance_to(Vector3(0, .1, 20)) < 2.0, hp)
	await tp(g.global_position + Vector3(.7, .05, 0)); await wait(.3); P._find_target(); check("drag prompt", P.prompt.contains("Drag"), P.prompt); P.interact(); var p0: Vector3 = g.global_position; P.yaw = 0; check("lifted in under 2 s", await until(func(): return P.dragging != null and not P.busy(), 2)); P.bot_dir = Vector3(1, 0, 0); await wait(3); P.bot_dir = Vector3.ZERO; check("body is dragged", P.dragging != null and g.global_position.distance_to(p0) > 1.0, [g.global_position.distance_to(p0), P.dragging != null]); if P.dragging != null: P._find_target(); P.interact()
	await until(func(): return not g.rag.on, 9); await tp(Vector3(20, .1, 47)); g.revive(); await wait(3); check("revived upright", g.state != "down" and g.bone_pos("Head").y > 1.2, [g.state, g.bone_pos("Head").y])
	# released hostage raises the alarm
	g.state = "patrol"; g.dazed = 0; g.aware = 0; G.phase = "calm"; g.global_position = Vector3(0, .1, 20); g.home = g.global_position; g.goto(g.home); g.facing = 0; await tp(Vector3(0, .1, 17.6)); P.facing = 0; P.bot_aim = true; await until(func(): return g.state == "held", 4); P.bot_aim = false; await tp(Vector3(-20, .1, 47)); check("uncovered, he fights back", await until(func(): return g.state != "held", 6), g.state)
func g_radioin():
	start(); solo([1]); var g = G.guards[0]; g.route = []; g.drink_cd = 999; G.checkpoint = 2; g.global_position = Vector3(0, .1, 20); g.home = g.global_position; g.goto(g.home); await tp(Vector3(0, .1, 27)); P.hp = 9999; g.facing = 0.0; g.become_alert(true); check("not global yet", G.phase != "alert" and g.call_t > 0, [G.phase, g.call_t]); g.dart(g.global_position + Vector3.UP * 1.62); await wait(.2); check("dart cuts the call", g.state == "down" and G.phase != "alert", [g.state, G.phase]); await wait(3); check("alarm never spreads", G.phase == "calm", G.phase)
	g.revive(); g.dazed = 0; g.state = "patrol"; await wait(.2); g.become_alert(true); check("uninterrupted call alerts all", await until(func(): return G.phase == "alert", 4), [G.phase, g.state, g.call_t])
func g_prints():
	start(); solo([4]); var g = G.guards[0]; g.route = []; G.checkpoint = 2; g.global_position = Vector3(14, .1, -18); g.goto(g.global_position); await tp(Vector3(-28, .1, 20)); P.bot_dir = Vector3(0, 0, -1); await wait(1.5); P.bot_dir = Vector3.ZERO; check("wet outside", P.wet > .9, P.wet); await tp(Vector3(-4, .1, -5.6)); await step_to(Vector3(-4, 0, -9.5), .3, 6); await step_to(Vector3(.0, 0, -9.5), .3, 6); check("prints on the floor", G.level.prints.size() > 5, G.level.prints.size()); var last: Vector3 = G.level.prints[-1].pos; var n: int = G.level.prints.size(); check("boots dry out", P.wet < .9, P.wet)
	await tp(Vector3(12, .1, 3)); g.state = "patrol"; g.track_cd = 0; g.aware = 0; g.global_position = Vector3(-4, .1, -5.0); g.home = g.global_position; g.home_f = PI; g.facing = PI; g.goto(g.home); check("guard follows prints", await until(func(): return g.state == "curious", 6), [g.state, n]); check("to where they end", await until(func(): return g.global_position.distance_to(last) < 1.6, 10), [g.global_position, last, g.state, g.stage, g.tgt, g._stuck, g.dazed, g.clip, G.phase, g.velocity])
	P.wet = 1.0; await tp(Vector3(0, .1, 7.2)); await step_to(Vector3(0, 0, 5), .3, 5); check("mat dries boots", P.wet <= .01, P.wet)

func g_easy():
	start(); check("easy rules on", G.easy and G.guards.size() == 5, G.guards.size()); G.checkpoint = 1; await tp(Vector3(20, .1, 47))
	check("goal: listening nook", G.goal_pos().x > 8, G.goal_pos()); var sg = G.guards.filter(func(g): return g.rank == "serg")[0]
	await tp(Vector3(8.6, .1, 11.4)); P.stance(true, false); P.bot_rec = true; check("records the sergeant unseen from the nook", await until(func(): return "pass" in G.tapes, 100) and G.phase == "calm" and G.stats.alerts == 0, [G.tapes, G.phase]); P.bot_rec = false
	check("told to wait, then to go", await until(func(): return G.goal_pos().x == 0, 60), G.goal_pos()); check("objective text", M.obj(1).contains("way is clear"), M.obj(1)); await walk(Vector3(0, .1, 9.8)); G.tape_i = G.tapes.find("pass"); P.play_tape(); check("door opens", await until(func(): return G.level.voice_door.k > .95, 9)); check("walks in", await walk(Vector3(0, .1, 5))); check("still calm", G.phase == "calm", G.phase)
	# knocked out before talking: another way is offered
	P.hp = 9999; await tp(Vector3(20, .1, 47)); G.checkpoint = 1; G.tapes.erase("pass"); G.level.voice_door.locked = true; sg.taken(null); await wait(.3); check("no dead end", G.goal_pos().x == 14.0, G.goal_pos())
	# cameras only send someone
	for q in G.guards: q.route = []; q.global_position = Vector3(15, .1, -18) if q.zone == "inside" and q.state != "sleep" else q.global_position; q.home = q.global_position; q.goto(q.home)
	G.checkpoint = 2; G.cause = ""; await tp(Vector3(0, .1, -18)); await until(func(): return G.cause == "A camera saw you", 25); await wait(.5); check("camera sends one man, no alarm", G.cause == "A camera saw you" and G.phase == "calm" and G.guards.any(func(g): return g.state == "curious"), [G.guards.map(func(g): return g.state), G.phase, G.cause])
	# rewind to the last quiet place
	for q in G.guards: q.state = "patrol" if q.state == "curious" else q.state; q.aware = 0; q.global_position = Vector3(26, .1, 58) if q.state == "patrol" else q.global_position; q.home = q.global_position; q.goto(q.home)
	G.phase = "calm"; await tp(Vector3(-24, .1, 24)); G.checkpoint = 1; G.safe_pos = null; await until(func(): return G.safe_pos != null, 8); check("remembers a quiet place", G.safe_pos != null and G.safe_pos[1].distance_to(P.global_position) < 2, G.safe_pos)
	# sight: map cone matches the eyes
	var g = G.guards[0]; for q in G.guards: if q != g: q.global_position = Vector3(27, .1, 60)
	g.route = []; g.global_position = Vector3(0, .1, 20); g.home = g.global_position; g.home_f = 0.0; g.facing = 0.0; g.goto(g.home); g.state = "patrol"; await tp(Vector3(.3, .1, 38)); await wait(1); g.aware = 0; await wait(2); check("beyond the cone: unseen", g.aware <= 0 and P.global_position.distance_to(g.global_position) > g.view_r, [g.aware, g.view_r])

func _drag_ok() -> Array:
	var g = P.dragging; if g == null: return [false, "nothing held"]
	var h: Vector3 = g.rag.at("Hips"); var c: Vector3 = g.rag.at("Chest"); var hd: Vector3 = g.rag.at("Head"); var f: float = P.global_position.y; var gap := 0.0
	for sd in ["Left", "Right"]: gap = maxf(gap, P.bone_pos(sd + "Hand").distance_to(g.bone_pos(sd + "Arm")))
	var up: Vector3 = (g.skel.global_transform * g.skel.get_bone_global_pose(g.skel.find_bone("Chest"))).basis.z.normalized()
	var ok: bool = h.y - f > .15 and h.y - f < .5 and c.y > h.y and hd.y - f < 1.1 and up.y > .3 and c.distance_to(P.global_position) < h.distance_to(P.global_position) and gap < .32
	return [ok, [h.y - f, c.y - f, hd.y - f, up.y, gap]]
func g_drag():
	start(); G.grace = 999; P.hp = 9999; var g = G.guards[1]
	for q in G.guards: q.route = []; if q != g: q.global_position = Vector3(27, .1, 60); q.home = q.global_position; q.goto(q.home)
	for k in 4:   # from every side of the body
		if k == 0: g.route = []; g.global_position = Vector3(0, .1, 36); g.facing = 1.0; await tp(Vector3(3, .1, 41)); g.taken(null); await wait(2.5)
		var a: float = k * PI / 2; var h0: Vector3 = g.rag.at("Hips"); await tp(Vector3(h0.x, .1, h0.z) + Vector3(sin(a), 0, cos(a)) * .9); P._find_target(); P.interact(); check("side %d: held" % k, await until(func(): return P.dragging == g and not P.busy(), 4), P.prompt); await wait(.6)
		var r: Array = _drag_ok(); check("side %d: on his back, head up, hands under the arms" % k, r[0], r[1])
		var p0: Vector3 = P.global_position; var bad := 0; P.bot_dir = Vector3(0, 0, 1 if k % 2 == 0 else -1); for t in 20: await wait(.1); if not _drag_ok()[0]: bad += 1
		P.bot_dir = Vector3.ZERO; check("side %d: pulls" % k, P.global_position.distance_to(p0) > .8 and bad <= 2, [P.global_position.distance_to(p0), bad, _drag_ok()])
		P._find_target(); P.interact(); check("side %d: let go" % k, P.dragging == null and g.rag.on and g.carry.is_empty()); check("side %d: settles on the ground" % k, await until(func(): return not g.rag.on, 7) and g.rag.at("Chest").y < .45, g.rag.at("Chest"))
	# back into a wall and slide along: the body never ends up inside it
	var h1: Vector3 = g.rag.at("Hips"); await tp(Vector3(h1.x, .1, h1.z) + Vector3(.9, 0, 0)); P._find_target(); P.interact(); await until(func(): return not P.busy(), 4); var inside := 0
	for d in [Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 0, 1)]:
		P.bot_dir = d
		for t in 18: await wait(.12); if P.dragging != null and P.ray(P.global_position + Vector3.UP * .5, g.rag.at("Hips") + Vector3.UP * .1): inside += 1
	P.bot_dir = Vector3.ZERO; check("clear of walls", inside <= 3 and P.dragging == g, inside)
	G.checkpoint = 0; P.dead = false; P.die(); await wait(.4); check("dying lets go", P.dragging == null and g.carry.is_empty(), P.dragging)

func _haul_to(g, at: Vector3, dir := Vector3.ZERO, word := "") -> void:
	if g.state != "down": g.route = []; g.global_position = at; g.taken(null); await wait(2.4)
	var h: Vector3 = g.rag.at("Hips"); await tp(Vector3(h.x, .1, h.z) + Vector3(-.9, 0, 0)); P._find_target(); P.interact(); await until(func(): return P.dragging == g and not P.busy(), 4); await wait(.3); P._find_target(); P.bot_dir = dir; await until(func(): P._find_target(); return word == "" or P.prompt.contains(word), 4); P.bot_dir = Vector3.ZERO; await wait(.2); P._find_target()
func g_hide():
	start(); G.grace = 999; P.hp = 9999
	for q in G.guards: q.route = []; q.global_position = Vector3(27, .1, 20 + G.guards.find(q)); q.home = q.global_position; q.goto(q.home)
	var L = G.level; var spots := [[Vector3(10, .1, 56), "dock", Vector3(0, 0, 1)], [Vector3(-10, .1, 56), "dock, left", Vector3(0, 0, 1)], [Vector3(28.4, .1, 44), "yard, east side", Vector3(1, 0, 0)], [Vector3(-1.2, .1, 66), "pier", Vector3(-1, 0, 0)]]
	for i in 4:
		var g = G.guards[i]; await _haul_to(g, spots[i][0], spots[i][2], "water"); check(spots[i][1] + ": offers the water", P.prompt.contains("water"), [P.prompt, P.global_position]); if not P.prompt.contains("water"): P.dragging = null; continue
		var p0: Vector3 = P.global_position; P.interact(); check(spots[i][1] + ": splash", await until(func(): return g.sunk, 6), g.rag.at("Hips")); check(spots[i][1] + ": hidden, Wren safe on the edge", g.stashed and P.dragging == null and not P.busy() and P.is_on_floor() and P.global_position.distance_to(p0) < 3.5, [g.stashed, P.busy(), P.global_position])
		check(spots[i][1] + ": sinks out of sight", await until(func(): return not g.model.visible, 8), g.rag.at("Hips")); g.revive(); check(spots[i][1] + ": stays gone", g.state == "down")
	var g = G.guards[4]; await _haul_to(g, Vector3(-2.6, .1, 51), Vector3(0, 0, -1), "locker"); check("offers the locker", P.prompt.contains("locker"), P.prompt); P.interact(); check("body goes in", await until(func(): return g.stashed and not g.model.visible, 4)); await wait(.6); check("Wren is free again", P.dragging == null and not P.busy()); check("locker taken", L.lockers.filter(func(l): return l.body == g).size() == 1)
	await tp(Vector3(-2.6, .1, 49.2)); P._find_target(); check("cannot hide in a full locker", not P.prompt.contains("Hide"), P.prompt)
	check("inland: no water", L.sea_edge(Vector3(0, 0, 30), 2.2).is_empty())
	# a splash is heard
	var q = G.guards[5]
	G.grace = 0; G.weather.set_physics_process(false); G.weather.masking = false; q.dazed = 0; q.global_position = Vector3(10, .1, 52); q.state = "patrol"; await wait(.2); G.noise(Vector3(10, 0, 57), 9.0, "splash", P); await wait(.3); check("a guard comes to look at the splash", q.state != "patrol", q.state)
