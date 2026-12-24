extends "res://dev/sim.gd"
## Beginner bots. WHO=walk|run|careful|panic|wander|shoot, repeats full runs until the wall clock runs out.
const BO := [Vector2(-4, -22.4), Vector2(-4, -25.5), Vector2(-5, -26.2), Vector2(-9.5, -28.8), Vector2(-11, -29.6), Vector2(-13.6, -34), Vector2(-14, -35.4), Vector2(-13.6, -41), Vector2(-12.8, -42.6), Vector2(-9.5, -47), Vector2(-8, -48.2), Vector2(-3.6, -51.8), Vector2(-2.4, -52.8), Vector2(-.6, -57)]
var R: Dictionary; var who := ""; var react := .5; var hist: Array = []; var pts: Array = []; var pt_t := 0.0
var mode := "go"; var mt := 0.0; var dest = null; var look_t := 9.0; var impatience := 0.0; var ignore_t := 0.0; var side: Array = []; var side_cp := -1
var lastp := Vector3.ZERO; var still := 0.0; var nudge := 0.0; var nd := Vector3.ZERO; var hp0 := 100.0; var al0 := 0; var ph := "calm"; var calls := false; var aim_t := -1.0; var tipn := 0; var err := 0.0; var err_t := 0.0; var grille_t := -1.0; var died := false; var rec = null; var tipshown := ""; var lstate := ""
func sec() -> String:
	var p: Vector3 = P.global_position
	match G.checkpoint:
		0: return "dock"
		1: return "yard"
		2: return "barracks" if p.x > 5.9 and p.z > -4 else "hall"
		3: return "court"
	return "tower"
func S() -> Dictionary:
	var s := sec()
	if not R.s.has(s): R.s[s] = {"t": 0.0, "al": 0, "dmg": 0.0, "dead": 0, "huh": 0, "call": 0, "wait": 0.0, "near": 0.0, "stuck": 0}; R.order.append(s)
	return R.s[s]
func ev(t: String): R.ev.append("%d %s %s: %s" % [int(G.stats.time), sec(), P.global_position.snapped(Vector3.ONE), t])
func flat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)
func nm(p: Vector3) -> Vector3: return NavigationServer3D.map_get_closest_point(P.get_world_3d().navigation_map, p)
func clear(a: Vector3, b: Vector3) -> bool: return P.ray(a + Vector3.UP * 1.4, b + Vector3.UP * .9).is_empty()
func route_to(q: Vector3) -> Array:
	var o: Array = []
	for v in path(P.global_position, q): o.append(flat(v))
	if o.size(): o.pop_front()
	return o
func goal_route() -> Array:
	var p: Vector3 = P.global_position; var g = gg()
	if g == null: return []
	if G.checkpoint == 3 and p.z > -22: return route_to(Vector3(-4, 0, -24.5))   # a person uses the door, whatever the dots say
	if G.checkpoint == 3:
		var bi := 0; var q := Vector2(p.x, p.z); var o: Array = []
		for i in BO.size(): if BO[i].distance_to(q) < BO[bi].distance_to(q): bi = i
		if BO[bi].distance_to(q) < .7: bi += 1
		elif bi % 2 == 0 and bi < 13: bi += 1
		for i in range(mini(bi, 13), 14): o.append(Vector3(BO[i].x, 0, BO[i].y))
		return o
	return route_to(g)
func rem() -> float:
	var l := 0.0; var a := flat(P.global_position)
	for q in goal_route(): l += a.distance_to(q); a = q
	return l + [400, 300, 200, 100, 0][G.checkpoint]
func snap() -> Dictionary:
	var gs: Array = []; var rng := 13.0 if G.is_indoors(P.global_position) else 21.0
	for g in G.guards:
		if g.state in ["down", "sleep"]: continue
		var d: float = g.global_position.distance_to(P.global_position)
		if d < rng or g.aware > .1 and d < 40: gs.append({"g": g, "p": g.global_position, "f": g.fwd(), "st": g.state, "a": g.aware, "d": d, "call": g.call_t > 0})
	return {"t": G.time, "g": gs, "ph": G.phase, "hp": P.hp, "ls": G.listener.state if is_instance_valid(G.listener) else "", "lp": G.listener.global_position if is_instance_valid(G.listener) else Vector3.ONE * 99}
