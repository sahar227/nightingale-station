extends "res://dev/sim.gd"
## honest full run, average player: crouch-walks the shown route, freezes when a meter rises, runs to the nearest locker or away when spotted, waits for calm
signal never
func lm(k, v): G.set_meta(k, v)
func hot() -> bool: return G.guards.any(func(g): return g.state == "alert" or g.state in ["curious", "search"] and g.global_position.distance_to(P.global_position) < 14 or g.aware > .3 and g.sees > 0)
func smart_step(q: Vector3) -> int: # 1 arrived, 0 timeout, 2 trouble
	for k in 60 * 10:
		if P.dead: await never
		if G.guards.any(func(g): return g.state == "alert") or G.phase == "alert": P.bot_dir = Vector3.ZERO; return 2
		var v: Vector3 = q - P.global_position; v.y = 0
		if v.length() < .4: return 1
		var near: bool = G.guards.any(func(g): return g.state not in ["down", "sleep"] and (g.aware > .25 and g.sees > 0 or g.global_position.distance_to(P.global_position) < 6.5 and g.fwd().dot(P.global_position - g.global_position) > 0))
		var cam: bool = false
		for c in get_tree().get_nodes_in_group("cctv"): cam = cam or c.aware > .05
		P.bot_dir = Vector3.ZERO if near and k < 60 * 8 else v.normalized(); await get_tree().physics_frame
	return 0
func flee():
	lm("flee", G.get_meta("flee", 0) + 1); var best = null; var bd := 22.0
	for l in G.level.lockers:
		var p := path(P.global_position, l.stand); if p.size() == 0 or p[-1].distance_to(l.stand) > 1.5: continue
		var L := 0.0; for i in range(1, p.size()): L += p[i].distance_to(p[i - 1])
		if L < bd: bd = L; best = l
	P.stance(false, false); P.bot_sprint = true
	if best != null:
		for w in path(P.global_position, best.stand): if not P.dead: await step_to(w, .5, 5)
		P._find_target(); if P.prompt.contains("Hide"): P.interact()
	else:
		var th = G.last_known; var c: Vector3 = P.global_position; for k in 8: var q: Vector3 = P.global_position + Vector3(cos(k * TAU / 8), 0, sin(k * TAU / 8)) * 14; var pp := path(P.global_position, q); if pp.size() and pp[-1].distance_to(th) > c.distance_to(th): c = pp[-1]
		for w in path(P.global_position, c): if not P.dead: await step_to(w, .5, 5)
	P.bot_sprint = false; P.bot_dir = Vector3.ZERO; if P.hidden == null: P.stance(true, false)
	await until(func(): return P.dead or G.phase == "calm" and G.guards.all(func(g): return g.state not in ["alert", "search", "curious"]), 60)
	if P.dead: await never
	if P.hidden != null: P._find_target(); P.interact(); await wait(.3)
	P.stance(true, false)
var tdead := false
func _physics_process(_d):
	if P == null or not is_instance_valid(P): return
	if int(G.stats.time / 60) > G.get_meta('mn', 0): lm('mn', int(G.stats.time / 60)); print('   ..t=%.0f cp%d at %s phase %s hp %d hidden %s alerts %d deaths %d' % [G.stats.time, G.checkpoint, P.global_position.snapped(Vector3.ONE), G.phase, P.hp, P.hidden != null, G.stats.alerts, G.stats.rewinds])
	if P.dead and not tdead:
		tdead = true; var src: Array = G.guards.filter(func(g): return g.state == "alert").map(func(g): return "%.0fm" % g.global_position.distance_to(P.global_position)); print("  DEATH %d t=%.0f cp%d at %s, alerted guards %s, listener %s, %.0f s after respawn, safe_pos %s" % [G.stats.rewinds, G.stats.time, G.checkpoint, P.global_position.snapped(Vector3.ONE), src, G.listener.state if is_instance_valid(G.listener) else "", G.stats.time - G.get_meta("rs", 0.0), G.safe_pos])
func play():
	if not G.has_meta("run"): lm("run", 0)
	if OS.get_environment("PTCP0") != "" and not G.has_meta("c0"): lm("c0", 1); G.checkpoint = int(OS.get_environment("PTCP0")); get_tree().reload_current_scene(); await never
	start(); lm("rs", G.stats.time); P.stance(true, false); print("  spawn cp%d at %s t=%.0f" % [G.checkpoint, P.global_position.snapped(Vector3.ONE), G.stats.time]); await wait(.8)
	for k in 200:
		if P.dead: await never
		var g = G.goal_pos()
		if M.choir_t or g == null: break
		if G.phase == "alert" or G.guards.any(func(x): return x.state == "alert"): await flee(); continue
		if G.checkpoint == 1 and P.global_position.distance_to(Vector3(14, 0, 9)) < 1.6:
			if G.level.grille.on: P.stance(true, false); P.facing = PI; await step_to(Vector3(14, 0, 8.9), .2, 3); P._find_target(); P.interact(); await wait(1.4)
			P.stance(false, true); await wait(.4); await step_to(Vector3(14, 0, 6.0), .3, 8); P.stance(true, false); continue
		if G.checkpoint == 4: P.bot_dir = Vector3(0, 0, -1); await wait(1); continue
		var pt := path(P.global_position, g); var i := 0
		for w in pt:
			var r := await smart_step(w); if r != 1: break
	print("RUN: end=%s cp%d time %.0f deaths %d alerts %d seen %d flees %d" % [M.choir_t, G.checkpoint, G.stats.time, G.stats.rewinds, G.stats.alerts, G.stats.seen, G.get_meta("flee", 0)])
	if not M.choir_t: return
	G.new_game(); lm("mn", 0); lm("flee", 0); lm("run", G.get_meta("run") + 1); get_tree().reload_current_scene(); await never
