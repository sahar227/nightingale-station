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
	start(); G.started = false; for g in G.guards: if g.wait_t > 999: g.wait_t = .1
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
	h.state = "patrol"; h.dart(h.global_position + Vector3.UP * 1.0); check("body dart is delayed", h.state != "down"); check("body dart only stuns", not await until(func(): return h.state == "down", 4)); h.dart(h.global_position + Vector3.UP); await wait(.3); h.dart(h.global_position + Vector3.UP); check("second dart drops him", await until(func(): return h.state == "down", 2))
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
	check("stores to courtyard", await walk(Vector3(-4, .1, -25))); check("checkpoint 3", await until(func(): return G.checkpoint == 3, 40), [G.checkpoint, G.phase, P.global_position, P.dead, M.is_processing()]); check("boards to tower", await walk(Vector3(0, .1, -57.6))); print("    total sneaking time ", snappedf(G.time - t, .1))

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

## the new spine: gate, feeds, tower
func g_feeds():
	start(false); G.level.real = true; var lv = G.level; await tp(Vector3(0, .1, 48)); check("gate shut", not lv.gate.open); P.bot_dir = Vector3(0, 0, -1); await wait(1.5); check("gate blocks", P.global_position.z > 46, P.global_position.z); P.bot_dir = Vector3.ZERO
	G.add_tape("clear", "g1_clear"); P.play_tape(); check("gate opens to a voice", await until(func(): return lv.gate.open, 8)); await wait(2); await step_to(Vector3(0, 0, 43), .4); check("through the gate", P.global_position.z < 44, P.global_position)
	G.checkpoint = 2; await tp(Vector3(-4, .1, -24)); await until(func(): return G.checkpoint == 3, 3); check("tower sealed", lv.tower.k < .1); check("feeds reachable", [0, 1, 2].all(func(i): return reach(Vector3(-4, .1, -24), lv.feed_n[i].it.pos + Vector3.DOWN + (Vector3(0, 0, .8) if i < 2 else Vector3(.8, 0, 0)))))
	for i in 3:
		var q: Vector3 = lv.feed_n[i].it.pos; await tp(Vector3(q.x, .1, q.z) + (Vector3(0, 0, .5) if i < 2 else Vector3(.5, 0, 0))); await until(func(): return P.lock <= 0, 3); await wait(.2); P._find_target(); check("feed prompt %d" % i, P.prompt.contains("feed"), [P.prompt, P.lock]); P.interact(); await until(func(): return G.feeds.size() == i + 1, 7)
	check("all cut", G.feeds.size() == 3, G.feeds); await wait(3); check("tower open", lv.tower.k > .9, lv.tower.k); await tp(Vector3(0, .1, -55)); await step_to(Vector3(0, 0, -59), .4); check("inside tower", P.global_position.z < -58, P.global_position)
## the whole Easy route the way a new player is led, nothing skipped (guards kept blind, the Listener kept gentle)
func g_whole():
	start(); G.level.real = true; var lv = G.level; var T0: float = G.stats.time; var say := func(n): print("    %5.1f s  %s" % [G.stats.time - T0, n])
	var calm := Timer.new(); calm.wait_time = .5; calm.autostart = true; calm.ignore_time_scale = false; calm.timeout.connect(func(): G.grace = 5; G.grab_grace = 5); add_child(calm)
	await walk(Vector3(-2, 0, 58.5)); say.call("ashore: " + M.obj(0)); P.bot_rec = true; check("steal the first voice", await until(func(): return "clear" in G.tapes, 30)); P.bot_rec = false; say.call("first voice")
	await walk(Vector3(1.2, 0, 48)); G.tape_i = G.tapes.find("clear"); P.play_tape(); check("gate", await until(func(): return lv.gate.open, 8)); say.call("gate open"); await wait(2)
	await step_to(Vector3(0, 0, 43)); await walk(Vector3(6.3, 0, 12.1)); say.call("at the barriers: " + M.obj(1)); P.bot_rec = true; check("steal the passphrase", await until(func(): return "pass" in G.tapes, 90)); P.bot_rec = false; say.call("passphrase")
	check("door clears", await until(func(): return G.door_clear(), 60)); say.call("Voss gone"); await walk(Vector3(0, 0, 9.6)); G.tape_i = G.tapes.find("pass"); P.play_tape(); check("door", await until(func(): return not lv.voice_door.locked, 10)); await wait(1.5); await step_to(Vector3(0, 0, 5.5)); check("inside", await until(func(): return G.checkpoint == 2, 3)); check("way in recorded", G.stats.get("way", "") == "voice", G.stats.get("way", "")); say.call("inside")
	await walk(lv.BOARD + Vector3(0, 0, .3)); P._find_target(); check("switchboard", P.prompt.contains("comms room"), P.prompt); if "come" not in G.tapes: G.add_tape("come", "s_order1")
	G.tape_i = G.tapes.find("come"); P.interact(); check("sent off", await until(func(): return G.paged, 14)); await wait(2.5); say.call("the pair sent off")
	await walk(Vector3(-4, 0, -20.5)); await step_to(Vector3(-4, 0, -24.4)); check("courtyard", await until(func(): return G.checkpoint == 3, 4), P.global_position); say.call("courtyard: " + M.obj(3))
	for i in 3:
		var q: Vector3 = lv.next_feed(P.global_position); var k: int = lv.FEEDS.find(q); await walk(q + (Vector3(0, 0, .95) if k < 2 else Vector3(.95, 0, 0)), .4); P._find_target(); if not P.prompt.contains("feed"): check("feed prompt", false, [P.prompt, P.global_position, q]); 
		var was: int = G.feeds.size(); P.interact(); await until(func(): return G.feeds.size() > was, 7); say.call("feed %d of 3" % G.feeds.size())
	check("lie plays", await until(func(): return G.said.has("lie"), 14)); check("holding still works", await until(func(): return G.stats.get("refused", false), 12), G.listener.state); check("tower opens", await until(func(): return lv.tower.k > .95, 6)); say.call("tower open"); await walk(Vector3(0, 0, -55.6)); say.call("at the tower"); await step_to(Vector3(0, 0, -59.6), .4); check("choir", await until(func(): return M.choir_t, 5), P.global_position); say.call("Choir")
	check("room is yours", await until(func(): return M._feed.size() == 2, 90)); say.call("choice"); await step_to(Vector3(2.4, 0, -61.2), .3)
	for i in 2: await until(func(): P._find_target(); return M._feed[1].on and P.prompt != "" and not P.busy(), 60); P.interact(); await wait(.3)
	check("results", await until(func(): return G.hud.mode == "rank", 90), G.hud.mode); say.call("results: " + G.rank()); print("    said: ", G.said.keys())
