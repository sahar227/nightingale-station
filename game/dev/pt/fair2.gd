extends "res://dev/sim.gd"
## survival under fire. guards in full alert, player standing / running away in the open / running to cover
func dmg() -> float: return G.d(8.0, 15.0)
func setg(g, p: Vector3, f: float):
	g.state = "alert"; g.aware = 1; g.sees = 0; g.call_t = 0; g.dazed = 0; g.fire_t = .5; g.flank = 0; g.vend = null; g.velocity = Vector3.ZERO; g.global_position = p; g.facing = f; g._stuck = 0; g.goto(p)
## returns [first hit, time at which the killing shot landed or -1, hits]
func fight(n: int, d: float, mode: String, T := 40.0):
	P.dead = false; P.hp = 100; P.hurt_t = 9; P.velocity = Vector3.ZERO; G.phase = "alert"; G.phase_t = 5
	var o := Vector3(.8, .1, 26); P.global_position = o; P.stance(mode == "crouch", false); G.last_known = o
	setg(G.guards[0], o + Vector3(0, 0, -d), 0.0)
	if n > 1: setg(G.guards[1], o + Vector3(1.6, 0, -d - 1), 0.0)
	P.bot_sprint = mode.begins_with("run"); P.bot_dir = Vector3.ZERO
	var t0: float = G.time; var hits := 0; var first := -1.0; var pin := false; var ph := 9.0; var leg := 0; var way: Array = {"runopen": [Vector3(0, 0, 45), Vector3(0, 0, 49), Vector3(12, 0, 50)], "runcover": [Vector3(-5, 0, 29.2), Vector3(-10, 0, 28.6), Vector3(-17, 0, 30.5), Vector3(-24, 0, 33)]}.get(mode, [])
	var last := 0.0; var minhp := 100.0; var died := -1.0
	while G.time - t0 < T:
		await get_tree().physics_frame
		if way.size() and leg < way.size():
			var v: Vector3 = way[leg] - P.global_position; v.y = 0; P.bot_dir = v.normalized(); if v.length() < .8: leg += 1
		elif way.size(): P.bot_dir = Vector3.ZERO
		if P.hurt_t < ph:
			hits += 1; last = G.time - t0; if first < 0: first = last
			if pin: died = last; break
		ph = P.hurt_t; minhp = minf(minhp, P.hp)
		if not pin and P.hp <= dmg(): pin = true; P.hp += 100
		elif pin and P.hurt_t > G.d(2.5, 5.0): pin = false; P.hp = dmg()
		if G.phase == "calm": break
	return [first, died, hits, last, minhp if not pin else 0.0, G.time - t0]
func play():
	start(); solo([1, 2]); G._radio_q.clear(); for g in G.guards: g.route = []; g.drink_cd = 9999
	G.checkpoint = 2; G.weather.state = "wait"; G.weather.t = 99999
	for m in OS.get_environment("PTM").split(","):
		var q := m.split(":"); var R: Array = []
		for k in int(q[3]): R.append(await fight(int(q[0]), float(q[1]), q[2], 22.0))
		var dead := R.filter(func(r): return r[1] >= 0); var ds := dead.map(func(r): return snappedf(r[1], .1)); ds.sort()
		print("%dx %sm %-8s died %d/%d  t_death %s  first hit %s  hits %s  minhp %s" % [int(q[0]), q[1], q[2], dead.size(), R.size(), ds, R.map(func(r): return snappedf(r[0], .1)), R.map(func(r): return r[2]), R.map(func(r): return int(r[4]))])
