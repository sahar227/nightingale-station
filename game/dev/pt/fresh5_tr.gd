extends "res://dev/sim.gd"
## 1x speed, real key events (P.bot = false, so gate, feeds, tips and reflex all behave as for a person). MODE=start|hall|court|end  LOW=1 crouches
var t0 := 0.0; var lt := ""; var lo := ""; var lp := ""; var lw := ""; var lr := ""; var lpr := ""; var ls := ""; var rx := false; var keys := {}; var low := false; var mode := ""; var last := {}
func L(k: String, s: String): print("@%5.1f (%.0f,%.0f) %s: %s" % [G.time - t0, P.global_position.x, P.global_position.z, k, s.replace("\n", " / ")])
func key(k: int, on: bool):
	if keys.get(k, false) == on: return
	keys[k] = on; var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = on; Input.parse_input_event(e); Input.flush_buffered_events()
func tap(k: int): key(k, true); await wait(.12); key(k, false)
func go(q: Vector3, tol := .8, secs := 40.0, stop_if = null) -> bool:
	var t: float = G.time; var pts: PackedVector3Array = path(P.global_position, q); var i := 1; var rp: float = G.time
	while G.time - t < secs and not P.dead:
		if stop_if != null and stop_if.call(): break
		var f: Vector3 = P.global_position; f.y = 0; var g := q; g.y = 0
		if f.distance_to(g) < tol: key(KEY_W, false); return true
		if G.time - rp > 1.5: rp = G.time; pts = path(P.global_position, q); i = 1
		var w: Vector3 = pts[mini(i, pts.size() - 1)] if pts.size() else q; w.y = 0
		if f.distance_to(w) < .5 and i < pts.size() - 1: i += 1
		var d: Vector3 = w - f; P.yaw = lerp_angle(P.yaw, atan2(-d.x, -d.z), .2); key(KEY_W, true); await get_tree().physics_frame
	key(KEY_W, false); return false
func steal(kind: String, secs: float) -> bool:
	return await until(func(): key(KEY_R, P.rec_src != null and P.rec_src.kind == kind); return kind in G.tapes, secs)
func mon():
	while true:
		await get_tree().process_frame
		var q: Array = M.hud.tipq; var a: String = q[0].t if q.size() else ""
		if a != lt: lt = a; if a != "": L("TIP", a)
		if M.hud.obj != lo: lo = M.hud.obj; L("OBJ", lo)
		if G.phase != lp: lp = G.phase; L("PHASE", lp)
		if G.weather.state != lw: lw = G.weather.state; L("STORM", lw)
		var r: String = P.rec_src.kind if P.rec_src != null else ""
		if r != lr: lr = r; if r != "": L("STEAL PROMPT", r)
		if P.prompt != lpr: lpr = P.prompt; if lpr != "": L("PROMPT", lpr)
		if is_instance_valid(G.listener) and G.listener.state != ls: ls = G.listener.state; if G.checkpoint == 3: L("LISTENER", ls + " d=%.0f" % G.listener.global_position.distance_to(P.global_position))
		if (G.reflex_t > 0) != rx: rx = G.reflex_t > 0; L("REFLEX", str(rx))
		if G._radio.playing: last = {"l": G._radio.stream.get_length(), "p": G._radio.get_playback_position()}
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60; M = get_tree().current_scene; P = G.player; P.bot = false; mode = OS.get_environment("MODE"); low = OS.get_environment("LOW") != ""
	if G.has_meta("f2"): print("RELOADED after death"); return
	G.set_meta("f2", 1); G.subtitle.connect(func(w, t, d): L("SUB " + w + " %.1fs" % d + (" [while radio talks]" if w not in M.hud.OVER and G._radio.playing else ""), t)); G.toast.connect(func(t): L("TOAST", t)); G.subtitle.connect(func(w, _t, _d): shot(w)); t0 = G.time
	await call("m_" + mode); print("END tapes=", G.tapes, " alerts=", G.stats.alerts)