## the last lie: run and it has you, hold still or creep and it goes away. Three places to be standing, two answers.
func g_lie():
	start(); solo(["listener"]); G.level.real = true; var L = G.listener; await get_tree().process_frame
	for c in [[0, "run"], [1, "run"], [2, "run"], [0, "creep"], [1, "still"], [2, "creep"]]:
		G.feeds = [0, 1, 2].filter(func(k): return k != c[0]); G.said.erase("lie"); G.said.erase("m_cold"); L._post = 0.0; G.stats.erase("obeyed"); G.stats.erase("refused"); G.stats["grabs"] = 0; L._last_grab = -99; L.soft = 0; L._sure = 0; L.state = "wander"; L.global_position = Vector3(0, .1, -40); G.grab_grace = 0; P.hp = 100; P.lock = 0; G.checkpoint = 3; G.level.crank.k = 0.0; if P.crouch: P.toggle_crouch()
		var q: Vector3 = G.level.feed_n[c[0]].it.pos; await tp(Vector3(q.x, .1, q.z) + (Vector3(0, 0, .5) if c[0] < 2 else Vector3(.5, 0, 0))); P.crouch = false; G.level.cut_feed(c[0])
		await until(func(): return G.said.has("lie"), 20); var d0: float = L.global_position.distance_to(P.global_position); await until(func(): return not G.radio_busy(), 4); if c[1] == "creep": P.toggle_crouch()
		P.bot_sprint = c[1] == "run"
		if c[1] == "creep": await until(func(): return L.state != "sentry", 8)
		if c[1] == "still": await wait(6)
		else:
			for k in path(P.global_position, Vector3(-.6, 0, -56.4)): if G.stats.get("grabs", 0) == 0: await step_to(Vector3(k.x, 0, k.z), .5, 14)
		P.bot_sprint = false; var got: int = G.stats.get("grabs", 0); check("feed %d %s" % c, (got > 0) == (c[1] == "run"), [got, "listener stood %.1f m off" % d0, "end z %.0f" % P.global_position.z]); await wait(2.5)
## time has one owner, the pad has the right names, keys can be moved
func g_clock():
	start(false); Engine.time_scale = 1.0; P.bot = false; await wait(.2); var g = M.guard(Vector3(6, .1, 40), 0, [], 2); await wait(.2)
	var rt := func(s): await get_tree().create_timer(s, true, false, true).timeout
	G.grace = 0; G._reflex_cd = 0; G.slow(true); G.reflex(g, .8); check("both slow", Engine.time_scale < .2); G.slow(false); check("wheel closed", absf(Engine.time_scale - .24) < .01, Engine.time_scale); await rt.call(.3); await until(func(): return G.reflex_t <= 0, 5); await rt.call(.1); check("time comes back after wheel and reflex", Engine.time_scale == 1.0, Engine.time_scale)
	G._reflex_cd = 0; G.stop(.06); G.reflex(g, .6); await rt.call(.9); check("time comes back after hit-stop and reflex", Engine.time_scale == 1.0, Engine.time_scale)
	G._reflex_cd = 0; var t0 := Time.get_ticks_msec(); G.reflex(g, 1.0); OS.delay_msec(400); await until(func(): return G.reflex_t <= 0, 5); var L := Time.get_ticks_msec() - t0; check("a hitch does not eat it", L > 1200, L); check("no filter left", AudioServer.get_bus_effect_count(AudioServer.get_bus_index("Music")) == 0 or not AudioServer.get_bus_effect(AudioServer.get_bus_index("Music"), AudioServer.get_bus_effect_count(AudioServer.get_bus_index("Music")) - 1) is AudioEffectLowPassFilter)
	G._reflex_cd = 0; P.yaw = PI; key(KEY_W, true); await rt.call(.1); P._look_idle = 9; G.reflex(g, .8); await rt.call(.6); check("camera leaves a runner alone", absf(angle_difference(P.yaw, PI)) < .05, P.yaw); key(KEY_W, false); await rt.call(1)
	Pad.using = true; check("pad names", [Pad.text("[E]  Take down"), Pad.text("[X] Crawl"), Pad.text("[C]"), Pad.text("[HOLD R] a [B] b [RMB]"), Pad.text("[~B]")] == ["[X]  Take down", "[HOLD B] Crawl", "[B]", "[HOLD RB] a [D-PAD DOWN] b [LT]", "[B]"], [Pad.text("[E]  Take down"), Pad.text("[HOLD R] a [B] b [RMB]")]); Pad.using = false
	Pad.bind(KEY_C, KEY_E); check("keys swap", Pad.act(KEY_E) == KEY_C and Pad.act(KEY_C) == KEY_E and Pad.text("[E] x [C]") == "[C] x [E]", [Pad.keys, Pad.text("[E] x [C]")]); await tap(KEY_E); check("moved key works", P.crouch); Pad.keys = {}
## the reveal is seen in the lighthouse, not on the pier, with the director running as it does for a player
func g_reveal():
	start(false); G.checkpoint = 4; await tp(Vector3(0, .1, -59.2)); await until(func(): return M.choir_t, 4); var bad_f := 0; var n := 0
	while M.tcam.current and n < 6000: await get_tree().process_frame; n += 1; if M.tcam.global_position.distance_to(Vector3(0, 1.6, -64)) > 9: bad_f += 1
	check("reveal camera in the room", n > 30 and bad_f <= 1, [n, bad_f]); await until(func(): return M._feed.size() == 2, 150); await wait(1.5); check("the choice stays on screen", G.hud.obj.contains("microphone"), G.hud.obj); P._find_target(); check("no answer within reach at the start", P.prompt == "", P.prompt)
	M._end(0); var out := 0; for i in 60: await get_tree().process_frame; if M.tcam.global_position.distance_to(Vector3(0, 1.6, -64)) > 9: out += 1
	check("ending camera", out <= 1, out)
## its ears and the guards' rifles
## every courtyard tip shows up where it is needed, and only there
func g_tips():
	start(); G.easy = true; solo(["listener"]); G.level.real = true; G.checkpoint = 3; G.grab_grace = 999; G.weather.t = 99; var H = G.hud
	var at := func(p: Vector3, f: Array) -> Array:
		G.feeds = f; G.tips = {}; H.tipq = []; await tp(p); 
		M._tt = 0; for i in 8: await get_tree().process_frame
		return H.tipq.map(func(q): return q.id)
	G.listener.set_physics_process(false); var a: Array = await at.call(Vector3(12.6, .1, -33.4), []); check("generator tip", "feeds" in a, a); a = await at.call(Vector3(9, .1, -48), [0]); check("boat tip", "boat" in a, a); a = await at.call(Vector3(-16, .1, -38), [0, 1]); check("crank tip", "crank" in a, a); a = await at.call(Vector3(0, .1, -52), [0, 1, 2]); check("nothing once the tower is open", "crane" not in a and "lie" not in a, a); G.stats["obeyed"] = true; G.grab_grace = 5; a = await at.call(Vector3(-8, .1, -50), [0, 1, 2]); check("the lesson comes after the grab", "lie" in a, a); G.easy = false
## Biscuit can be calmed by stopping, and outrun by nobody
func g_calm():
	start(); G.easy = true; solo(["dog"]); G.checkpoint = 1; G.grace = 0; var D = G.dog; D.handler = null; await tp(Vector3(20, .1, 30)); D.global_position = Vector3(14, .1, 38); G.noise(P.global_position, 12, "step", P); check("chases a runner", D.state == "chase", D.state); check("catches up and warns", await until(func(): return D.state == "warn", 8), D.state); P.bot_dir = Vector3.ZERO; await wait(1.6); check("standing still calms him", D.state == "heel" and D._calm > .9, [D.state, D._calm]); G.easy = false
