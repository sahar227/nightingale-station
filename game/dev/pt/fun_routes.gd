extends "res://dev/pt/fun_lib.gd"
## one run per route; no violence, crouched, simple caution
const R := ["ghost_intake", "drain", "roof", "voice", "blackout", "vending", "fence_hole"]
func play():
	fast(); open(OS.get_environment("R")); P.stance(true, false)
	if tag == "vending": P.stance(false, false)
	if G.checkpoint < 2: await call("r_" + tag)
	P.stance(true, false); print("   ", tag, " inside at ", int(G.stats.time), " pos ", P.global_position.snapped(Vector3.ONE * .1), " cp", G.checkpoint)
	if G.checkpoint < 3:
		if tag == "trick": await hall()
		if OS.get_environment("DUCT") != "" or tag == "drain" and P.global_position.x < -10:
			if P.global_position.distance_to(Vector3(-15.8, 0, -2.6)) > 4: await sneak(Vector3(-15.8, 0, -2.6))
			await step_to(Vector3(-15.6, 0, -3.5), .15, 5); P.stance(false, true); await wait(.3); await step_to(Vector3(-17.2, 0, -3.5), .15, 6); await step_to(Vector3(-17.2, 0, -18.4), .3, 25); P.stance(true, false); use("duct")
		await sneak(Vector3(-4, 0, -23.5))
	if tag == "trick" and G.checkpoint == 3: await boss()
	await walk(Vector3(-.6, 0, -57)); await tower(); done(M.choir_t); await again(int(OS.get_environment("K")))
func r_ghost_intake():
	await sneak(Vector3(0, 0, 44)); await sneak(Vector3(14, 0, 9.2)); await intake()
func r_fence_hole():
	await sneak(Vector3(-20, 0, 47.2)); P.stance(false, true); await step_to(Vector3(-20, 0, 44.6), .3, 8); P.stance(true, false); await sneak(Vector3(14, 0, 9.2)); await intake()
func r_drain():
	await sneak(Vector3(-27.8, 0, 48.5)); await step_to(Vector3(-27.75, 0, 43)); await step_to(Vector3(-27.75, 0, -1.75), .4, 60); await step_to(Vector3(-16.75, 0, -1.75), .4, 30); await climb(Vector3(1, 0, 0))
func r_roof():
	await sneak(Vector3(0, 0, 44)); await sneak(Vector3(5.75, 0, 9.9)); P.stance(false, false); await step_to(Vector3(5.75, 0, 9.6), .15, 3); await climb(Vector3(0, 0, -1)); await step_to(Vector3(6.1, 0, 8.6), .2, 3); await climb(Vector3(1, 0, 0)); await step_to(Vector3(9, 0, 9.0), .3, 5); await climb(Vector3(0, 0, -1))
	await step_to(Vector3(-10, 0, 2), .4, 30); await step_to(Vector3(-10, 0, -11.2), .4, 20); await climb(Vector3(0, 0, -1)); await step_to(Vector3(-10, 0, -13), .3, 6); await wait(1); await step_to(Vector3(-10, 0, -15.5), .4, 6)
func door_trick():
	await sneak(Vector3(8.6, 0, 11.4), .3); print("    recorded ", await rec("pass", 90), " at ", int(G.stats.time), " ", G.tapes)
	if tag == "trick": print("    whistle ", await rec("whistle", 40)); tape("whistle"); await wait(.6); G.dog.fetch(); use("dog"); print("    friend ", G.dog_friend, " t=", int(G.stats.time))
	await until(func(): return G.guards.any(func(g): return g.rank == "serg" and (g.state == "down" or g.global_position.z > 24)) and G.level.voice_door.k <= 0, 60)
	await sneak(Vector3(0, 0, 9.8), .2); tape("pass"); await until(func(): return G.level.voice_door.k > .95, 9); await walk(Vector3(0, 0, 5))
func r_voice():
	await walk(Vector3(0, 0, 44)); await sneak(Vector3(6.5, 0, 33.5)); await door_trick()
