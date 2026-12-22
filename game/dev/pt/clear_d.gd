extends "res://dev/pt/clear_c.gd"
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60
	start(); M.hud.fade = 0; G.checkpoint = 1; M.hud.objective(M.obj(1)); park(); if G.dog: G.dog.queue_free(); G.dog = null
	# crawl pose when stopping, using the real key handler
	await tp(Vector3(4,.1,24.6)); P.yaw = 0.8; P.toggle_prone(); await wait(.4); P.bot_dir = Vector3(0,0,-1); await wait(1.5); await shot("crawl_move"); P.bot_dir = Vector3.ZERO; await wait(.6); await shot("crawl_stop"); await wait(1.5); await shot("crawl_stop2"); print("clip ", P.clip, " prone ", P.prone)
	P.stance(false,false); var g = G.guards[1]; P.yaw = 0
	await tp(Vector3(0,.1,40)); put(g, Vector3(0,.1,29), 0.0); g.state = "patrol"; await wait(.7); await shot("seen11"); print("sees ", g.sees, " aware ", g.aware)
	var t0: float = G.time; await until(func(): return g.call_t > 0, 9); print("to call ", G.time - t0); await wait(.4); await shot("calling")
	await until(func(): return G.phase == "alert", 6); await wait(.8); await shot("alert"); await wait(2); print("hp ", P.hp, " tip ", M.hud.tipq); await shot("alert2")
	# server hall, camera about to spot, then darkness checks