func in_cone(s: Dictionary, q: Vector3) -> bool:
	for g in s.g:
		var v := flat(q - g.p)
		if v.length() < 9.5 and (v.length() < 1.5 or g.f.angle_to(v) < .9) and clear(g.p, q): return true
	if G.power and G.is_indoors(q): for k in get_tree().get_nodes_in_group("cctv"):
		if k.alive:
			var v := flat(q - k.global_position); if v.length() < 10 and flat(k.model.global_basis.z).angle_to(v) < .45 and clear(k.global_position - Vector3.UP, q): return true
	return false
func ahead(m: float) -> Vector3:
	var a := flat(P.global_position)
	for q in pts:
		var L := a.distance_to(q)
		if L >= m: return a.move_toward(q, m)
		m -= L; a = q
	return a
var hs_t := -9.0
func hide_spot(from: Vector3, lo: float, hi: float, cover := true):
	if G.time - hs_t < .7: return null
	hs_t = G.time
	var best = null; var bs := 1e9; var p: Vector3 = P.global_position; var away := flat(p - from).normalized()
	for i in 14:
		var a := i * TAU / 14; var q := nm(p + Vector3(cos(a), 0, sin(a)) * randf_range(lo, hi))
		if G.is_indoors(q) != G.is_indoors(p) or absf(q.y - p.y) > 1: continue
		var pl := route_to(q); var L := 0.0; var b := flat(p); for w in pl: L += b.distance_to(w); b = w
		if L > hi * 2: continue
		var sc: float = L - flat(q - p).normalized().dot(away) * 6 + (25 if cover and clear(from, q) else 0)
		if sc < bs: bs = sc; best = q
	return best
func setm(m: String, t: float, d = null): mode = m; mt = t; dest = d; pts = route_to(d) if d != null else []
func want(c: bool): if P.crouch != c and not P.prone and not P.busy() and P.hidden == null and not P.disguised: P.toggle_crouch()

## the marked goal, plus the switchboard, which these bots would otherwise walk past
func gg():
	if G.checkpoint == 2 and G.pair_posted() and not G.boxed(P.global_position) and P.global_position.y < 4:
		var b: Vector3 = G.level.BOARD + Vector3(0, 0, .4); if P.global_position.distance_to(b) < 1.3 and not M._paging: if G.tapes.is_empty(): G.add_tape("clear", "g1_clear")
		if P.global_position.distance_to(b) < 1.3 and not M._paging: if G.tape_audio.get("come", "") != "s_order1": G.add_tape("come", "s_order1")
		if P.global_position.distance_to(b) < 1.3 and not M._paging: G.tape_i = G.tapes.find("come"); M.page()
		return b
	return G.goal_pos()
func play():
	who = OS.get_environment("WHO"); if who == "": who = "careful"
	Engine.time_scale = 8; Engine.physics_ticks_per_second = 480; Engine.max_physics_steps_per_frame = 80
	if not G.has_meta("R"): G.new_game(); G.set_meta("R", {"s": {}, "order": [], "ev": [], "rec": [], "lost": null, "tips": {}, "maxq": 0})
	R = G.get_meta("R"); start(); react = randf_range(.35, .8); hp0 = P.hp; al0 = G.stats.alerts; ph = G.phase; tipn = G.tips.size()
	if G.checkpoint == 0 and G.stats.time < 1: look_t = 0; setm("pause", 7.0)   # reads the first card, tries the mouse
	else: setm("pause", 1.5)
	while true:
		await get_tree().physics_frame
		if Time.get_ticks_msec() > 68000: report("TIMEOUT"); return
		if P.dead:
			P.bot_dir = Vector3.ZERO
			if not died: died = true; S().dead += 1; ev("DEAD ls=%s" % G.listener.state); if R.lost == null: R.lost = [G.stats.time, rem(), "death"]
			continue
		if M.choir_t or G.stats.time > 900: report("DONE" if M.choir_t else "GAVE UP 900s"); await again(); return
		tick(1.0 / 60)
