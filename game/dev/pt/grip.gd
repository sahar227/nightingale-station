extends "res://dev/sim.gd"
## how long the hands take to reach his shoulders, at real speed
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60; start(); G.grace = 999; var g = G.guards[1]
	for q in G.guards: q.route = []; if q != g: q.global_position = Vector3(27, .1, 60); q.home = q.global_position; q.goto(q.home)
	g.global_position = Vector3(0, .1, 36); g.facing = 1.0; await tp(Vector3(3, .1, 41)); g.taken(null); await wait(2.5)
	for k in 3:
		var h: Vector3 = g.rag.at("Hips"); await tp(Vector3(h.x, .1, h.z) + Vector3(sin(k * 1.6), 0, cos(k * 1.6)) * .9); P._find_target(); P.interact(); await until(func(): return P.dragging == g and not P.busy(), 5); var s := []
		for i in 12: s.append("%.2f" % _drag_ok()[1][4]); await wait(.1)
		print("GRIP side %d: %s  fps %d" % [k, " ".join(s), Engine.get_frames_per_second()]); P._find_target(); P.interact(); await wait(2.5)
