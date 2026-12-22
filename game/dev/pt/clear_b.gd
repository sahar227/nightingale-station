extends "res://dev/pt/clear_a.gd"
func park():
	for g in G.guards: g.route = []; g.global_position = Vector3(-28, .1, -10 + G.guards.find(g)); g.home = g.global_position; g.goto(g.home); g.aware = 0; g.state = "patrol" if g.state != "sleep" else "sleep"
func route_info(tag):
	M.hud.map._route(); var r = M.hud.map.pts; var s := []
	for v in r: s.append(v.snapped(Vector2.ONE*.1))
	print("ROUTE ", tag, " from ", P.global_position.snapped(Vector3.ONE*.1), " cp", G.checkpoint, ": ", s.slice(0,9), " n=", r.size(), " gap0=", snappedf(Vector2(P.global_position.x,P.global_position.z).distance_to(r[0]),.1) if r.size() else -1)
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60
	start(); M.hud.fade = 0; G.checkpoint = 1; M.hud.objective(M.obj(1)); park(); if G.dog: G.dog.queue_free(); G.dog = null
	# numeric: how far guards see, vs cone 8.5 m / .85 rad
	var g = G.guards[0]
	for spot in [Vector3(0,.1,40), Vector3(2,.1,30), Vector3(4,.1,45), Vector3(10,.1,20)]:
		for st in [false, true]:
			P.stance(st,false); await tp(spot); await wait(.4)
			var far := 0.0; var wide := 0.0
			for d in [4,6,8,10,12,14,16,18]:
				for dz in [Vector3(0,0,1),Vector3(0,0,-1)]:
					g.aware = 0; g.state = "patrol"; g.global_position = spot + dz*d; g.facing = atan2(-dz.x,-dz.z); g.velocity = Vector3.ZERO; g.home = g.global_position; g.home_f = g.facing; g.goto(g.home); g.model.rotation.y = g.facing
					var hit := false
					for k in 8:
						await get_tree().physics_frame; hit = hit or g.sees > 0
					if hit: far = maxf(far, d)
			print("SEE spot ", spot, " crouch=", st, " exposure=", snappedf(P.exposure,.01), " guard sees up to ", far, " m (map cone 8.5)")
	park(); P.stance(true,false)
	print("TIPS so far: ", G.tips.keys())
	await tp(Vector3(2,.1,26)); await wait(3); print("TIPS after 3 s in yard z=26: ", G.tips.keys())
	# drain, roof
	for q in [["drain1", Vector3(-27.7,-1.2,40)], ["drain2", Vector3(-27.7,-1.2,15)], ["drain3", Vector3(-22,-1.2,-1.75)], ["roof", Vector3(10,4.7,2)], ["roofmid", Vector3(-6,4.7,-10)], ["boards_front", Vector3(-4,.1,24.6)], ["under", Vector3(4,.1,22)]]:
		P.stance(q[0] == "under" or q[0]=="x", q[0] == "under"); await tp(q[1]); await wait(.5); aim_route(); await wait(.5); route_info(q[0]); await shot(q[0])
	G.checkpoint = 2; M.hud.objective(M.obj(2)); G.level.voice_door.locked = false
	for q in [["duct1", Vector3(-17.2,.1,-6)], ["duct2", Vector3(-17.2,.1,-12)], ["stores", Vector3(-12,.1,1)], ["roof2", Vector3(-6,4.7,-10)]]:
		P.stance(false, q[0].begins_with("duct")); await tp(q[1]); await wait(.5); aim_route(); await wait(.5); route_info(q[0]); await shot(q[0])
	await tp(Vector3(-9,.1,-12)); G.weather.strike(); await wait(.7); await shot("flash_in"); await wait(2.2); await shot("thunder_in")