func again():
	G.remove_meta("R"); G.new_game(); G.started = false; var tm := get_tree().create_timer(9999); get_tree().reload_current_scene(); await tm.timeout
func track(dt: float):
	var s := S(); s.t += dt
	if P.hp < hp0 - 1: s.dmg += hp0 - P.hp
	hp0 = P.hp
	if G.guards.any(func(g): return g.state not in ["down", "sleep"] and g.global_position.distance_to(P.global_position) < 14) or G.checkpoint == 3 and G.listener.global_position.distance_to(P.global_position) < 12: s.near += dt
	if mode in ["wait", "hide", "backoff"]: s.wait += dt
	var c: bool = G.guards.any(func(g): return g.call_t > 0)
	if c and not calls: s.call += 1; var cg = G.guards.filter(func(g): return g.call_t > 0)[0]; ev("CALL d=%.0f light=%.2f crouch=%s mode=%s" % [cg.global_position.distance_to(P.global_position), P.exposure, P.crouch, mode])
	calls = c
	if G.stats.alerts > al0:
		al0 = G.stats.alerts; s.al += 1; var cc := get_tree().get_nodes_in_group("cctv").any(func(k): return k.aware >= .59); ev("ALERT%s hp=%d" % [" by camera d=%.0f" % cc_d() if cc else (" by dog" if G.dog.state == "heel" and G.dog._n > 0 and G.dog.global_position.distance_to(P.global_position) < 14 and not G.guards.any(func(g): return g.state == "alert" and g.sees > 0) else ""), P.hp])
		if R.lost == null: R.lost = [G.stats.time, rem(), "alert"]
	if G.listener.state != lstate: lstate = G.listener.state; if lstate in ["hunt", "grab"] and G.checkpoint == 3: ev("listener " + lstate + " d=%.0f" % G.listener.global_position.distance_to(P.global_position))
	if G.stats.seen > R.get("seen", 0): R.seen = G.stats.seen; s.huh += 1; var sg = G.guards.filter(func(g): return g.sees > 0); if sg.size(): ev("NOTICED d=%.0f light=%.2f crouch=%s" % [sg[0].global_position.distance_to(P.global_position), P.exposure, P.crouch])
	if R.lost != null and G.phase == "calm" and Engine.get_physics_frames() % 30 == 0 and rem() <= R.lost[1] - .5: R.rec.append("%s %.0fs" % [R.lost[2], G.stats.time - R.lost[0]]); R.lost = null
	var tq: Array = M.hud.tipq; R.maxq = maxi(R.maxq, tq.size())
	if tq.size() and tq[0].t != tipshown: tipshown = tq[0].t; R.tips[tq[0].t.left(28)] = "%d@%s" % [int(G.stats.time), sec()]; if mode == "go" and who != "run": setm("pause", randf_range(.5, 1.6))
