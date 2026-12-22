extends "res://dev/sim.gd"
## shared helpers for the fun/variety bots
var tag := "?"; var t_start := 0.0; var last_cp := -1; var marks: Array = []; var near_t := 0.0; var aware_t := 0.0; var amax := 0.0; var used := {}; var hpmin := 100.0; var live := false; var vt := 0.0; var hides := 0; var ph := "calm"; var dd := false
func _nr(): var l: Array = G.guards.filter(func(g): return g.global_position.distance_to(P.global_position) < 22); return l.map(func(g): return [g.voice, g.state, int(g.global_position.distance_to(P.global_position))])
func use(n: String): used[n] = used.get(n, 0) + 1
func open(name_: String):
	tag = name_
	if not G.has_meta("run"): G.set_meta("run", 0)
	seed(1000 + int(G.get_meta("run")) * 77 + G.stats.rewinds); start(); live = true
	if G.stats.rewinds: print("    respawn cp", G.checkpoint, " at ", P.global_position.snapped(Vector3.ONE * .1), " t=", snappedf(G.stats.time, 1))
func _physics_process(dt):
	if not live or not is_instance_valid(P): return
	hpmin = minf(hpmin, P.hp)
	if G.phase != ph: ph = G.phase; if ph == "alert" and OS.get_environment("Q") == "": print("    ALERT t=%d at %s cp%d near=%s" % [G.stats.time, P.global_position.snapped(Vector3.ONE), G.checkpoint, _nr()])
	if P.dead and not dd: dd = true; print("    DEATH t=%d at %s cp%d near=%s listener=%s" % [G.stats.time, P.global_position.snapped(Vector3.ONE), G.checkpoint, _nr(), G.listener.state])
	if G.stats.time > vt and OS.get_environment("V") != "": vt = G.stats.time + float(OS.get_environment("V")); print("    .. t=%d rt=%d pos=%s hp=%d ph=%s guards=%s" % [G.stats.time, Time.get_ticks_msec() / 1000, P.global_position.snapped(Vector3.ONE * .1), P.hp, G.phase, G.guards.map(func(x): return [x.state, snappedf(x.aware, .01), x.global_position.snapped(Vector3.ONE)])])
	var m := 0.0
	for g in G.guards: if g.state != "down": m = maxf(m, g.aware)
	amax = maxf(amax, m)
	if m > .3: aware_t += dt
	if G.checkpoint != last_cp: last_cp = G.checkpoint; marks.append("cp%d@%d" % [last_cp, int(G.stats.time)])
func done(ok: bool):
	live = false; print("RUN %s #%d easy=%s ok=%s time=%d alerts=%d seen=%d deaths=%d kos=%d hpmin=%d aware_s=%d hides=%d darts=%d coins=%d tapes=%s rank=%s used=%s %s" % [tag, G.get_meta("run"), G.easy, ok, G.stats.time, G.stats.alerts, G.stats.seen, G.stats.rewinds, G.stats.kos, hpmin, aware_t, hides, G.darts, G.coins, G.tapes, G.rank(), used, " ".join(marks)])
func again(n: int):
	var r: int = G.get_meta("run") + 1; G.set_meta("run", r)
	if r >= n: get_tree().quit(); await until(func(): return false, 99)
	G.new_game(); G.started = false; get_tree().reload_current_scene()
	while true: await Engine.get_main_loop().physics_frame
func fast(k := 8): Engine.time_scale = k; Engine.physics_ticks_per_second = 60 * k; Engine.max_physics_steps_per_frame = 60
func aim_at(p: Vector3, t := .5):
	var e: float = G.time + t
	while G.time < e:
		var v: Vector3 = p - P.cam.global_position; P.yaw = atan2(-v.x, -v.z); P.pitch = clampf(asin(v.normalized().y), -1.2, .9); await get_tree().physics_frame
func shoot(g) -> bool:
	P.tool = 0; P.bot_aim = true; P.bot_dir = Vector3.ZERO; await aim_at(g.global_position + Vector3.UP * 1.62, .5)
	var n: int = G.darts; P.use_tool(); P.bot_aim = false; use("dart"); await wait(.3); return g.state == "down"
