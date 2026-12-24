extends "res://dev/pt/fun_lib.gd"
## staged measurements, one per scene reload. X = comma list of experiments
func out(s): print("  EXP ", tag, " easy=", G.easy, " ", s)
func play():
	fast(); var X := OS.get_environment("X").split(","); open(X[int(G.get_meta("run", 0)) % X.size()].get_slice(":", 0)); await wait(.5); await call("x_" + tag); await again(X.size())
func x_blackout(): # how long is the blackout really?
	await wait(randf() * 25); await tp(Vector3(19.3, .1, 2)); P.hp = 9999; P._find_target(); var t: float = G.time; G.level.set_power(false); await wait(.2); await tp(Vector3(27, .1, 44)); await wait(3.2); var f: Array = G.guards.filter(func(g): return g.state == "fix"); var a := "" if f.is_empty() else "fixer voice %d at %s" % [f[0].voice, f[0].global_position.snapped(Vector3.ONE)]
	await until(func(): return G.power, 80); out("power back after %.1f s  %s" % [G.time - t, a])
func lure(kind: String): # sergeant standing at the yard end of his lane, looking south; player 9 m behind and to the side
	solo([1]); var g = G.guards[0]; g.route = []; g.global_position = Vector3(0, .1, 20); g.home = g.global_position; g.home_f = PI; g.facing = PI; g.goto(g.home); g.drink_cd = 999; g.chat_t = 99; await tp(Vector3(-3.6, .1, 27) if kind in ["coin", "whistle"] else Vector3(-8, .1, 23.6)); P.stance(true, false); G.weather.t = 99; G.weather.state = "wait"; await wait(1)
	var t: float = G.time; var far := 0.0; var gone := 0.0
	match kind:
		"coin": P.stance(false, false); await coin(Vector3(9, 0, 27)); await wait(1.2); print("    coins left ", G.coins)
		"whistle": P.whistle()
		"come", "snore", "chat": G.add_tape(kind, "g1_" + kind if kind != "snore" else "snore"); P.parrot_state = "out"; P.parrot.global_position = Vector3(9, .1, 12.0); P.play_tape()
	for k in 60 * 25:
		await get_tree().physics_frame; var d: float = g.global_position.distance_to(Vector3(0, 0, 20)); far = maxf(far, d); if d > 2.5: gone += 1.0 / 60
		if G.phase == "alert": out(kind + ": ALERT"); return
	out("%s: pulled %.1f m, away for %.1f s, max aware %.2f" % [kind, far, gone, amax])
func x_coin(): await lure("coin")
func x_whistle(): await lure("whistle")
func x_come(): await lure("come")
func x_snore(): await lure("snore")
func x_chat(): await lure("chat")
func x_darter(): # shoot every guard that comes within range and is visible, on the honest marked route
	P.stance(true, false); var goals := [Vector3(0, 0, 44), Vector3(14, 0, 9.2), "in", Vector3(-4, 0, -23.5), Vector3(-.6, 0, -57)]
	for q in goals:
		if q is String: await intake(); continue
		var e: float = G.time + 90
		while G.time < e and Vector2(P.global_position.x - q.x, P.global_position.z - q.z).length() > 1.0 and not P.dead:
			for g in G.guards:
				if g.state in ["down", "sleep"] or g.global_position.distance_to(P.global_position) > 22 or not g.ray(P.global_position + Vector3.UP * 1.2, g.global_position + Vector3.UP * 1.62).is_empty(): continue
				var d: float = g.global_position.distance_to(P.global_position); var r := await shoot(g); print("    dart voice%d from %.0f m -> %s t=%d" % [g.voice, d, r, G.stats.time]); await wait(.5)
			var L := path(P.global_position, q); if L.size() < 2: break
			var k := 1; while k < L.size() - 1 and Vector2(L[k].x - P.global_position.x, L[k].z - P.global_position.z).length() < .35: k += 1
			await step_to(L[k], .3, .4)
	await tower(); done(M.choir_t)