var sn := 0
func shot(w: String):
	if DisplayServer.get_name() == "headless": return
	await wait(1.0); sn += 1; get_viewport().get_texture().get_image().save_jpg(OS.get_environment("OUTD") + "/%s_%02d_%s.jpg" % [mode, sn, w.left(6).validate_filename()])
func pier():
	for g in G.guards: if g.rank == "pier": return g
func m_start():
	M._pose_title(0); M.open(); mon(); await wait(5)
	var pace := OS.get_environment("PACE"); if low: await tap(KEY_C)
	await go(pier().global_position, 9.0, 25, func(): return pier().global_position.distance_to(P.global_position) < 11 or P.rec_src != null)
	L("AT", "near pier guard d=%.0f" % pier().global_position.distance_to(P.global_position)); await steal("clear", 30); key(KEY_R, false); await wait(.8)
	await go(Vector3(0, 0, 47.8), .8, 20); await tap(KEY_V); L("ACT", "play at gate"); await until(func(): return G.level.gate.k > .8, 10); L("AT", "gate open")
	if pace == "run": key(KEY_SHIFT, true)
	if pace == "dawdle": await wait(12); await go(Vector3(-13, 0, 38), 1.0, 20); await wait(8)
	await go(Vector3(8.6, 0, 11.4), .7, 40); key(KEY_SHIFT, false); L("AT", "barriers"); if not low: await tap(KEY_C)
	await steal("pass", 60); key(KEY_R, false); await until(func(): key(KEY_R, P.rec_src != null and P.rec_src.kind == "come"); return G.door_clear(), 60); key(KEY_R, false); L("DOOR", "clear"); await go(Vector3(0, 0, 9.9), .7, 20); await tap(KEY_V); await until(func(): return not G.level.voice_door.locked, 10); await wait(1); await go(Vector3(0, 0, 4), .8, 12); await wait(6)
func inside(): return G.guards.filter(func(g): return g.zone == "inside" and g.state != "sleep")
func where() -> String: return str(inside().map(func(g): return [g.state, g.global_position.snapped(Vector3.ONE)]))
func m_hall():
	for k in ["m_intro1", "m_take", "m_give"]: G.said[k] = true
	var k: String = OS.get_environment("TAPE"); G.checkpoint = 1; G.tapes = ["clear", "pass"]; G.tape_audio = {"clear": "g1_clear", "pass": "s_pass"}
	if k == "come": G.tapes.append("come"); G.tape_audio["come"] = "s_order1"
	M.begin(); mon(); await tp(Vector3(-3, .1, 1)); await wait(6); await tap(KEY_C); await go(Vector3(1.8, 0, -7.5), .7, 15); L("AT", "racks " + where()); await wait(12)
	G.tape_i = G.tapes.find(k if k == "come" else "clear"); await tap(KEY_3); P.yaw = 1.45; P.pitch = .30; await wait(.4); P.use_tool(); await wait(1.6); L("ACT", "parrot at %s, play %s" % [P.parrot.global_position.snapped(Vector3.ONE), G.cur_tape()]); await tap(KEY_V); shot("order")
	for i in 5: await wait(2); L("MEN", where())
	await go(Vector3(-.4, 0, -18.7), .7, 20); L("AT", "desk prompt=" + P.prompt + " " + where()); await tap(KEY_E); await wait(9)
	await go(Vector3(-4, 0, -21), .8, 15); await go(Vector3(-4, 0, -25), .8, 8); await wait(3)