func cc_d() -> float: return get_tree().get_nodes_in_group("cctv").filter(func(k): return k.aware >= .59)[0].global_position.distance_to(P.global_position)
func tick(dt: float):
	if OS.get_environment("TR") != "" and int(G.stats.time / 8) != R.get("tr", -1): R.tr = int(G.stats.time / 8); ev("~ %s mt=%.0f imp=%.0f ph=%s near=%s pts=%s" % [mode, mt, impatience, G.phase, G.guards.map(func(g): return [g.state, int(g.global_position.distance_to(P.global_position)), snappedf(g.aware, .1)]).slice(0, 3), pts[0].snapped(Vector3.ONE) if pts.size() else null])
	track(dt); mt -= dt; look_t -= dt; ignore_t -= dt; nudge -= dt; err_t -= dt; pt_t -= dt
	hist.append(snap()); while hist.size() > 1 and hist[1].t < G.time - react: hist.pop_front()
	var s: Dictionary = hist[0]; var p: Vector3 = P.global_position; P.bot_sprint = false; P.bot_aim = false
	if err_t <= 0: err_t = randf_range(.4, 1.0); err = randfn(0, .12)
	var near = null
	for g in s.g: if near == null or g.d < near.d: near = g
	var hot = null
	for g in s.g: if (g.st == "alert" or g.call) and (hot == null or g.d < hot.d): hot = g
	var noticed: bool = near != null and near.d < 16 and (near.st in ["curious", "search"] or near.a > .4)
	if P.prone and G.checkpoint >= 2 and P.global_position.z < 6.4 and not P.busy():
		P.toggle_crouch(); if P.crouch: want(who in ["careful", "shoot"]); ev("stands up inside")
	# ---- the way in
	if G.checkpoint == 1 and grille(p, dt, hot): return
	if G.checkpoint == 1 and voice(p, dt, hot): return
	if P.hidden != null:
		P.bot_dir = Vector3.ZERO
		if mt <= 0 and (s.ph == "calm" and not noticed or mt < -40): P._find_target(); P.interact(); setm("go", 0)
		return
	# ---- reactions
	if who in ["careful", "wander", "panic", "shoot"] and mode != "flee" and mode != "hide" and (hot != null or s.ph == "alert" and s.hp < 95) and ignore_t <= 0:
		var from: Vector3 = hot.p if hot != null else G.last_known; var q = hide_spot(from, 7, 15, who != "panic"); var best = null
		if who != "panic": for l in G.level.lockers: if l.pos.distance_to(p) < 13 and (best == null or l.pos.distance_to(p) < best.pos.distance_to(p)): best = l
		if best != null and randf() < .5: q = best.pos; ev("runs to locker")
		if q != null: setm("flee", 9, q)
	elif who in ["careful", "wander"] and mode in ["go", "wait"] and noticed and hot == null and ignore_t <= 0:
		var q = hide_spot(near.p, 4, 9); if q != null: setm("backoff", 14, q)
	if G.checkpoint == 3 and s.ls == "hunt" and mode != "flee" and s.lp.distance_to(p) < 14:
		if who == "panic":
			var q = hide_spot(s.lp, 7, 12, false)
			if q != null: setm("flee", 4, q)
		elif who in ["careful", "wander", "shoot"] and mode != "wait": setm("wait", 5)
	if who == "shoot" and mode in ["go", "wait"] and G.darts > 0 and near != null and near.d < 15 and clear(p, near.p) and near.st != "held" and near.g.dazed <= 0:
		if aim_t < 0: aim_t = randf_range(.9, 1.7)
	if aim_t >= 0: shoot(near, dt); return
	match mode:
		"pause": P.bot_dir = Vector3.ZERO; if mt <= 0: setm("go", 0)
		"flee":
			P.bot_sprint = s.ph != "calm" or hot != null; if P.bot_sprint == false: want(true)
			if G.checkpoint == 3: P.bot_sprint = who == "panic"
			if follow(dt, 1.0) or mt <= 0:
				for l in G.level.lockers:
					if who != "panic" and l.pos.distance_to(P.global_position) < 1.75: P._find_target(); if P.prompt.contains("Hide"): P.interact(); setm("hide", 3); return
				if who == "panic": setm("pause", 1.0); ignore_t = 3
				else: setm("hide", 3)
		"hide":
			P.bot_dir = Vector3.ZERO; want(true)
			if hot != null and mt < 2 and hot.d < 16 and clear(hot.p, p):
				var q = hide_spot(hot.p, 7, 14)
				if q != null: setm("flee", 8, q)
			elif s.ph == "calm" and not noticed and mt <= 0 or mt < -30: setm("go", 0)
		"backoff":
			want(true); if follow(dt, .9): P.bot_dir = Vector3.ZERO; if not noticed or mt <= 0: setm("go", 0); ignore_t = 2.0 if noticed else 0.0
			if mt <= -4: setm("go", 0); ignore_t = 5
		"wait":
			P.bot_dir = Vector3.ZERO; want(true); impatience += dt
			if G.checkpoint == 3:
				if mt <= 0 and s.ls not in ["scan", "hunt"]: setm("go", 0)
			elif not in_cone(s, ahead(2.5)) and not in_cone(s, ahead(4.5)) and not in_cone(s, p) and mt <= 0: setm("go", 0)
			elif in_cone(s, p) and near != null and impatience < 25: var q = hide_spot(near.p, 4, 9); if q != null: setm("backoff", 6, q)
			if impatience > 25: impatience = 0; ignore_t = 6; setm("go", 0); ev("lost patience waiting")
		"go": go(s, near, dt)