func boss(sty: String): # courtyard only, start at checkpoint 3
	G.checkpoint = 3; solo(["listener"]); await tp(Vector3(-4, .1, -23.2)); await wait(randf() * 12); var t: float = G.time; var hunts := 0; var was := ""; var L = G.listener; set_meta("h", 0); set_meta("c", 99.0)
	var mon := func(): 
		var w := ""
		while is_instance_valid(L) and is_inside_tree() and not has_meta("stop"):
			await Engine.get_main_loop().physics_frame
			if not is_instance_valid(L): return
			if L.state == "hunt" and w != "hunt": set_meta("h", get_meta("h") + 1)
			if L.state == "grab" and w != "grab": print("    grabbed t=", snappedf(G.time - t, .1))
			w = L.state; set_meta("c", minf(get_meta("c"), L.global_position.distance_to(P.global_position)))
	mon.call()
	match sty:
		"crouch": P.stance(true, false); await walk(Vector3(-.6, 0, -57))
		"walk": P.stance(false, false); await walk(Vector3(-.6, 0, -57))
		"sprint": P.bot_sprint = true; await walk(Vector3(-.6, 0, -57))
		"straight": P.stance(true, false); await step_to(Vector3(-2, 0, -26), .5, 9); await walk(Vector3(-.6, 0, -57))
		"cargo": 
			P.stance(true, false); await walk(Vector3(9.6, 0, -32.6)); await until(func(): return Vector2(L.global_position.x + 1.6, L.global_position.z + 36.5).length() < 2.6, 90); P._find_target(); print("    prompt ", P.prompt, " after ", snappedf(G.time - t, .1), " L ", L.global_position.snapped(Vector3.ONE)); P.interact(); await wait(2); print("    ", L.state); await walk(Vector3(-.6, 0, -57))
		"lull": P.stance(true, false); P.bot_rec = true; await walk(Vector3(-10, 0, -29)); await until(func(): return "hum" in G.tapes, 40); print("    have hum ", G.tapes, " after ", snappedf(G.time - t, .1)); P.bot_rec = false; tape("hum"); await wait(.2); print("    ", L.state); await walk(Vector3(-.6, 0, -57))
	set_meta("stop", 1); out("%s: %.1f s, hunts %d, closest %.1f m, hp %d dead %s" % [sty, G.time - t, get_meta("h"), get_meta("c"), P.hp, P.dead])
func x_bcrouch(): await boss("crouch")
func x_bwalk(): await boss("walk")
func x_bsprint(): await boss("sprint")
func x_bcargo(): await boss("cargo")
func x_blull(): await boss("lull")

func vend(gi: int, at: Vector3, face: Vector3): # stand disguised where a guard passes; how long until a customer, and what if we just wait
	solo([gi]); var g = G.guards[0]; G.checkpoint = 2 if at.z < 8 else 1; await tp(at); P.facing = atan2(-face.x, -face.z); P.toggle_disguise(); var t: float = G.time
	var r := await until(func(): return P.guest != null, 90); var t1: float = G.time - t; await wait(.6); P._find_target(); var pr: String = P.prompt; P.interact(); await wait(1); out("guest %s after %.0f s, prompt '%s', guard %s, phase %s" % [r, t1, pr, g.state, G.phase])
func x_vdock(): await vend(0, Vector3(-2, .1, 53.5), Vector3(0, 0, 1))
func x_vyard(): await vend(2, Vector3(14, .1, 9.6), Vector3(0, 0, 1))
func x_vhall(): await vend(3, Vector3(-3.5, .1, -5.5), Vector3(0, 0, -1))
func x_dog(): # honest: approach the handler's loop crouched, record the whistle, then send Biscuit
	P.stance(true, false); G.checkpoint = 1; await tp(Vector3(6.5, .1, 33.5)); var t: float = G.time; var r := await rec("whistle", 60); out("whistle recorded %s after %.0f s phase %s" % [r, G.time - t, G.phase])
	if not r: return
	tape("whistle"); await wait(.5); out("friend %s" % G.dog_friend); var h: Array = G.guards.filter(func(g): return g.voice == 4); t = G.time; G.dog.fetch(); var dz := 0.0; var trg = G.dog.get_meta("g") if G.dog.has_meta("g") else null
	for k in 60 * 18: await get_tree().physics_frame; if trg != null and trg.dazed > 0: dz += 1.0 / 60
	out("Biscuit dazes voice%s for %.1f s of 18; phase %s" % [trg.voice if trg else -1, dz, G.phase])