## his own voice settles the first guard; Voss's order empties a room
func g_voices():
	start(); G.easy = true; solo([0]); var g = G.guards[0]; G.checkpoint = 0; G.level.real = true; G.grace = 0; g.global_position = Vector3(1, .1, 49); await tp(Vector3(1, .1, 53)); G.add_tape("clear", "g1_clear"); P.play_tape(); check("he believes himself", g.soothed > 20, g.soothed); g.facing = 0; await wait(6); check("and does not look twice", g.aware == 0 and G.phase == "calm" and g.state == "patrol", [g.aware, g.state]); G.easy = false
	G.checkpoint = 2; var a = M.guard(Vector3(-3, .1, -16), 0, [], 1, "inside"); var b = M.guard(Vector3(-1, .1, -17), 0, [], 2, "inside"); await wait(.3); await tp(Vector3(-13, .1, -7)); P.stance(true, false); P.hidden = {"stand": P.global_position, "body": null, "pos": P.global_position}; G.add_tape("come", "s_order1"); G.play_tape("come", P, P); await wait(.6); check("both men run to the order", a.state == "curious" and b.state == "curious" and a.urgent and b.urgent, [a.state, b.state]); await wait(4); check("they come", a.global_position.distance_to(P.global_position) < 5, a.global_position); P.hidden = null
## walking on gets one warning, not a grab; and the boat guard has to be drawn off
func g_boat():
	start(); solo(["listener"]); G.easy = true; G.level.real = true; var L = G.listener; G.checkpoint = 3; G.weather.t = 99; G.feeds = [0, 1]; await tp(Vector3(-17, .1, -44)); L.global_position = Vector3(-6, .1, -46); G.said["lie"] = true; L.sentry(); await until(func(): return L.sentry_ready, 9); await wait(.5)
	P.bot_dir = Vector3(.6, 0, .8); await wait(1.0); P.bot_dir = Vector3.ZERO; check("walking: a warning only", L.state == "sentry" and L._warn > .2, [L.state, L._warn]); check("then it leaves", await until(func(): return L.state == "wander", 8) and G.stats.get("grabs", 0) == 0, L.state)
	G.feeds = [0]; L.soft = 0; L._post = 0; L.global_position = Vector3(11, .1, -50); await tp(Vector3(4, .1, -44)); P.stance(true, false); check("it takes its post", await until(func(): return L.global_position.distance_to(L.POST) < 1.2, 20), L.global_position); await wait(3); check("and stays", L.global_position.distance_to(L.POST) < 1.2, L.global_position)
	G.noise(Vector3(6, 0, -47), 10, "coin", P); await wait(4); check("a coin draws it off", L.global_position.distance_to(L.POST) > 4, L.global_position); check("it comes back", await until(func(): return L.global_position.distance_to(L.POST) < 1.2, 30)); L._post = 37.5; check("it strolls off in the end", await until(func(): return L.global_position.distance_to(L.POST) > 5, 14), L.global_position); G.easy = false
	G.easy = true; G.feeds = [0]; L._post = 0.0; L.state = "wander"; L.soft = 0; L.global_position = L.POST; G.grab_grace = 0; P.hp = 100; await tp(L.POST + Vector3(-1.6, .1, .6)); P.stance(false, false); L.grab(); await until(func(): return L.state != "grab", 5); await wait(4.2); check("a grab at the boat does not buy the cut", L.global_position.distance_to(L.POST) < 2.0 and L.state != "grab", [L.global_position, L.state, P.global_position]); check("and she has room to creep off", P.global_position.distance_to(L.POST) > 3.5 and not P.dead, P.global_position); G.easy = false
	G.stats["crank"] = .5; check("saved crank", is_equal_approx(load("res://scripts/level.gd").new().crank.k, .5))
## The first two minutes on the air, at real speed: nobody talks over the passphrase, and "Now. Move." comes with its thunder
func g_air():
	start(); G.easy = true; G.level.real = true; P.bot = false; P.lock = 0; G._base = 1.0; Engine.time_scale = 1.0; G.add_tape("clear", "g1_clear"); G.level.gate_open(); G.radio("m_gate"); await tp(Vector3(1, .1, 40)); var log: Array = []; var over := 0; var last := ""; var thun := -1.0; var boom := -1.0; var t0: float = G.time; var phrase := false; var ord := false; var mv := randf_range(6.0, 26.0); log.append("arrive %.1f" % mv)
	while G.time - t0 < 80 and not (ord and G.said.has("m_boom")):
		await get_tree().process_frame
		var now: float = G.time - t0; var on: bool = G._radio.playing; var pas: bool = G.speaking.any(func(q): return q.id in ["s_pass", "s_order1"] and q.node.global_position.distance_to(P.global_position) < 24)
		if on and G._cur + str(int(G.said.size())) != last: last = G._cur + str(int(G.said.size())); log.append("%.1f %s" % [now, G._cur])
		if G.weather.state == "thunder" and thun < 0: thun = now
		if on and G._cur == "m_boom" and boom < 0: boom = now
		if pas and not phrase: log.append("%.1f PASS barrier=%s" % [now, G.said.has("m_barrier")])
		if pas: phrase = true; if on: over += 1
		if G.speaking.any(func(q): return q.id == "s_pass") and pas and "pass" not in G.tapes: G.add_tape("pass", "s_pass")
		if G.speaking.any(func(q): return q.id == "s_order1"): ord = true
		P.global_position = Vector3(1, .1, 40) if now < mv else Vector3(6.5, .1, 19); P.hidden = {"stand": P.global_position, "body": null, "pos": P.global_position}
	print("    ", log); check("the sergeant spoke", phrase); check("nobody talks over him", over == 0, over); check("Move comes with the thunder", boom > 0 and boom - thun < 2.0, [thun, boom]); check("Here he comes, before he speaks", G.said.has("m_barrier")); check("Voss shouts his order", ord); check("Got him, make him leave", G.said.has("m_send")); P.hidden = null; P.bot = true; G.easy = false
## the tower door waits for the lie and its answer
func g_door():
	start(); solo(["listener"]); G.level.real = true; G.easy = true; G.checkpoint = 3; G.said.erase("lie"); var L = G.listener; G.feeds = [0, 1]; G.weather.t = 99; await tp(Vector3(-17, .1, -44)); P.stance(true, false); L.global_position = Vector3(4, .1, -46); G.stats["crank"] = .97; G.level.cut_feed(2); await until(func(): return G.feeds.size() == 3, 6); await wait(2.5); check("door holds", G.level.tower.k < .2, [G.level.tower.k, L.state, L.active, P.bot, G.level.real]); check("answered", await until(func(): return L.state == "wander" and G.stats.has("refused"), 25), [L.state]); check("then it opens", await until(func(): return G.level.tower.k > .9, 5), G.level.tower.k); G.easy = false
