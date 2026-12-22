extends "res://dev/pt/clear_c.gd"
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60
	start(); M.hud.fade = 0; G.checkpoint = 1; M.hud.objective(M.obj(1)); park(); if G.dog: G.dog.queue_free(); G.dog = null
	await tp(Vector3(4,.1,27)); P.yaw = 1.2; await wait(1); P.toggle_prone(); await wait(2.0); await shot("prone_still"); print("clip ", P.clip, " spd ", P.ap.speed_scale)
	P.toggle_crouch(); await wait(1); P.toggle_prone(); await wait(2.0); await shot("prone_still_crouch")
	# stale objective: grille already open, player steps back
	P.stance(true,false); await tp(Vector3(14,.1,9)); P._find_target(); P.interact(); await wait(1.5); await tp(Vector3(14,.1,11)); P.yaw = 0; await wait(.8); await shot("grille_open"); print("goal ", G.goal_pos())
	# lightning: real beginning walk at real speed, what does the radio say when
	M.hud.toasts.clear()
	# blackout
	await tp(Vector3(0,.1,14)); G.level.set_power(false); await wait(1.2); P.yaw = 0; await wait(.5); route_info("blackout"); await shot("blackout")
	await tp(Vector3(-1,.1,1)); await wait(1.2); await shot("dark_lobby")
