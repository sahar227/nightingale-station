extends "res://dev/sim.gd"
func shot(n): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://dev/look/%s.png" % n)
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60; start(); G.checkpoint = 1; G.add_tape("pass", "s_pass"); await tp(Vector3(6.3, .1, 12.1)); P.stance(true, false); P.yaw = 1.45; P.pitch = -.05; P.tool = 1; P.bot_aim = true; await wait(1.5); await shot("aim1")
	P.yaw = .9; await wait(1.0); await shot("aim2"); P.bot_aim = false; await tp(Vector3(-4, .1, 30)); P.stance(false, false); var g = G.guards[0]; g.set_physics_process(false); P.yaw = 0; await wait(.6); g.global_position = P.global_position + Vector3(.3, 0, 1.6); g.reset_physics_interpolation(); g.model.rotation.y = PI; await wait(.6); await shot("near1")
	P.yaw = .5; G.listener.set_physics_process(false); G.listener.global_position = P.global_position + Vector3(.6, 0, 1.9); G.listener.reset_physics_interpolation(); g.global_position = Vector3(0, -9, 0); await wait(.8); await shot("near2")