## it must not catch its boots on the platforms: sent running over them from many sides, it always gets there
func g_snag():
	start(); solo(["listener"]); G.level.real = true; var L = G.listener; G.checkpoint = 3; G.feeds = [0, 1, 2]; G.said["lie"] = true; G.weather.t = 9999; await tp(Vector3(-2, .1, -54)); P.bot = false; P.lock = 9999; var bad_n: Array = []
	for i in 40:
		var from := Vector3(-14.5 + .35 * (i % 8), .15, -47.5 + 1.1 * (i / 8)); var on := NavigationServer3D.map_get_closest_point(P.get_world_3d().navigation_map, from); L.global_position = on + Vector3.UP * .1; L.velocity = Vector3.ZERO; L.state = "hunt"; L.st = 0; L.fast = true; L._sure = 9.0; G.grab_grace = 99; L.goto(P.global_position)
		var last: Vector3 = L.global_position; var still := 0.0; var worst := 0.0
		for k in 22:
			await wait(.1); var mv: float = L.global_position.distance_to(last); last = L.global_position; still = still + .1 if mv < .06 else 0.0; worst = maxf(worst, still)
			if L.global_position.distance_to(P.global_position) < 2.5: break
		if worst > .7: bad_n.append([from.snapped(Vector3.ONE * .01), L.global_position.snapped(Vector3.ONE * .01), snappedf(worst, .1)])
	check("never stuck", bad_n.is_empty(), [bad_n.size(), bad_n.slice(0, 5)])
## run when he says run: caught, every time, from all over the courtyard
func g_obey():
	start(); G.easy = true; solo(["listener"]); G.level.real = true; var L = G.listener; G.weather.t = 9999; var n := 0; var ran := 0
	for i in 10:
		G.feeds = [0, 1, 2]; G.said["lie"] = true; G.said.erase("m_ran"); G.stats.erase("obeyed"); G.stats["grabs"] = 0; L._last_grab = -99; L._sure = 0; L.soft = 0; G.grab_grace = 0; P.hp = 100; P.lock = 0; G.checkpoint = 3; G.level._heldt = 0; P.crouch = false
		await tp([Vector3(-17, .1, -44), Vector3(-15, .1, -40), Vector3(15, .1, -51.5), Vector3(-12, .1, -36), Vector3(8, .1, -42)][i % 5]); L.global_position = [Vector3(-6, .1, -48), Vector3(-15, .1, -52)][i / 5] if i % 5 != 2 else Vector3(6, .1, -50); L.sentry(); await until(func(): return L.sentry_ready, 10); await wait(.3); P.bot_sprint = true
		for k in path(P.global_position, Vector3(-.6, 0, -56.4)): if G.stats.get("grabs", 0) == 0: await step_to(Vector3(k.x, 0, k.z), .5, 10)
		P.bot_sprint = false; await until(func(): return G.stats.get("grabs", 0) > 0, 3); if G.stats.get("grabs", 0) > 0: n += 1
		else: print("    escaped %d " % i, [L.state, L.global_position, L.velocity, P.global_position])
		await until(func(): return L.state != "grab", 4); if G.said.has("m_ran") or G._radio_q.any(func(q): return q[0] == "m_ran"): ran += 1
		await wait(1.5)
	check("caught 10 of 10", n == 10, n); check("Well. You ran.", ran == 10, ran); G.easy = false
## the sergeant's order must not push the passphrase out of the machine
func g_tape():
	start(); G.easy = true; solo([]); G.checkpoint = 1; G.add_tape("clear", "g1_clear"); G.add_tape("pass", "s_pass"); G.add_tape("come", "s_order1"); check("passphrase stays loaded", G.cur_tape() == "pass", G.cur_tape()); G.tape_i = G.tapes.find("come"); await tp(Vector3(0, .1, 20)); await wait(.3); await tp(G.level.voice_door.p * Vector3(1, 0, 1) + Vector3(0, .1, 2.5)); for i in 6: await get_tree().process_frame
	check("the door gets the right tape", G.cur_tape() == "pass", G.cur_tape()); G.level.real = true; P.play_tape(); check("and opens", await until(func(): return not G.level.voice_door.locked, 10)); G.easy = false
func g_sides():
	start(); solo(["listener"]); G.level.real = true; var L = G.listener; G.checkpoint = 3; await tp(Vector3(-18, .1, -26)); G.grace = 0; var g = M.guard(Vector3(-4, .1, -23.4), PI, [], 1, "inside"); await wait(.5); L.global_position = Vector3(-4, .1, -31); L.state = "wander"; g._fire(9.0); check("a shot turns it on the shooter", L.state == "hunt" and L.prey == g, L.state); check("it takes him", await until(func(): return g.state == "down", 12), [L.state, L.global_position, g.state])
	G.easy = true; var h = M.guard(Vector3(-4, .1, -16), 0, [], 1, "inside"); await wait(.3); h.state = "search"; h.goto(Vector3(-4, 0, -30), true); check("Easy guards stop at the door", h.tgt.z > -21, h.tgt); G.easy = false
	G.feeds = [0]; L.state = "wander"; L.route.shuffle(); for i in 3: L._step()
	check("it stands guard by the boat", L.tgt.distance_to(G.level.FEEDS[1]) < 3, L.tgt)
## men without orders stay where they were put
func g_posts():
	start(); await tp(Vector3(-28, .1, 20)); G.grace = 0; var men: Array = [M.guard(Vector3(-4, .1, -16), 0, [], 1, "inside"), M.guard(Vector3(9, .1, -10), 0, [], 2, "inside")]; await wait(12.0); for m in men: check("stays at his post", m.global_position.distance_to(m.home) < 1.0, [m.global_position, m.home])
func g_spots():
	start(false); await tp(Vector3(-4, .1, -24)); var sp: PhysicsDirectSpaceState3D = P.get_world_3d().direct_space_state; var b := BoxShape3D.new(); b.size = Vector3(.9, 1.6, 1.3); var q := PhysicsShapeQueryParameters3D.new(); q.shape = b; q.exclude = [P.get_rid()]; q.collision_mask = 3
	for x in range(2, 20):
		var o := "x %3d: " % x
		for z in range(-56, -40): q.transform = Transform3D(Basis(), Vector3(x, 1.0, z + .3)); o += "." if sp.intersect_shape(q, 1).is_empty() and reach(Vector3(-4, .1, -24), Vector3(x, 0, z + .9)) else "#"
		print("    ", o)
## the switchboard and the yard speakers
func _hall(kind: String, id: String):
	start(); solo([4, 5, "listener"] if not Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("pell")) else [4, 5, 6, "listener"]); G.easy = true; G.level.real = true; G.checkpoint = 2; G.chatted = true; G.paged = false; G.tapes = [kind]; G.tape_audio = {kind: id}; G.tape_i = 0; G.listener.set_physics_process(false); await tp(G.level.BOARD + Vector3(0, .1, .3)); P.stance(true, false); await wait(1.5)
func g_board():
	await _hall("come", "s_order1"); var a = M._pair[0]; var b = M._pair[1]; check("both at the way out", G.pair_posted() and a.global_position.distance_to(Vector3(-4, 0, -19.3)) < 2 and b.global_position.distance_to(Vector3(-4, 0, -19.3)) < 2, [a.global_position, b.global_position]); check("objective names the board", M.obj(2).contains("switchboard"), M.obj(2)); check("marker leads to it", G.goal_pos().distance_to(P.global_position) < 2, G.goal_pos())
	check("board is reachable", reach(Vector3(0, 0, 2), G.level.BOARD + Vector3(0, 0, .5))); await wait(8); check("they stay put", G.pair_posted() and a.global_position.distance_to(a.home) < .8 and a.state == "patrol", [a.state, a.global_position, G.phase]); check("crouched behind it you are safe", a.aware < .3 and b.aware < .3, [a.aware, b.aware]); P._find_target(); check("prompt", P.prompt.contains("comms room"), P.prompt); P.interact()
	check("first one talks", await until(func(): return G.speaking.any(func(s): return s.id == "g1_yessir"), 6)); check("both go", await until(func(): return G.paged, 9)); check("both in the comms room", await until(func(): return a.global_position.x > 7 and b.global_position.x > 7, 14), [a.global_position, b.global_position]); check("time to slip out", await walk(Vector3(-4, 0, -24.2)) and G.phase == "calm" and G.stats.seen == 0, [P.global_position, G.phase, a.global_position]); check("courtyard", await until(func(): return G.checkpoint == 3, 3)); await wait(32); check("they keep to that side", a.global_position.x > 6 and b.global_position.x > 6, [a.global_position, b.global_position])
