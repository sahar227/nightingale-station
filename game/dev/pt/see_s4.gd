extends "res://dev/sim.gd"
## film the hopeful ending (HOW=end) or a gunfight on Normal (HOW=fight): frames to dev/look
func shot(n): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://dev/look/%s.png" % n)
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60; start(); G.level.real = true
	if OS.get_environment("HOW") == "end":
		G.checkpoint = 4; for k in [["clear", "g1_clear"], ["pass", "s_pass"], ["chat", "t1"]]: G.add_tape(k[0], k[1])
		await tp(Vector3(0, .1, -61)); P.bot = false; await wait(1); M._end(1)
		for i in 20: await wait(1.1); await shot("en_%02d" % i)
	else:
		var a = M._pair[0]; G.checkpoint = 2; G.chatted = true; await tp(Vector3(-4, .1, -11)); P.stance(false, false); P.yaw = 0; P.bot = false; P.hp = 9999
		for i in 16: await wait(.7); await shot("fi_%02d" % i); if i == 3: print(a.state)
