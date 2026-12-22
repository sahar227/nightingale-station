extends "res://dev/pt/fair7.gd"
## cost of a death: follow the route, die on purpose every ~22 s, see where you come back and whether it is safe
func plen(a: Vector3, b: Vector3) -> float:
	var p := path(a, b); var L := 0.0; for i in range(1, p.size()): L += p[i].distance_to(p[i - 1])
	return L
func play():
	start(); P.stance(true, false); var i: int = G.get_meta("n", 0)
	if i == 0:
		var q := [Vector3(0, 0, 45), Vector3(14, 0, 9), Vector3(-4, 0, -21), Vector3(0, 0, -56.5)]; for k in 4: print("  checkpoint %d -> %d: %.0f m, %.0f s crouched" % [k, k + 1, plen(M.SPAWN[k], q[k]), plen(M.SPAWN[k], q[k]) / 1.75])
	if G.has_meta("dp"):
		var dp: Vector3 = G.get_meta("dp"); var sp: Vector3 = P.global_position; var t0: float = G.time; var trouble := "none in 8 s"
		while G.time - t0 < 8 and not P.dead:
			await get_tree().physics_frame
			if G.phase == "alert" or G.guards.any(func(g): return g.state == "alert" or g.state == "curious"): trouble = "%.1f s" % (G.time - t0); break
		print("died cp%d %s -> back at cp%d %s: lost %.0f m (%.0f s crouched), noticed standing still there: %s" % [G.get_meta("dc"), dp.snapped(Vector3.ONE), G.checkpoint, sp.snapped(Vector3.ONE * .1), plen(sp, dp), plen(sp, dp) / 1.75, trouble]); if P.dead: await never
	var t1: float = G.time + 16 + (i * 7) % 13; var goer := func(): 
		for k in 30:
			var g = G.goal_pos(); if g == null or not is_inside_tree(): return
			if G.checkpoint == 1 and P.global_position.distance_to(Vector3(14, 0, 9)) < 1.6: await tp(Vector3(14, .1, 5.5))
			else: await walk(g)
	goer.call(); await until(func(): return G.time > t1 or M.choir_t, 60); G.set_meta("dp", P.global_position); G.set_meta("dc", G.checkpoint); G.set_meta("n", i + 1); P.hurt(900, P.global_position + Vector3(0, 0, 1)); await never
