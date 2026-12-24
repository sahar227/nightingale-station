extends "res://dev/sim.gd"
## what you see of the front door from the listening nook
func shot(n): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://dev/look/%s.png" % n)
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60; start(); G.checkpoint = 1; var i := 0; var q := Vector3(6.3, .1, 12.1); await tp(q); P.stance(true, false); P.facing = 4.2; P.yaw = 1.03; P.pitch = -.03; await wait(2.0); P.bot_rec = true
	await wait(.6); await shot("v0"); await wait(2.5); await shot("v1"); P.bot_rec = false; await wait(3); P.tool = 1; P.bot_aim = true; await wait(1); await shot("v2"); P.bot_aim = false; P.yaw = 1.5; await wait(1); await shot("v3"); print("aware ", G.guards.map(func(g): return g.aware))
	await wait(14); P.yaw = 2.2; await wait(1); await shot("v4"); print("aware ", G.guards.map(func(g): return g.aware)); await wait(8); P.yaw = .6; await wait(1); await shot("v5"); print("aware ", G.guards.map(func(g): return g.aware), G.phase)