func x_hold(): # hold up the hall guard from behind when he walks south-north, compare with a plain takedown
	P.stance(true, false); G.checkpoint = 2; solo([3]); var g = G.guards[0]; await tp(Vector3(3.6, .1, -5)); var t: float = G.time; await until(func(): return g.global_position.z < -9 and g.fwd().z < -.7, 60); var t0: float = G.time
	while G.time < t0 + 15 and g.global_position.distance_to(P.global_position) > (3.8 if OS.get_environment("KO") == "" else 1.5): P.bot_sprint = false; await step_to(g.global_position - g.fwd() * 1.0, .3, .3)
	if OS.get_environment("KO") == "": P.facing = atan2(g.global_position.x - P.global_position.x, g.global_position.z - P.global_position.z); P.yaw = P.facing + PI; P.bot_aim = true; await until(func(): return g.state == "held", 3)
	out("approach %.1f s, state %s aware %.2f" % [G.time - t0, g.state, g.aware]); var d: int = G.darts
	if g.state == "held": await step_to(g.global_position - g.fwd() * 1.1, .2, 5); P._find_target(); P.interact(); P.bot_rec = true; await wait(1.2); P.bot_rec = false; P._find_target(); P.bot_aim = false; P.interact(); await until(func(): return g.state == "down", 5); out("held route done in %.1f s, +%d darts, tapes %s, %s" % [G.time - t0, G.darts - d, G.tapes, g.state])
	else: P._find_target(); P.interact(); await until(func(): return g.state == "down", 4); out("takedown done in %.1f s %s" % [G.time - t0, g.state])
func x_roofvoice(): pass
func x_pass(): # record the sergeant from the shadows beside the door, no disguise
	P.stance(true, false); G.checkpoint = 1; await tp(Vector3(6.3, .1, 12.1)); var t: float = G.time; var r := await rec("pass", 90); out("pass recorded %s after %.0f s, phase %s, maxaware %.2f" % [r, G.time - t, G.phase, amax])
	if r: await until(func(): return G.guards[1].global_position.z > 25 and G.level.voice_door.k <= 0, 60); await sneak(Vector3(0, 0, 9.8)); tape("pass"); var o := await until(func(): return G.level.voice_door.k > .9, 9); await walk(Vector3(0, 0, 5)); out("inside %s after %.0f s phase %s aware %.2f" % [G.is_indoors(P.global_position), G.time - t, G.phase, amax])
func x_combo(): # Parrot in the ring + lullaby + cargo lever
	G.checkpoint = 3; solo(["listener"]); P.stance(true, false); await tp(Vector3(-4, .1, -23.2)); var t: float = G.time; var L = G.listener; var ring := Vector3(-1.6, 0, -36.5)
	P.bot_rec = true; await walk(Vector3(-11.4, 0, -29.8)); await until(func(): return "hum" in G.tapes, 40); P.bot_rec = false; await walk(Vector3(-8.5, 0, -32.5))
	P.tool = 2; await aim_at(Vector3(-1.6, .9, -36.5), .5); P.use_tool(); await until(func(): return P.parrot_state == "out", 5); print("    parrot ", P.parrot.global_position.snapped(Vector3.ONE * .1), " state ", L.state, " t ", G.time - t); tape("hum"); await wait(.5); print("    L ", L.state)
	await walk(Vector3(9.8, 0, -32.6)); await until(func(): return Vector2(L.global_position.x + 1.6, L.global_position.z + 36.5).length() < 2.8, 15); print("    dist ", Vector2(L.global_position.x + 1.6, L.global_position.z + 36.5).length(), " st ", L.state); P._find_target(); P.interact(); await wait(2); out("combo: listener %s after %.0f s hp %d" % [L.state, G.time - t, P.hp])
func x_coincargo(): # wait at the lever, throw a coin into the ring
	G.checkpoint = 3; solo(["listener"]); P.stance(true, false); await tp(Vector3(-4, .1, -23.2)); var t: float = G.time; var L = G.listener; await walk(Vector3(9.6, 0, -33.6)); P.tool = 1; print("    at lever ", G.time - t, " L ", L.global_position.snapped(Vector3.ONE))
	for n in 5:
		await aim_at(Vector3(-1.6, 1.4, -36.5), .4); P.use_tool(); await wait(2.5); print("    after coin: ", L.state, " tgt ", L.tgt.snapped(Vector3.ONE * .1))
		if await until(func(): return Vector2(L.global_position.x + 1.6, L.global_position.z + 36.5).length() < 2.7, 9): break
	P._find_target(); P.interact(); await wait(2); out("coin+cargo: listener %s after %.0f s, coins used %d hp %d" % [L.state, G.time - t, 6 - G.coins, P.hp])