func go(s: Dictionary, near, dt: float):
	var p: Vector3 = P.global_position
	if look_t <= 0 and who != "run": look_t = randf_range(8, 15); setm("pause", randf_range(.6, 1.8)); return
	if who in ["walk", "panic"]: want(false)
	elif who == "careful": want(G.checkpoint == 3 or near != null and near.d < 18 or "crouch" not in G.tips and false)
	elif who == "shoot": want(near != null)
	elif who == "wander": want(near != null and near.d < 9)
	P.bot_sprint = who == "run"
	if who == "wander" and side_cp != G.checkpoint:
		side_cp = G.checkpoint; side = []
		for i in [3, 4, 3, 3, 0][G.checkpoint]: side.append(nm([Vector3(randf_range(-26, 26), 0, randf_range(47, 60)), Vector3(randf_range(-25, 26), 0, randf_range(11, 42)), Vector3(randf_range(-16, 16), 0, randf_range(-20, 6)), Vector3(randf_range(-18, 18), 0, randf_range(-54, -26)), p][G.checkpoint]))
	if pt_t <= 0 or pts.is_empty():
		pt_t = .5; pts = goal_route()
		if side.size():
			pts = route_to(side[0])
			if flat(p).distance_to(flat(side[0])) < 1.6 or pts.is_empty(): side.pop_front(); setm("pause", randf_range(1, 3)); return
	if ignore_t <= 0:
		if who == "careful" or who == "wander" and randf() < .02:
			if G.checkpoint == 3 and (s.ls == "scan" and s.lp.distance_to(p) < 22 or s.lp.distance_to(ahead(3)) < 5): setm("wait", 1.0); return
			if in_cone(s, ahead(2.5)) or in_cone(s, ahead(4.5)): setm("wait", .8); return
	if who == "panic" and G.checkpoint == 3 and s.ls == "scan": P.bot_dir = Vector3.ZERO; return
	impatience = maxf(0, impatience - dt * .3); follow(dt, .4)
	var gp = gg()
	if gp != null and flat(p).distance_to(flat(gp)) < 1.5: P.bot_dir = flat(gp - p).normalized() if flat(p).distance_to(flat(gp)) > .3 else Vector3(0, 0, -1)
	if p.distance_to(lastp) > .6: lastp = p; still = 0
	else:
		still += dt
		if still > 5: still = 0; S().stuck += 1; ev("STUCK toward %s prone=%s cover=%s" % [pts[0].snapped(Vector3.ONE * .1) if pts.size() else null, P.prone, P.cover != null]); nudge = 1.2; nd = Vector3(randf() - .5, 0, randf() - .5).normalized(); if side.size(): side.pop_front(); pts = []
	if nudge > 0: P.bot_dir = nd
func follow(_dt: float, tol: float) -> bool:
	var p := flat(P.global_position)
	while pts.size() and p.distance_to(pts[0]) < (.45 if pts.size() > 1 else tol): pts.pop_front()
	if pts.is_empty(): P.bot_dir = Vector3.ZERO; return true
	var d: Vector3 = (pts[0] - p); var e := err if d.length() > 1.5 else 0.0
	P.bot_dir = d.normalized().rotated(Vector3.UP, e); P.yaw = lerp_angle(P.yaw, atan2(-d.x, -d.z), .05); return false
