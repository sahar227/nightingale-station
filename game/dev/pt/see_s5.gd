extends "res://dev/sim.gd"
## film Pell and the drinks machine
func shot(n): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://dev/look/%s.png" % n)
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60; start(); solo(M._pair.map(func(g): return G.guards.find(g)) + [guard_ix()]); G.easy = true; G.level.real = true; G.checkpoint = 2; G.chatted = true; G.stats.erase("pell")
	G.tapes = ["come"]; G.tape_audio = {"come": "s_order1"}
	await tp(G.level.BOARD + Vector3(0, .1, .3)); P.stance(true, false); P.bot = false; await wait(1.5); M.page()
	for i in 13: await wait(.7); await shot("s5_a%02d" % i)
	await wait(5); await tp(Vector3(-2, .1, -12)); P.stance(false, false); P.yaw = 0; P.facing = 0; await wait(.3); P.toggle_disguise()
	for i in 14: await wait(1.1); await shot("s5_b%02d" % i)
func guard_ix(): for i in G.guards.size(): if G.guards[i].rank == "sleeper": return i
