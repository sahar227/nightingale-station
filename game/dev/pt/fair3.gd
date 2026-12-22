extends "res://dev/sim.gd"
## respawn safety: load every checkpoint, do nothing (mode still) or crouch-walk on (mode go); PTCP=list of cp, PTMODE
signal never
var W := float(OS.get_environment("PTW")) if OS.has_environment("PTW") else 40.0
func play():
	var cps := OS.get_environment("PTCP").split(","); var i: int = G.get_meta("i", 0)
	if G.get_meta("fresh", true) or not G.has_meta("i"):
		if i >= cps.size(): return
		G.set_meta("i", i); G.set_meta("fresh", false); G.checkpoint = int(cps[i]); G.safe_pos = null; G.stats.alerts = 0; get_tree().reload_current_scene(); await never; return
	start(); var cp: int = G.checkpoint; var t0: float = G.time; var T := {}; var ma := 0.0; var md := 99.0; var from: Vector3 = P.global_position; var md_t := 0.0; var cam := 0.0
	if OS.get_environment("PTGO") != "": go(cp)
	while G.time - t0 < W and not P.dead:
		await get_tree().physics_frame
		for k in get_tree().get_nodes_in_group("cctv"): cam = maxf(cam, k.aware)
		var t: float = snappedf(G.time - t0, .1)
		for g in G.guards:
			if g.state == "sleep": continue
			ma = maxf(ma, g.aware); var d: float = g.global_position.distance_to(P.global_position); if d < md: md = d; md_t = t
			if g.state == "curious" and not T.has("huh"): T.huh = t
			if g.state == "alert" and not T.has("shout"): T.shout = t
		if is_instance_valid(G.listener):
			if G.listener.state == "grab" and not T.has("grab"): T.grab = t
			if cp >= 3: var d: float = G.listener.global_position.distance_to(P.global_position); if d < md: md = d; md_t = t
		if G.phase == "alert" and not T.has("alarm"): T.alarm = t
		if P.hp < 100 and not T.has("hit"): T.hit = t
	if P.dead: T.dead = snappedf(G.time - t0, .1)
	T["cam"] = snappedf(cam, .01)
	print("spawn cp%d at %s: %s  max aware %.2f  nearest enemy %.1f m at %.1fs" % [cp, from.snapped(Vector3.ONE * .1), T, ma, md, md_t])
	G.set_meta("i", i + 1); G.set_meta("fresh", true); G.checkpoint = 0
	if i + 1 >= cps.size(): return
	get_tree().reload_current_scene(); await never

func go(cp: int):
	await wait(.8); P.stance(true, false)
	for q in {0: [Vector3(0, 0, 44)], 1: [Vector3(14, 0, 9.4)], 2: [Vector3(-4, 0, -24)], 3: [Vector3(-4, 0, -25), Vector3(0, 0, -57)], 4: [Vector3(0, 0, -60)]}[cp]: await walk(q)