func g_board2():
	await _hall("hum", "listener_hum"); var a = M._pair[0]; var b = M._pair[1]; M.page(); check("they run from the lullaby", await until(func(): return a.global_position.x < -13 and b.global_position.x < -13, 18), [a.global_position, b.global_position]); await wait(2); check("and cower", a.clip == "duck", a.clip)
	G.paged = false; for g in [a, b]: g.board = false; g.post = true; g.state = "patrol"; g.global_position = g.home; g.route = [{"p": g.home, "w": 9999.0, "f": g.home_f}]; g.ri = 0; g._go_route()
	await wait(1); G.tapes = ["come"]; G.tape_audio = {"come": "s_order1"}; M.page(); check("yes, sergeant", await until(func(): return G.speaking.any(func(s): return s.id == "g1_yessir"), 6)); check("order works", await until(func(): return a.global_position.x > 7 and b.global_position.x > 7, 16))
	G.paged = false; M._paging = false; for g in [a, b]: g.board = false; g.post = true; g.state = "patrol"; g.global_position = g.home; g.route = [{"p": g.home, "w": 9999.0, "f": g.home_f}]; g.ri = 0; g._go_route()
	await wait(1); G.noise(Vector3(-13, 0, -17), 14, "coin", P); await until(func(): return a.state != "patrol", 3); check("a coin still works", a.state == "curious" or b.state == "curious", [a.state, b.state]); check("and they come back to the door", await until(func(): return a.state == "patrol" and b.state == "patrol" and a.global_position.distance_to(a.home) < 1 and b.global_position.distance_to(b.home) < 1, 40), [a.global_position, b.global_position]); G.tapes = []; G.tape_audio = {}; check("no tape: told to record", M.obj(2).contains("Record"), M.obj(2)); M.page(); check("no tape: nothing happens", not G.paged); G.easy = false
func _repost(a, b):
	G.paged = false; M._paging = false; G.quiet_t = -1.0; for g in [a, b]: g.board = false; g.post = true; g.soothed = 0; g.aware = 0; g.state = "patrol"; g.ordered = false; g.global_position = g.home; g.route = [{"p": g.home, "w": 9999.0, "f": g.home_f}]; g.ri = 0; g._go_route()
## whose voice it is matters: one goes and one stays, their own chatter turns them to the wall, a tape twice brings one to you
func g_voice():
	await _hall("clear", "g1_clear"); var a = M._pair[0]; var b = M._pair[1]; _repost(a, b); await wait(.5); M.page()
	check("one goes", await until(func(): return a.global_position.x > 7, 16), a.global_position); check("one stays", b.global_position.distance_to(b.home) < 1.0 and not G.paged and G.pair_posted(), [b.global_position, G.paged]); check("told why", M.obj(2).contains("One man left"), M.obj(2))
	_repost(a, b); await wait(.5); M.page(); check("same tape twice: one comes to look", await until(func(): return a.global_position.distance_to(G.level.BOARD) < 4.0 or b.global_position.distance_to(G.level.BOARD) < 4.0, 16), [a.global_position, b.global_position]); check("he goes back", await until(func(): return a.global_position.distance_to(a.home) < 1 and b.global_position.distance_to(b.home) < 1, 45), [a.state, b.state, a.global_position, b.global_position])
	_repost(a, b); G.stats.erase("board"); G.tapes = ["pass", "clear"]; G.tape_audio = {"pass": "s_pass", "clear": "g1_clear"}; G.tape_i = 0; await wait(.5); M.page(); await until(func(): return not M._paging, 14); await wait(3); check("a password moves nobody", a.global_position.distance_to(a.home) < 1.0 and b.global_position.distance_to(b.home) < 1.0 and not G.paged, [a.global_position, b.global_position])
	G.tape_i = 1; M.page(); await until(func(): return a.global_position.x > 7, 16); check("then one", b.global_position.distance_to(b.home) < 1.0, b.global_position); G.tapes.append("snore"); G.tape_audio["snore"] = "snore"; G.tape_i = 2; M.page(); check("a second voice draws the other", await until(func(): return b.global_position.x > 5, 16), b.global_position); check("door is free", not G.pair_posted() and M.obj(2).contains("clear"), M.obj(2)); check("for a while only", await until(func(): return G.pair_posted(), 60), [a.state, b.state])
	_repost(a, b); G.phase = "calm"; G.tapes = ["chat"]; G.tape_audio = {"chat": "t1"}; G.tape_i = 0; await tp(Vector3(-7.5, .1, -9)); P.stance(true, false); M.page(); check("they go quiet", await until(func(): return G.time < G.quiet_t, 9)); var ok: bool = await walk(Vector3(-7.0, 0, -20.4)) and await walk(Vector3(-4, 0, -23.8)); check("out behind their backs", ok and G.checkpoint == 3 and G.phase == "calm" and a.aware < .6 and b.aware < .6, [ok, P.global_position, G.checkpoint, G.phase, a.aware, b.aware, G.quiet_t - G.time]); G.easy = false
## one feed left: it crosses in front of you, and stillness lets it pass. The same call twice brings it to the box.
func g_cross():
	start(); solo(["listener"]); G.easy = true; G.level.real = true; var L = G.listener; G.checkpoint = 3; G.weather.t = 99; G.feeds = [0]; G.tapes = ["pass"]; G.tape_audio = {"pass": "s_pass"}; L.global_position = L.POST + Vector3(0, .1, 0); await tp(G.level.HORN + Vector3(0, .1, .7)); P.stance(true, false); await wait(1.0); check("cannot cut the feed under its nose", G.level.blocked)
	G.level.call_away(); await wait(3.0); check("free once it has gone", not G.level.blocked, L.global_position); L.st = 0; await wait(9.0); L.state = "wander"; await tp(Vector3(2, .1, -49)); G.level.call_away(); check("twice: it comes to the box", await until(func(): return L.global_position.distance_to(G.level.HORN) < 3.0, 14), [L.state, L.global_position])
	G.feeds = [0, 1]; L.state = "wander"; L.soft = 0; G.grab_grace = 0; L.global_position = Vector3(3, .1, -30); await tp(Vector3(10, .1, -50)); P.stance(true, false); P.bot_dir = Vector3(-1, 0, .3).normalized(); check("cuts across", await until(func(): return L._crossed and L.state == "scan", 20), [L.state, L.global_position, P.global_position]); P.bot_dir = Vector3.ZERO; var g0: int = G.stats.get("grabs", 0); await wait(7); check("holding still is safe", G.stats.get("grabs", 0) == g0 and L.state != "hunt", L.state); G.easy = false
