extends "res://dev/sim.gd"
## the Listener, cargo, and camera timing
var L
signal never
func sn(x): return snappedf(x, .1)
func one(mode: String, d: float):
	if P.dead: return
	L.state = "wander"; L.st = 0; L.hum_t = 99; L.scan_t = 99 if mode != "scanwalk" else 2.0; G.grab_grace = 0; P.hp = 100; P.hurt_t = 9; P.lock = 0; P.bot_dir = Vector3.ZERO; P.bot_sprint = false; P.stance(false, false)
	var o := Vector3(3, -.2, -31); await tp(o); P.velocity = Vector3.ZERO; L.global_position = Vector3(3, -.2, -31 - d); L.goto(L.global_position + Vector3(0, 0, -.5)); L.ri = 0; await wait(.1); L.state = "wander"; P.hp = 100
	var t0: float = G.time; var T := {}; var md := 99.0
	if mode in ["still", "crouchoff", "runoff", "walkoff"]: G.noise(P.global_position, 20, "step", null); 
	if mode == "crouchoff": P.stance(true, false)
	while G.time - t0 < 14 and not P.dead:
		await get_tree().physics_frame; var t: float = G.time - t0; md = minf(md, L.global_position.distance_to(P.global_position))
		if mode in ["crouchoff", "runoff", "walkoff"] and t > .7: P.bot_sprint = mode == "runoff"; P.bot_dir = Vector3(-1, 0, 0) if P.global_position.x > -9 else Vector3.ZERO
		if mode.begins_with("pass"): P.stance(mode == "passcrouch", false); P.bot_dir = Vector3(0, 0, -1) if P.global_position.z > -31 - d - 8 else Vector3.ZERO; P.global_position.x = 3 + 3.0
		if L.state == "hunt" and not T.has("roar"): T.roar = sn(t)
		if L.state == "grab" and not T.has("grab"): T.grab = sn(t)
		if P.hp < 100 and not T.has("hurt"): T.hurt = sn(t); T.hp = int(P.hp); if P.hp < 0: break
	print("LISTENER %-9s %2dm: %s closest %.1f %s" % [mode, d, T, md, "DIED" if P.dead else "survived"])
	P.bot_dir = Vector3.ZERO
func play():
	start(); G._radio_q.clear(); G.weather.state = "wait"; G.weather.t = 99999; for g in G.guards.duplicate(): G.guards.erase(g); g.queue_free()
	G.dog.queue_free(); G.dog = null; L = G.listener; G.checkpoint = 3
	if not G.has_meta("k"): G.set_meta("k", 0)
	var list := [] if OS.get_environment("PTCAM") != "" else [["still", 12.0], ["crouchoff", 6.0], ["crouchoff", 12.0], ["walkoff", 6.0], ["walkoff", 12.0], ["runoff", 6.0], ["runoff", 12.0]]
	while G.get_meta("k") < list.size():
		var q = list[G.get_meta("k")]; G.set_meta("k", G.get_meta("k") + 1)
		if q[0] == "cargo": P.hp = 100; L.global_position = Vector3(15, 0, -50); await tp(Vector3(-1.6, -.2, -35.0)); G.level.drop_hook(); var t0: float = G.time; await until(func(): return P.dead, 4); print("CARGO at 1.5 m: dead=%s after %.1f s; lever is %.1f m away" % [P.dead, G.time - t0, Vector2(12.2, 3.5).length()]); G.set_meta("k", 99); await wait(9)
		await one(q[0], q[1])
		if P.dead: await never
	if G.get_meta("k") == 99: G.set_meta("k", 100)
	# camera window: start at evenly spaced phases of the sweep
	L.state = "lull"; L.st = 9999; G.checkpoint = 2; var per := TAU / .55
	for s in (["west"] if OS.get_environment("PTCAM") != "" else ["crouch", "run"]):
		var r := ""
		for k in 10:
			await tp(Vector3(-1.5, .1, -13) if s != "west" else Vector3(-9.5, .1, -19.5)); P.stance(s != "run", false); P.bot_sprint = s == "run"; await until(func(): return absf(fposmod(G.time, per) - per * k / 10) < .06, 13); G.phase = "calm"
			for c in get_tree().get_nodes_in_group("cctv"): c.aware = 0
			if s != "west": await step_to(Vector3(-1.5, 0, -17), .4, 9)
			await step_to(Vector3(-4, 0, -20), .4, 9); await step_to(Vector3(-4, 0, -24), .4, 9); r += "X" if G.phase == "alert" else "."
		print("CAMERA window %s, 10 start phases: %s" % [s, r])