func grille(p: Vector3, dt: float, hot) -> bool:
	if side.size() or mode in ["flee", "hide", "backoff"] and not P.prone or p.distance_to(Vector3(14, 0, 8.9)) > 3.5 and not P.prone or p.y < -.5: return false
	if grille_t < 0:
		grille_t = 0; ev("at the intake")
		if not P.prone: R["intake"] = G.stats.time
	grille_t += dt; P.bot_sprint = false
	if P.prone:
		P.bot_dir = (Vector3(14, 0, 6.0) - flat(p)).normalized() if absf(p.x - 14) < .25 or p.z < 8 else Vector3(signf(14 - p.x), 0, 0)
		return true
	var d := flat(Vector3(14, 0, 8.95) - p)
	if d.length() > .25: P.bot_dir = d.normalized() * minf(1, d.length() * 2); return true
	P.bot_dir = Vector3.ZERO; P.facing = lerp_angle(P.facing, PI, .1); P.yaw = 0
	if G.level.grille.on:
		if grille_t > 2.5: P._find_target(); if P.prompt.contains("grille"): P.interact(); grille_t = 0   # reads the prompt
	elif grille_t > (3.5 if not G.has_meta("knows_x") else 1.8): G.set_meta("knows_x", 1); P.toggle_prone(); ev("crawls in")
	return true
func shoot(near, dt: float):
	aim_t -= dt; P.bot_dir = Vector3.ZERO; P.bot_aim = true; P.tool = 0
	if near == null: aim_t = -1; return
	var a: Vector3 = P.cam.global_position; var v: Vector3 = near.g.global_position + Vector3.UP * 1.55 - a
	P.yaw = lerp_angle(P.yaw, atan2(-v.x, -v.z), .15); P.pitch = lerpf(P.pitch, atan2(v.y, flat(v).length()), .15)
	if aim_t < 0:
		aim_t = -1; P.yaw += randfn(0, .04); P.pitch += randfn(0, .03); await get_tree().process_frame; await get_tree().process_frame
		if not is_instance_valid(P) or P.dead: return
		var b: int = G.darts; P.bot_aim = true; P.aiming = true; P.use_tool(); R["shots"] = R.get("shots", 0) + b - G.darts; P.bot_aim = false; P._dart_cd = .7; setm("wait", randf_range(.5, 1.2))
func report(why: String):
	print("== %s %s total=%ds alerts=%d deaths=%d kos=%d darts_used=%s intake=%s maxtipq=%d wall=%ds" % [who, why, int(G.stats.time), G.stats.alerts, G.stats.rewinds, G.stats.kos, R.get("shots", 0), R.get("intake", "-"), R.maxq, Time.get_ticks_msec() / 1000])
	for s in R.order: var d: Dictionary = R.s[s]; print("  #", who, " ", s, " t=", int(d.t), " huh=", d.huh, " call=", d.call, " al=", d.al, " dmg=", int(d.dmg), " dead=", d.dead, " wait=", int(d.wait), " near=", int(d.near), " stuck=", d.stuck)
	print("  recover ", R.rec); print("  tips ", R.tips)
	for e in R.ev: print("   . ", e)

var vt := 0.0
## reads the objective: records the sergeant, then plays the tape at the door
func voice(p: Vector3, dt: float, hot) -> bool:
	if not G.level.voice_door.locked or "pass" not in G.tapes and (hot != null or mode in ["flee", "hide", "backoff"] or G.phase == "alert"): P.bot_rec = false; return false
	if "pass" not in G.tapes:
		P.bot_rec = P.rec_src != null and P.rec_src.kind == "pass"
		if Vector2(p.x - 8.6, p.z - 11.4).length() < 1.3: P.bot_dir = Vector3.ZERO; P.bot_sprint = false; want(true); return true
		return false
	P.bot_rec = false
	if not G.door_clear() and hot == null and Vector2(p.x - 8.6, p.z - 11.4).length() < 1.3: P.bot_dir = Vector3.ZERO; want(true); return true
	if Vector2(p.x, p.z - 9.8).length() < 1.4:
		vt += dt; P.bot_dir = Vector3.ZERO; if vt > 1.5: vt = -6; G.tape_i = G.tapes.find("pass"); P.play_tape(); ev("plays the tape")
		return true
	return false