func r_trick():
	if G.checkpoint == 0:
		await walk(Vector3(2, 0, 60)); P.stance(false, false); P.toggle_disguise(); use("vend"); var r := await until(func(): return P.guest != null, 60)
		if r: await wait(.6); P._find_target(); P.interact(); await wait(1); use("swallow")
		if P.disguised: P.toggle_disguise(); await wait(.5)
		P.stance(true, false); print("    dock guard eaten ", r, " t=", int(G.stats.time)); await sneak(Vector3(0, 0, 44))
	await sneak(Vector3(6.5, 0, 33.5)); await door_trick()
func hall():
	var l: Array = G.guards.filter(func(g): return g.zone == "inside" and g.state not in ["sleep", "down"])
	if l.is_empty(): return
	var g = l[0]; await sneak(Vector3(3.4, 0, -2.6)); await until(func(): return g.global_position.z < -10 and g.global_position.x > -4 and g.fwd().z < -.7, 60); var t: float = G.time
	while G.time < t + 15 and g.global_position.distance_to(P.global_position) > 3.8: await step_to(g.global_position - g.fwd() * 1.0, .3, .3)
	P.facing = atan2(g.global_position.x - P.global_position.x, g.global_position.z - P.global_position.z); P.yaw = P.facing + PI; P.bot_aim = true; await until(func(): return g.state == "held", 3); print("    held ", g.state)
	if g.state == "held": use("holdup"); await step_to(g.global_position - g.fwd() * 1.1, .2, 5); P._find_target(); P.interact(); await rec("clear", 3); P._find_target(); P.bot_aim = false; P.interact(); await wait(2)
	P.bot_aim = false
func boss():
	var L = G.listener; P.bot_rec = true; await walk(Vector3(-11.4, 0, -29.8)); await until(func(): return "hum" in G.tapes, 40); P.bot_rec = false; use("rec")
	P.tool = 2; P.stance(true, false); await aim_at(Vector3(-1.6, 1.6, -36.5), .5); P.use_tool(); await until(func(): return P.parrot_state == "out", 5); print("    parrot landed ", P.parrot.global_position.snapped(Vector3.ONE * .1), " t=", int(G.stats.time)); tape("hum"); await wait(1); print("    L ", L.state); await walk(Vector3(9.8, 0, -32.6))
	await until(func(): return Vector2(L.global_position.x + 1.6, L.global_position.z + 36.5).length() < 2.8, 20); P._find_target(); print("    L dist ", Vector2(L.global_position.x + 1.6, L.global_position.z + 36.5).length(), " ", P.prompt); P.interact(); use("cargo"); await wait(2); print("    after cargo ", L.state, " t=", int(G.stats.time))
func r_blackout():
	await walk(Vector3(0, 0, 44)); await sneak(Vector3(19.5, 0, 2), .1); await step_to(Vector3(19.0, 0, 2), .2, 3); P._find_target(); print("    prompt ", P.prompt); P.interact(); use("fuse"); await wait(.5); await sneak(Vector3(0, 0, 9.6)); await walk(Vector3(0, 0, 5)); print("    power still off ", not G.power, " left ", G.level.power_t)
func r_vending():
	P.toggle_disguise(); use("vend"); await wait(.5)
	for q in [Vector3(0, 0, 44), Vector3(0, 0, 14), Vector3(14, 0, 9.2)]:
		for w in path(P.global_position, q):
			while Vector2(P.global_position.x - w.x, P.global_position.z - w.z).length() > .5 and G.stats.time < 700 and not P.dead:
				if P.guest != null:
					var g = P.guest; await wait(.8); P._find_target()
					if P.prompt.contains("Dispense"): P.interact(); use("swallow"); await wait(.9)
				if not P.disguised: P.toggle_disguise(); await wait(.5)
				if danger() > .1: P.bot_dir = Vector3.ZERO; await wait(.25)
				else: await step_to(w, .4, .4)
	if P.disguised: P.toggle_disguise(); await wait(.5)
	P.stance(true, false); await intake()