## near the door he does not keep you waiting, on Normal either
func g_locker():
	start(); solo([4]); G.level.real = true; G.checkpoint = 2; var g = G.guards[0]; var l = G.level.lockers.filter(func(q): return q.pos.distance_to(Vector3(5.6, .03, -20.5)) < 1.0)[0]; await tp(l.stand); g.post = false; g.global_position = P.global_position + Vector3(-5, 0, 0); g.facing = PI / 2; G.phase = "alert"; G.phase_t = 9; g.state = "alert"; g.call_t = 0; g._los = true; P.target_i = {"k": "hide", "l": l}; P.lock = 0; P.interact(); check("in", P.hidden != null); check("he saw it: dragged out", await until(func(): return P.hidden == null, 8), [g.state, g.global_position, G.phase]); check("hurt, not dead", P.hp < 100 and not P.dead, P.hp)
	G.phase = "calm"; g.state = "patrol"; g.aware = 0; P.hp = 100; g.global_position = Vector3(14, .1, -8); g._los = false; await wait(1.5); G.phase = "alert"; G.phase_t = 6; g.state = "alert"; g._los = false; P.target_i = {"k": "hide", "l": l}; P.lock = 0; P.interact(); await wait(14); check("unseen: safe", P.hidden != null and P.hp == 100, [P.hidden != null, P.hp, G.phase])
func g_pell():
	await _hall("come", "s_order1"); G.easy = true; var g = guard_at_bed(); check("there is a sleeper", g != null); if g == null: return
	G.stats.erase("pell"); P.bot = false; M.page(); check("they go", await until(func(): return G.paged, 9)); check("he wakes up", await until(func(): return G.thirsty_up(), 10)); check("and stands in the way out", await until(func(): return g.global_position.distance_to(Vector3(-4, 0, -19)) < 1.2, 25), g.global_position); check("not a clue about you", G.phase == "calm" and g.aware < .5, g.aware); check("objective", M.obj(2).contains("sleepy"), M.obj(2)); check("he says why", await until(func(): return G.speaking.any(func(s): return s.id == "n_where"), 12), M._pell_k)
	P.stance(false, false); await tp(Vector3(-2, .1, -12)); P.facing = 0; P.lock = 0; P.toggle_disguise(); check("a machine", P.disguised); check("he comes over", await until(func(): return g.state == "drink" and g.stage == 1, 14), [g.state, g.global_position, P.global_position]); check("he pays and goes", await until(func(): return G.stats.has("pell") and G.stats.fed == 1, 14), [g.state, G.stats.fed]); check("way out is clear", await until(func(): return g.global_position.x > 5, 16) and M.obj(2).contains("clear"), [g.global_position, M.obj(2)]); check("no alarm", G.stats.alerts == 0, [G.stats.alerts, G.stats.seen, G.cause])
func guard_at_bed():
	for g in G.guards: if g.rank == "sleeper": return g
	return null
func g_pell2():
	await _hall("come", "s_order1"); var g = guard_at_bed(); G.stats.erase("pell"); P.bot = false; M.page(); await until(func(): return G.thirsty_up(), 20); check("gives up by himself", await until(func(): return G.stats.has("pell"), 60), [g.ri, g.wait_t]); check("clear", M.obj(2).contains("clear"), M.obj(2)); check("only once", await until(func(): return G.thirsty_up(), 5) == false)
## killed after the third feed: the lie is told again
func g_again():
	start(); solo(["listener"]); G.easy = true; G.level.real = true; G.checkpoint = 3; G.feeds = [0, 1, 2]; G.said["lie"] = true; G.stats["obeyed"] = true; G.weather.t = 99; await tp(Vector3(-17, .1, -44)); P.stance(true, false); P.bot = false; G.said.erase("lie"); G.listener.global_position = Vector3(5, .1, -39); G.level.confront()
	check("it stands in the way", await until(func(): return G.listener.state == "sentry" and G.listener.sentry_ready, 12), G.listener.state); check("the lie again", await until(func(): return G.said.has("lie"), 8)); check("door is held", G.level.tower.k < .2, G.level.tower.k); check("still: it goes away", await until(func(): return G.stats.get("refused", false), 26), G.listener.state); check("alive", not P.dead and P.hp > 50, P.hp)
## a dart wears off, a hidden man sleeps on, a choke lasts
func g_nap():
	start(); solo([1, 2, 3]); G.easy = true; G.checkpoint = 1; await tp(Vector3(20, .1, 46)); G.grace = 999; var a = G.guards[0]; var b = G.guards[1]; var c = G.guards[2]
	for g in [a, b, c]: g.route = []; g.global_position = Vector3(-6 + 9 * G.guards.find(g), .1, 33 if g != b else 18); g.home = g.global_position; g.goto(g.home)
	await wait(.5); a.dart(a.global_position + Vector3.UP * 1.62); b.dart(b.global_position + Vector3.UP * 1.62); c.taken(P); await wait(3); check("all down", [a, b, c].all(func(g): return g.state == "down")); b.stash(b.global_position); a.nap = 6.0; b.nap = 6.0
	check("he gets up", await until(func(): return a.state != "down", 12), a.nap); check("the hidden one does not", b.state == "down"); check("nor the choked one", c.state == "down" and c.nap == 0.0, c.nap)
## she runs, it drops her, and it is back in the way
func g_ran():
	start(); solo(["listener"]); G.easy = true; G.level.real = true; G.checkpoint = 3; G.feeds = [0, 1, 2]; G.said.erase("lie"); G.weather.t = 99; await tp(Vector3(-17, .1, -44)); P.bot = false; P.bot = true; G.listener.global_position = Vector3(5, .1, -39); G.level.confront(); await until(func(): return G.said.has("lie"), 22); await until(func(): return not G.radio_busy(), 5)
	P.bot_sprint = true; for k in path(P.global_position, Vector3(-.6, 0, -56.4)): if G.stats.get("grabs", 0) == 0: await step_to(Vector3(k.x, 0, k.z), .5, 14)
	P.bot_sprint = false; P.bot_dir = Vector3.ZERO; check("grabbed", G.stats.get("grabs", 0) == 1); await wait(3); check("dropped alive", not P.dead, P.hp); check("back in the way", await until(func(): return G.listener.state == "sentry", 6), [G.listener.state, G.listener.global_position]); check("still outside", G.checkpoint == 3, P.global_position); check("now still: it lets her go", await until(func(): return G.stats.get("refused", false), 28), G.listener.state); check("alive", not P.dead, P.hp)
