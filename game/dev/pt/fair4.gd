extends "res://dev/sim.gd"
## escape: one guard shouts at 8 m, the player reacts .7 s later. Full cast, real patrols for the others
var hold := false
func calm_all():
	P.bot_dir = Vector3.ZERO; P.bot_sprint = false; P.dead = false; P.hp = 100; P.hurt_t = 9; if P.hidden != null: P.lock = 0; P._find_target(); P.interact()
	G.speaking.clear(); G.phase = "calm"; G.phase_t = 0
	for g in G.guards: if g.state != "sleep": g.state = "patrol"; g.aware = 0; g.call_t = 0; g.dazed = 0; g.vend = null; g.drink_cd = 999; g.stage = 0; g.wait_t = 0; g._go_route()
func act(mode: String):
	hold = true; await wait(.7); P.bot_sprint = true
	match mode:
		"cover": for q in [Vector3(-5, 0, 29.2), Vector3(-10, 0, 28.6), Vector3(-17, 0, 30.5), Vector3(-24, 0, 31)]: await step_to(q, .6, 6)
		"locker": 
			await step_to(Vector3(13.7, 0, 26), .4, 6); for k in 5: P._find_target(); if P.prompt.contains("Hide"): P.interact(); break; await wait(.1)
		"crawl": P.bot_sprint = true; await step_to(Vector3(4, 0, 24.3), .4, 6); P.bot_sprint = false; P.stance(false, true); await step_to(Vector3(4, 0, 22), .3, 8)
		"stay": pass
		"vend": P.toggle_disguise()
	P.bot_sprint = false; if mode == "cover": P.stance(true, false)
	hold = false
func one(mode: String):
	calm_all(); P.stance(false, false); var s: Array = {"cover": [Vector3(.8, .1, 26), Vector3(.8, .1, 18)], "stay": [Vector3(.8, .1, 26), Vector3(.8, .1, 18)], "vend": [Vector3(.8, .1, 26), Vector3(.8, .1, 18)], "locker": [Vector3(9.5, .1, 26), Vector3(2, .1, 27)], "crawl": [Vector3(4, .1, 26), Vector3(-1.5, .1, 32)]}[mode]
	await tp(s[0]); P.wet = 0; var g = G.guards[1]; g.global_position = s[1]; g.velocity = Vector3.ZERO; var v: Vector3 = s[0] - s[1]; g.facing = atan2(v.x, v.z); await wait(.05); g.become_alert(true); var t0: float = G.time; act(mode)
	var T := {}; var hits := 0; var ph := 9.0; var pin := false; var died := -1.0; var los := -1.0; var seen_after := 0
	while G.time - t0 < 75:
		await get_tree().physics_frame; var t: float = snappedf(G.time - t0, .1)
		var vis: bool = G.guards.any(func(x): return x.state == "alert" and x.sees > 0)
		if vis: los = t
		if G.phase == "alert" and not T.has("alarm"): T.alarm = t; T["seen_at_alarm"] = vis or t - los < .15; T["lastseen"] = los
		if G.phase == "search" and not T.has("search"): T.search = t
		if G.phase == "calm" and T.has("alarm"): T.calm = t; break
		if G.phase == "alert" and T.has("search"): seen_after += 1; T.erase("search")
		if P.hurt_t < ph:
			hits += 1
			if pin and died < 0: died = t; pin = false; P.hp = 100; break
		ph = P.hurt_t
		if not pin and P.hp <= G.d(8.0, 15.0): pin = true; P.hp += 100
		elif pin and P.hurt_t > G.d(2.5, 5.0): pin = false; P.hp = G.d(8.0, 15.0)
	print("%-6s %s last seen %.1f hits %d refound %d %s" % [mode, T, los, hits, seen_after, "DIED %.1f" % died if died >= 0 else "survived"]); await until(func(): return not hold, 20)
func play():
	start(); G.checkpoint = 2; if is_instance_valid(G.dog): G.dog.queue_free(); G.dog = null
	var n := int(OS.get_environment("PTN"))
	for m in OS.get_environment("PTM").split(","): for k in n: await one(m)
