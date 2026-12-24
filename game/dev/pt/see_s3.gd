extends "res://dev/sim.gd"
## film the switchboard answer for one tape (TAPE=clear|chat|again): frames to dev/look
func shot(n): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://dev/look/%s.png" % n)
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60; var k := OS.get_environment("TAPE"); start(); solo(M._pair.map(func(g): return G.guards.find(g))); G.level.real = true; G.checkpoint = 2; G.chatted = true; var id: String = "t1" if k == "chat" else "g1_clear"; var kd := "chat" if k == "chat" else "clear"
	G.tapes = [kd]; G.tape_audio = {kd: id}; if k == "again": G.stats["board"] = {"clear": true}
	await tp(G.level.BOARD + Vector3(0, .1, .3)); P.stance(true, false); P.bot = false; await wait(2.0); M.page()
	for i in 12: await wait(1.1); await shot("s3_%s_%02d" % [k, i])
