extends "res://dev/pt/clear_f.gd"
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60
	start(); M.hud.fade = 0; G.checkpoint = 1; park(); if G.dog: G.dog.queue_free(); G.dog = null
	for r in 2:
		P.stance(false,false); await tp(Vector3(4,.1,24.6)); P.yaw = 0.8; await wait(1.0 if r else .0); P.toggle_prone(); await wait(.4); h("run%d X" % r); P.bot_dir = Vector3(0,0,-1)
		for k in 5: await wait(.5); h("run%d crawl %.1f z=%.1f" % [r, (k+1)*.5, P.global_position.z])
		P.bot_dir = Vector3.ZERO
