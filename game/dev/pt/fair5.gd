extends "res://dev/sim.gd"
## warnings: dog, cameras, lightning, uncovered hold-up, body
func calm(g, p: Vector3, f: float):
	G.phase = "calm"; G.phase_t = 0; g.state = "patrol"; g.route = []; g.aware = 0; g.sees = 0; g._los = false; g.call_t = 0; g.dazed = 0; g.vend = null; g.drink_cd = 9999; g.wait_t = 0; g.stage = 0; g.velocity = Vector3.ZERO; g.global_position = p; g.home = p; g.home_f = f; g.facing = f; g.look_dir = null; g.goto(p); P.hp = 100; P.bot_dir = Vector3.ZERO
func sn(x): return snappedf(x, .1)
func play():
	start(); G._radio_q.clear(); G.checkpoint = 2; G.weather.state = "wait"; G.weather.t = 99999
	var h = G.guards.filter(func(g): return g.handler)[0]; var o = G.guards[1]; var dog = G.dog
	for i in range(G.guards.size() - 1, -1, -1): var g = G.guards[i]; if g != h and g != o: G.guards.remove_at(i); g.queue_free()
	if is_instance_valid(G.listener): G.listener.queue_free(); G.listener = null
	h.whistle_t = 9999; calm(h, Vector3(26, .1, 40), 0); calm(o, Vector3(-24, .1, 12), PI)
	for mode in ["still", "walkoff", "runoff", "crouchoff", "hidewall"]:
		for d in [4.0, 7.0]:
			G.phase = "calm"; for g in [h, o]: g.state = "patrol"; g.aware = 0; g.call_t = 0
			var p := Vector3(9.5, .1, 38); P.stance(mode == "crouchoff", false); await tp(p + Vector3(0, 0, 14)); dog.state = "sniff"; dog.st = 99; dog.aware = 0; dog.global_position = p - Vector3(0, 0, d); dog.tgt = dog.global_position; dog.facing = 0; dog.velocity = Vector3.ZERO; await tp(p); var t0: float = G.time; var w := -1.0; var a := -1.0
			while G.time - t0 < 12:
				await get_tree().physics_frame; var t: float = G.time - t0
				if dog.state == "warn" and w < 0: w = t
				if w >= 0 and t > w + .5 and mode != "still": P.bot_sprint = mode in ["runoff", "hidewall"]; P.bot_dir = Vector3(0, 0, 1) if mode != "hidewall" else Vector3(1, 0, 0)
				if G.phase == "alert": a = t; break
				if w >= 0 and dog.state == "heel": break
			P.bot_dir = Vector3.ZERO; P.bot_sprint = false
			print("DOG %-9s %dm exp %.2f: warn at %.1f, alarm at %.1f, dist at end %.1f" % [mode, d, P.exposure, w, a, dog.global_position.distance_to(P.global_position)])
	dog.global_position = Vector3(26, .1, 44); dog.queue_free(); G.dog = null; P.stance(false, false)
	# hold-up let go
	for k in 2:
		calm(h, Vector3(26, .1, 40), 0); calm(o, Vector3(.8, .1, 20), 0.0); await tp(Vector3(.8, .1, 17.0)); P.facing = 0; P.bot_aim = true; await until(func(): return o.state == "held", 4); await wait(.5); P.bot_aim = false; var t0: float = G.time
		await until(func(): return o.state == "alert", 9); var t1: float = G.time - t0; await until(func(): return G.phase == "alert", 9); var t2: float = G.time - t0; await until(func(): return P.hp < 100, 9); print("HOLDUP uncovered: shouts %.1f alarm %.1f hit %.1f" % [t1, t2, G.time - t0]); P.bot_aim = false
	# another guard sees the hold-up
	calm(o, Vector3(.8, .1, 20), 0.0); calm(h, Vector3(.8, .1, 31), PI); h.aware = 0; await tp(Vector3(.8, .1, 17.0)); P.facing = 0; P.bot_aim = true; await until(func(): return o.state == "held", 4); var t3: float = G.time; await until(func(): return h.state == "alert" or G.phase == "alert", 9); print("HOLDUP witnessed at 11 m: shout after %.2f" % (G.time - t3)); P.bot_aim = false
	# body
	calm(o, Vector3(.8, .1, 20), 0.0); await tp(Vector3(20, .1, 46)); calm(h, Vector3(.8, .1, 40), PI); await wait(.3); o.taken(P); h.global_position = Vector3(.8, .1, 30); h.home = h.global_position; h.goto(h.home); var t4: float = G.time; var T := {}
	await until(func(): return h.state == "wakebody", 20); T.found = sn(G.time - t4); await until(func(): return o.state != "down", 20); T.woken = sn(G.time - t4); T.phase = G.phase; await until(func(): return G.phase == "calm", 60); T.calm = sn(G.time - t4); print("BODY ", T)
	# lightning in the dark
	G.lights = []
	for s in ["stand", "crouch"]:
		for d in [6.0, 10.0, 14.0]:
			calm(h, Vector3(26, .1, 40), 0); calm(o, Vector3(.8, .1, 12), 0.0); P.stance(s == "crouch", false); await tp(Vector3(.8, .1, 12 + d)); await wait(.5); calm(o, Vector3(.8, .1, 12), 0.0); await wait(.1); var a0: float = o.aware; G.weather.strike(); var pk := 0.0; var ps := ""; var ex := 0.0; var dur := 0.0
			for k in 60 * 3: await get_tree().physics_frame; pk = maxf(pk, o.aware); ex = maxf(ex, P.exposure); dur += float(P.exposure > .3) / 60; if o.state != "patrol": ps = o.state
			G.weather.state = "wait"; G.weather.t = 99999; G.weather.masking = false; print("FLASH %s %dm: aware %.2f -> %.2f %s, exposure peak %.2f, above .3 for %.1f s" % [s, d, a0, pk, ps, ex, dur])
	# cameras: crouch-walk or walk through each beam at random times, no guards
	for g in G.guards.duplicate(): G.guards.erase(g); g.queue_free()
	for s in ["crouch", "walk", "run"]:
		var n := 0; var bt: Array = []; var N := 6
		for k in N:
			G.phase = "calm"; for c in get_tree().get_nodes_in_group("cctv"): c.aware = 0
			P.stance(s == "crouch", false); P.bot_sprint = s == "run"; await tp(Vector3(-1.5, .1, -12)); await wait(randf() * 11); G.phase = "calm"; for c in get_tree().get_nodes_in_group("cctv"): c.aware = 0
			var t0: float = G.time; var W := {"b": -1.0, "a": -1.0}; var f := func():
				for c in get_tree().get_nodes_in_group("cctv"): if c.aware > .1 and W.b < 0: W.b = G.time - t0
				if G.phase == "alert" and W.a < 0: W.a = G.time - t0
			get_tree().physics_frame.connect(f); await step_to(Vector3(-1.5, 0, -17), .4, 9); await step_to(Vector3(-4, 0, -20), .4, 9); await step_to(Vector3(-4, 0, -24), .4, 9); get_tree().physics_frame.disconnect(f)
			if W.a >= 0: n += 1; bt.append(sn(W.a - W.b))
		print("CAMERA %s to courtyard: %d/%d crossings raise the alarm, beep-to-alarm %s" % [s, n, N, bt])