func coin(p: Vector3):
	P.tool = 1; P.bot_dir = Vector3.ZERO; var v: Vector3 = p - P.global_position; P.yaw = atan2(-v.x, -v.z); P.pitch = clampf(-.5 + v.length() * .045, -.8, .25); await wait(.2); P.use_tool(); use("coin")
func rec(kind: String, t: float) -> bool: P.bot_rec = true; var r := await until(func(): return kind in G.tapes, t); P.bot_rec = false; use("rec"); return r
func tape(kind: String) -> bool:
	if not kind in G.tapes: return false
	G.tape_i = G.tapes.find(kind); P.play_tape(); use("tape_" + kind); return true
func danger() -> float:
	var m := 0.0
	for g in G.guards:
		if g.state in ["down", "sleep"]: continue
		var v: Vector3 = P.global_position - g.global_position; var d := v.length()
		if d < 15 and g.fwd().angle_to(v) < 1.0 and g.ray(g.global_position + Vector3.UP * 1.6, P.global_position + Vector3.UP * .6).is_empty(): m = maxf(m, 1.0 - d / 16.0)
	return m
func seen_from(q: Vector3) -> bool:
	for g in G.guards:
		if g.state in ["down", "sleep"] or g.global_position.distance_to(q) > 22: continue
		if g.ray(g.global_position + Vector3.UP * 1.6, q + Vector3.UP * .6).is_empty(): return true
	return false
func hide_spot():
	var best = null; var bc := 99.0; var mp: RID = P.get_world_3d().navigation_map
	for k in 36:
		var a := k * TAU / 12; var q := NavigationServer3D.map_get_closest_point(mp, P.global_position + Vector3(cos(a), 0, sin(a)) * (2.0 + 3.0 * (k / 12)))
		if absf(q.y - P.global_position.y) > .6 or seen_from(q): continue
		var L := path(P.global_position, q); var c := 0.0
		for i in range(1, L.size()): c += L[i].distance_to(L[i - 1])
		for g in G.guards: if g.state not in ["down", "sleep"]: c += maxf(0, 7 - g.global_position.distance_to(q)) * 1.5
		if c < bc: bc = c; best = q
	return best
func duck_away():
	hides += 1; var h = hide_spot(); var hot: bool = G.phase != "calm"
	if h == null: P.bot_dir = Vector3.ZERO; await wait(.3); return
	if hot: P.stance(false, false); P.bot_sprint = true
	for w in path(P.global_position, h): await step_to(w, .35, 3)
	P.bot_sprint = false; P.stance(true, false); await wait(.6)
	await until(func(): return seen_from(P.global_position) or P.dead or G.phase == "calm" and G.guards.all(func(g): return g.state in ["down", "sleep"] or g.aware < .1), 12)
## crouch walk; ducks out of sight when a guard looks this way
func sneak(q: Vector3, tol := .6, t := 150.0) -> bool:
	var e: float = G.time + t
	while G.time < e:
		if P.dead: await wait(20)
		var L := path(P.global_position, q)
		if L.size() < 2 or Vector2(P.global_position.x - q.x, P.global_position.z - q.z).length() < tol + .4: P.bot_dir = Vector3.ZERO; return true
		var a := 0.0
		for g in G.guards: if g.state != "down": a = maxf(a, g.aware)
		if a > .12 or danger() > .25 or G.phase != "calm": await duck_away(); if G.phase == "calm" and a < .1: await wait(.3)
		var k := 1; while k < L.size() - 1 and Vector2(L[k].x - P.global_position.x, L[k].z - P.global_position.z).length() < .35: k += 1
		await step_to(L[k], .3, .35)
	return false
func intake():
	await walk(Vector3(14, 0, 9), .4)
	if G.level.grille.on: P.facing = PI; await step_to(Vector3(14, 0, 8.9), .2, 3); P._find_target(); P.interact(); await wait(1.4)
	P.stance(false, true); await wait(.4); await step_to(Vector3(14, 0, 6.0), .3, 8); P.stance(true, false)
func lead_out(f := false): # courtyard + tower
	P.stance(not f, false); await walk(Vector3(-4, 0, -23.5)); await walk(Vector3(-.6, 0, -57)); await tower()
func tower(): P.bot_dir = Vector3(0, 0, -1); await until(func(): return M.choir_t, 5); P.bot_dir = Vector3.ZERO
