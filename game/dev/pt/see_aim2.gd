extends "res://dev/sim.gd"
func shot(n): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://dev/look/%s.png" % n)
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60; start(); G.checkpoint = 1; G.add_tape("pass", "s_pass"); await tp(Vector3(6.3, .1, 12.1)); P.stance(true, false); P.yaw = 1.2; P.pitch = 0; await wait(2.5); await shot("q0")
	P.tool = 1; P.bot_aim = true
	for i in 3: await wait([.25, .5, 1.5][i]); await shot("q%d" % (i + 1)); print(P.facing, " yaw ", P.yaw, " crouch ", P.crouch, " cover ", P.cover, " clip ", P.clip, " side ", P.side, " aim ", P.aiming)
	P.bot_aim = false; await wait(.5); P.yaw = 1.2; P.bot_dir = Vector3(-1, 0, 0); await wait(1.5); P.bot_dir = Vector3.ZERO; print(P.cover); await shot("q4"); P.bot_aim = true; await wait(1.0); await shot("q5"); print(P.facing, P.cover)