func g_sight():
	start(); solo([1]); var g = G.guards[0]; g.route = []; g.drink_cd = 999; G.level.real = true
	for e in [G.easy]:   # run once with "easy" and once without: changing it restarts the level
		var out := []
		for q in [["stand", 7.0], ["stand", 10.0], ["stand", 14.0], ["stand", 18.0], ["crouch", 5.0], ["crouch", 8.0], ["crouch", 12.0]]:
			G.checkpoint = 1; G.phase = "calm"; g.state = "patrol"; g.aware = 0; g.global_position = Vector3(0, .1, 13); g.home = g.global_position; g.home_f = 0.0; g.facing = 0.0; g.goto(g.home); g._huh_at = -99.0; await tp(Vector3(.8, .1, 13 + q[1])); P.stance(q[0] == "crouch", false); await wait(.2); var t0: float = G.time; var huh := -1.0; var see := -1.0
			while G.time - t0 < 12 and see < 0:
				await get_tree().physics_frame; P.global_position = Vector3(.8, .1, 13 + q[1]); P.hp = 9999; g.global_position = Vector3(0, .1, 13); g.facing = 0.0
				if huh < 0 and g.state == "curious": huh = G.time - t0
				if g.state == "alert": see = G.time - t0
			out.append("%s %.0fm lit %.2f huh %.1f alarm %.1f" % [q[0], q[1], P.exposure, huh, see]); G.phase = "calm"; g.state = "patrol"; g.call_t = 0; G.radio_check = null
		print("    ", "EASY" if e else "NORMAL", " ", out)
	check("measured", true)
func g_wait():
	start(); G.level.real = true; G.checkpoint = 1; var s = null; for g in G.guards: if g.rank == "serg": s = g
	s.global_position = Vector3(0, .1, 27); s.ri = 3; s.goto(Vector3(0, 0, 28)); await tp(Vector3(6.3, .1, 12.1)); P.stance(true, false); var t0: float = G.time; check("he comes and says it", await until(func(): return G.speaking.any(func(q): return q.id == "s_pass"), 40), [G.time - t0, s.state, s.global_position]); print("    waited ", snappedf(G.time - t0, .1), " s")
func g_horn():
	start(); solo(["listener"]); G.easy = true; G.level.real = true; var L = G.listener; G.checkpoint = 3; G.weather.t = 99; G.feeds = [0]; G.tapes = ["pass"]; G.tape_audio = {"pass": "s_pass"}; G.tape_i = 0; L.global_position = L.POST + Vector3(-3, .1, 2); await tp(G.level.HORN + Vector3(0, .1, .7)); P.stance(true, false); check("on guard", await until(func(): return L.global_position.distance_to(L.POST) < 1.3, 12)); check("marker leads to the speakers", G.horn_wanted() and G.goal_pos().distance_to(P.global_position) < 2, G.goal_pos()); check("reachable", reach(Vector3(-4, 0, -26), G.level.HORN + Vector3(0, 0, .8)))
	P._find_target(); check("prompt", P.prompt.contains("across the yard"), P.prompt); P.interact(); await wait(.3); check("it is called", L.state == "lull" and L._call, L.state); check("then the marker is the feed", G.goal_pos() == G.level.FEEDS[1]); await wait(4); await walk(Vector3(16.4, 0, -53.4)); check("got to the boat unheard", G.stats.get("grabs", 0) == 0 and L.global_position.distance_to(P.global_position) > 14, [L.global_position, P.global_position]); G.level.cut_feed(1); await wait(2.5); check("cut quietly", 1 in G.feeds and L.state == "lull", [L.state, G.feeds])
	check("it stands at the speaker", L.global_position.distance_to(G.level.HORNS[0]) < 4.5, L.global_position); check("next time the other mast", G.level.horn_i_for() == 1); L.st = 0; await wait(.5); G.tapes = ["hum"]; G.tape_audio = {"hum": "listener_hum"}; G.level.call_away(); check("and it walks back", await until(func(): return L.global_position.distance_to(G.level.HORNS[1]) < 4.5, 25), L.global_position); G.weather.state = "wait"; G.weather.t = 99; G.weather.masking = false; G.noise(L.global_position + Vector3(1, 0, -6), 20, "coin", P); await wait(.2); check("a loud noise still wakes it", L.state == "hunt", L.state); G.easy = false
## no shortcuts: the sealed tower marks no tape, an alarm seals the way out, a throw goes the right way, the sergeant stays out of the lobby
func g_short():
	start(); G.easy = true; G.level.real = true; G.checkpoint = 3; G.feeds = []; G.weather.t = 99; G.listener.global_position = Vector3(-9, .1, -33); await tp(Vector3(0, .1, -56.9)); P.stance(true, false); await wait(1.5); check("sealed tower: not the last checkpoint", G.checkpoint == 3 and M.obj(3).contains("power feeds"), [G.checkpoint, M.obj(3)])
	var L = G.listener; G.feeds = [0]; L.state = "wander"; L.soft = 0; L.global_position = L.POST; L._last_grab = -99.0; G.grab_grace = 0; P.hp = 100; await tp(L.POST + Vector3(-1.4, .1, .4)); P.stance(false, false); var a: Vector3 = P.global_position; L.grab(); await until(func(): return L.state != "grab", 5); await wait(1.5); check("thrown a few steps, not across the yard", Vector2(P.global_position.x - a.x, P.global_position.z - a.z).length() < 6.5, [a, P.global_position])
	G.checkpoint = 2; G.paged = true; G.phase = "alert"; G.phase_t = 60; G.last_known = Vector3(10, 0, 20); for g in G.guards: g.set_physics_process(false)
	await tp(Vector3(-4, .1, -20.2)); P.bot_dir = Vector3(0, 0, -1); await wait(2.0); check("sealed during the alarm", P.global_position.z > -22.2 and G.checkpoint == 2, P.global_position); G.phase = "calm"; await wait(2.0); P.bot_dir = Vector3.ZERO; check("open again after", P.global_position.z < -22.4, [P.global_position, G.phase, G.level.doors[1].k, P.dead, P.lock, P.hp]); G.easy = false
func g_respawn():
	start(); G.level.real = true; G.checkpoint = 2; G.set_meta("x", 1); M._voss_out(); await tp(Vector3(3.6, .1, -1.6)); P.stance(true, false); var t: float = G.time; var worst := 0.0; var pas := false
	while G.time < t + 45: await get_tree().physics_frame; pas = pas or G.speaking.any(func(s): return s.id == "s_pass"); for g in G.guards: worst = maxf(worst, g.aware)
	check("45 quiet seconds in the lobby on Normal", worst < .5 and G.phase == "calm" and not P.dead, [worst, G.phase]); check("no more passphrase", not pas)
func g_gossip():
	start(); G.checkpoint = 2; G.player.hidden = null; for i in range(G.guards.size() - 1, -1, -1): if G.guards[i].zone != "inside" or G.guards[i].state == "sleep": var g = G.guards[i]; G.guards.remove_at(i); g.queue_free()
	await tp(Vector3(3.5, .1, -5.2)); P.toggle_crouch(); check("they talk", await until(func(): return G.speaking.any(func(s): return s.id == "t2"), 25), [G.guards.map(func(g): return g.state)]); check("they finish and part", await until(func(): return G.chatted and G.guards.all(func(g): return g.wait_t < 50), 60), G.guards.map(func(g): return g.global_position))
