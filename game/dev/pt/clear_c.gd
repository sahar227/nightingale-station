extends "res://dev/pt/clear_b.gd"
func put(g, p, f): g.route = []; g.global_position = p; g.facing = f; g.model.rotation.y = f; g.home = p; g.home_f = f; g.goto(p); g.aware = 0
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60
	start(); M.hud.fade = 0; G.checkpoint = 1; M.hud.objective(M.obj(1)); park(); if G.dog: G.dog.queue_free(); G.dog = null
	var g = G.guards[1]; P.yaw = 0; P.stance(false,false)
	await tp(Vector3(0,.1,40)); put(g, Vector3(0,.1,27), 0.0); await wait(.6); print("seen13 ", g.sees, " aware ", g.aware); await shot("seen13")
	await until(func(): return g.call_t > 0, 8); await wait(.4); await shot("calling")
	P.hp = 100; await until(func(): return G.phase == "alert", 6); await wait(.5); await shot("alert"); print("hp ", P.hp)
	# search + a second guard calling
	park(); G.phase = "search"; G.phase_t = 9; await tp(Vector3(0,.1,40)); put(g, Vector3(0,.1,34), 0.0); g.state = "search"; P.hp = 100; g.call_t = 0; g.become_alert(true); await wait(.3); await shot("search_call")
	park(); G.phase = "calm"; G.calm_down(); P.hp = 100; g.call_t = 0; g.state = "patrol"; await wait(.3)
	# crouched, cover, prompt stack
	put(g, Vector3(0,.1,26), PI); P.stance(true,false); await tp(Vector3(.2,.1,27.2)); G.speak(g._v("clear"), g); await wait(.4); await shot("prompts"); print("prompt ", P.prompt)
	g.taken(P); await wait(2.5); await shot("body")
	M.hud.help_t = 12; await wait(.4); await shot("help"); M.hud.help_t = 0
	M.hud.mode = "pause"; await wait(.3); await shot("pause"); M.hud.mode = "play"
	G.checkpoint = 2; await tp(Vector3(-1.5,.1,-17.5)); P.yaw = -1.2; await until(func(): return G.phase == "alert", 9); await shot("cctv"); print("cctv aware ", get_tree().get_nodes_in_group("cctv").map(func(k): return k.aware), " phase ", G.phase)
	G.phase = "calm"; await tp(Vector3(0,.1,40)); P.toggle_disguise(); await wait(1); await shot("vend"); P.toggle_disguise(); await wait(.6)
	P.die(); await wait(2.3); await shot("dead")