func m_court():
	G.checkpoint = 2; G.tapes = ["clear", "pass"]; G.tape_audio = {"clear": "g1_clear", "pass": "s_pass"}; var fast := OS.get_environment("FAST") != ""; if fast: G.feeds = [0, 1]; G.checkpoint = 3
	M.begin(); mon(); await tp(Vector3(-4, .1, -23) if not fast else Vector3(-14, .1, -36)); await tap(KEY_C); await wait(1)
	var lull := OS.get_environment("LULL") != ""; var obey := OS.get_environment("OBEY") != ""
	for n in range(2 if fast else 0, 3):
		var f: Vector3 = G.level.next_feed(P.global_position); L("GOAL", str(f))
		if n == 1 and lull:
			await go(Vector3(13, 0, -44), .8, 20); L("AT", "waiting for the hum"); await steal("hum", 25); key(KEY_R, false)
			if "hum" in G.tapes: G.tape_i = G.tapes.find("hum"); await go(Vector3(4, 0, -46), .8, 12); await tap(KEY_V); L("ACT", "play lullaby"); await wait(.5)
		if n == 2: await go(Vector3(-13, 0, -42.6), .8, 45)
		await go(f + (Vector3(1.0, 0, 0) if n == 2 else Vector3(0, 0, 1.0)), .5, 30); await wait(.3); L("AT", "feed %d prompt=%s" % [n + 1, P.prompt])
		if n == 2: await until(func(): return G.weather.state == "thunder", 20); L("ACT", "thunder, cranking")
		await tap(KEY_E); await until(func(): return G.feeds.size() > n, 7); L("CUT", str(G.feeds.size())); await wait(.6)
	await until(func(): return G.said.has("lie"), 14); shot("lie"); L("STANCE", "crouch=%s" % P.crouch); await wait(1.2); var mv := OS.get_environment("MOVE"); L("ACT", mv); trace()
	if mv in ["walk", "run"]:
		if P.crouch: await tap(KEY_C)
		if mv == "run": key(KEY_SHIFT, true)
		await go(Vector3(0, 0, -57), .8, 14); key(KEY_SHIFT, false); await wait(5)
	else: await wait(7)
	L("STATE", "hp=%d grabs=%s cp=%d" % [P.hp, G.stats.get("grabs", 0), G.checkpoint]); await go(Vector3(0, 0, -57), .8, 25); await go(Vector3(0, 0, -60), .8, 6); await wait(2)
func m_end():
	for k in ["m_crawl", "m_intro1", "m_take"]: G.said[k] = true
	G.checkpoint = 4; G.feeds = [0, 1, 2]; G.stats.kos = 0; G.tapes = ["clear", "pass", "hum"]; G.tape_audio = {"clear": "g1_clear", "pass": "s_pass", "hum": "listener_hum"}; M.begin(); mon(); await tp(Vector3(0, .1, -57)); await go(Vector3(0, 0, -59.5), .5, 8)
	await until(func(): return M._feed.size() > 0, 80); L("STAKES", "controls live, prompt=" + P.prompt); await wait(1); shot("choice"); await wait(1.5)
	if OS.get_environment("CABLE") != "":
		await go(Vector3(-2.8, 0, -65), .5, 10); await go(Vector3(0, 0, -67.2), .6, 10); L("AT", "cable prompt=" + P.prompt)
		for k in 3: await until(func(): return P.prompt != "", 9); await tap(KEY_E); await wait(.4); shot("pull"); await wait(1.2)
	else:
		await go(Vector3(2.6, 0, -62.2), .5, 10); await wait(.3); L("AT", "mic prompt=" + P.prompt); await tap(KEY_E); await wait(2.5); shot("mic"); await until(func(): return M._mics == 1 and P.prompt.contains("Speak"), 30); await wait(1); await tap(KEY_E)
	await until(func(): return M.hud.mode == "rank", 45); L("RANK", G.rank()); await wait(6); await shot("rank1")

func trace():
	for i in 24:
		var Z = G.listener; L("TR", "P %s L %s %s d=%.1f sure=%.1f lock=%.1f soft=%.1f k=%.2f vel=%s hit=%s q=%s air=%.1f ob=%s" % [P.global_position.snapped(Vector3.ONE*.1), Z.global_position.snapped(Vector3.ONE*.1), Z.state, P.global_position.distance_to(Z.global_position), Z._sure, P.lock, Z.soft, G.level.tower.k, Z.velocity.snapped(Vector3.ONE*.1), str(range(Z.get_slide_collision_count()).map(func(c): var o=Z.get_slide_collision(c); return [o.get_collider().name, o.get_collider().get_parent().name, o.get_normal().snapped(Vector3.ONE*.1), o.get_position().snapped(Vector3.ONE*.1)])), str(G._radio_q), G._air-G.time, G.stats.get("obeyed")])
		await wait(.5)