func g_ending(w := 0):
	start(false); G.checkpoint = 3; await tp(Vector3(0, .1, -58.4)); check("checkpoint 4", await until(func(): return G.checkpoint == 4, 3), G.checkpoint); P.bot_dir = Vector3(0, 0, -1); check("choir scene starts", await until(func(): return M.choir_t, 4)); P.bot_dir = Vector3.ZERO
	check("the room is yours", await until(func(): return M._feed.size() == 2, 150)); var C := Vector3(0, 0, -64)
	if w == 0:
		await step_to(C + Vector3(2.6, 0, 2.2)); await step_to(C + Vector3(2.8, 0, -1.0)); await step_to(C + Vector3(.3, 0, -3.4), .4)
		for i in 3: check("cable %d" % i, await until(func(): P._find_target(); return P.prompt.contains(["Pull", "Keep", "Tear"][i]) and not P.busy(), 30), P.prompt); P.interact(); await wait(.2)
	else:
		G.add_tape("clear", "g1_clear"); G.add_tape("pass", "s_pass"); await step_to(C + Vector3(2.4, 0, 2.8), .4); M._feed[1].text = "Give the voices back"
		for i in 2: check("mic %d" % i, await until(func(): P._find_target(); return P.prompt.contains(["voices", "Speak"][i]) and not P.busy(), 60), P.prompt); P.interact(); await wait(.2)
	check("results screen", await until(func(): return G.hud.mode == "rank", 120), G.hud.mode); print("    rank ", G.rank())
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

func _unused_far(): for g in G.guards: g.route = []; g.global_position = Vector3(26, .1, 40); g.goto(g.global_position)
func g_crawl():
	start(false); await tp(Vector3(-20, .1, 47.2)); P.toggle_prone(); check("prone", P.prone and P.cap.height < .7, P.cap.height)
	await wait(.4); check("fence hole", await step_to(Vector3(-20, 0, 44.6), .3, 8), P.global_position); P.toggle_crouch(); check("back to crouch", P.crouch and not P.prone); P.toggle_crouch(); check("stands", not P.crouch)
	await step_to(Vector3(-20, 0, 47.0), .3, 3); check("standing can't use the hole", P.global_position.z < 46, P.global_position)
	await tp(Vector3(4, .1, 24.2)); P.toggle_prone(); await wait(.4); check("under raised container", await step_to(Vector3(4, 0, 22), .3, 8), P.global_position); P.toggle_crouch(); check("can't stand up underneath", P.prone); check("guards can't path underneath", not reach(Vector3(0, 0, 28), Vector3(4, 0, 22)) or path(Vector3(0, 0, 28), Vector3(4, 0, 22))[-1].distance_to(Vector3(4, 0, 22)) > .9, path(Vector3(0, 0, 28), Vector3(4, 0, 22))[-1])
	check("out the other side", await step_to(Vector3(4, 0, 19.6), .3, 8), P.global_position); P.toggle_crouch(); check("up again", not P.prone)
	# intake -> barracks -> comms
	await tp(Vector3(14, .1, 9.3)); if P.crouch: P.toggle_crouch()
	P.facing = PI; await wait(.3); P._low_hint(Vector3(0, 0, -1)); P._find_target(); check("grille prompt", P.prompt.contains("grille"), P.prompt); P.interact(); await wait(2.0); P._low_hint(Vector3(0, 0, -1)); check("crawl hint shows", P.hint_low); P.toggle_prone(); await wait(.4)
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
	start(); G.easy = false; solo([4]); var g = G.guards[0]; g.route = []; G.checkpoint = 2; g.global_position = Vector3(14, .1, -18); g.goto(g.global_position); await tp(Vector3(-28, .1, 20)); P.bot_dir = Vector3(0, 0, -1); await wait(1.5); P.bot_dir = Vector3.ZERO; check("wet outside", P.wet > .9, P.wet); await tp(Vector3(-4, .1, -5.6)); await step_to(Vector3(-4, 0, -9.5), .3, 6); await step_to(Vector3(.0, 0, -9.5), .3, 6); check("prints on the floor", G.level.prints.size() > 5, G.level.prints.size()); var last: Vector3 = G.level.prints[-1].pos; var n: int = G.level.prints.size(); check("boots dry out", P.wet < .9, P.wet)
	await tp(Vector3(12, .1, 3)); g.state = "patrol"; g.track_cd = 0; g.aware = 0; g.global_position = Vector3(-4, .1, -5.0); g.home = g.global_position; g.home_f = PI; g.facing = PI; g.wait_t = 0; g.look_dir = null; g.chat_t = 9999; g.goto(g.home); check("guard follows prints", await until(func(): return g.state == "curious", 6), [g.state, n]); var tr: Array = []; check("to where they end", await until(func():
		var e := [g.state, g.stage, snappedf(g._stuck, .5), g.tgt.snapped(Vector3.ONE * .1), g.why]; if tr.is_empty() or tr[-1] != e: tr.append(e)
		return g.global_position.distance_to(last) < 1.6, 10), [tr, g.global_position, last, g.state, g.stage, g.tgt, g._stuck, g.dazed, g.clip, G.phase, g.velocity])
	P.wet = 1.0; await tp(Vector3(0, .1, 7.2)); await step_to(Vector3(0, 0, 5), .3, 5); check("mat dries boots", P.wet <= .01, P.wet)

func g_easy():
	start(); check("easy rules on", G.easy and G.guards.size() == 6, G.guards.size()); G.checkpoint = 1; await tp(Vector3(20, .1, 47))
	check("goal: listening nook", G.goal_pos().x > 6, G.goal_pos()); var sg = G.guards.filter(func(g): return g.rank == "serg")[0]
	await tp(Vector3(6.3, .1, 12.1)); P.stance(true, false); P.bot_rec = true; check("records the sergeant unseen from the nook", await until(func(): return "pass" in G.tapes, 100) and G.phase == "calm" and G.stats.alerts == 0, [G.tapes, G.phase]); P.bot_rec = false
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
	var ok: bool = h.y - f > .15 and h.y - f < .5 and c.y > h.y and hd.y - f < 1.1 and up.y > .3 and Vector2(c.x - P.global_position.x, c.z - P.global_position.z).length() < Vector2(h.x - P.global_position.x, h.z - P.global_position.z).length() - .05 and gap < .32
	var p: Vector3 = P.global_position; return [ok, [h.y - f, c.y - f, hd.y - f, up.y, gap], "3d chest %.3f hips %.3f | flat chest %.3f hips %.3f" % [c.distance_to(p), h.distance_to(p), Vector2(c.x - p.x, c.z - p.z).length(), Vector2(h.x - p.x, h.z - p.z).length()]]
func g_drag():
	start(); G.grace = 999; P.hp = 9999; var g = G.guards[1]
	for q in G.guards: q.route = []; if q != g: q.global_position = Vector3(27, .1, 60); q.home = q.global_position; q.goto(q.home)
	for k in 4:   # from every side of the body
		if k == 0: g.route = []; g.global_position = Vector3(0, .1, 36); g.facing = 1.0; await tp(Vector3(3, .1, 41)); g.taken(null); await wait(2.5)
		var a: float = k * PI / 2; var h0: Vector3 = g.rag.at("Hips"); await tp(Vector3(h0.x, .1, h0.z) + Vector3(sin(a), 0, cos(a)) * .9); P._find_target(); P.interact(); check("side %d: held" % k, await until(func(): return P.dragging == g and not P.busy(), 4), P.prompt); await until(func(): return P.dragging != null and _drag_ok()[1][4] < .2, 5); await wait(.4)   # at 5x the hands lag; at real speed (dev/pt/grip.gd) they are there at once
		var r: Array = _drag_ok(); check("side %d: on his back, head up, hands under the arms" % k, r[0], r); print("    dist ", r[2])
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
