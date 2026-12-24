extends "res://dev/sim.gd"
## film: the thing walking up to you, the grab head-on, and the microphone after the voices are given back
var k := 0
func shot(n): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://dev/look/%s.png" % n)
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60; start(); solo(["listener"]); G.checkpoint = 3; G.level.real = true
	var m := OS.get_environment("HOW"); var L = G.listener
	if m == "lie":
		G.feeds = [0, 1]; await tp(Vector3(-17, .1, -44)); P.stance(true, false); L.global_position = Vector3(2, .1, -46); G.stats["crank"] = .97; P.bot = false; G.level.cut_feed(2)
		for i in 24: await wait(1.0); await shot("lie_%02d" % i)
	elif m == "grab":
		for c in 3:
			P.hp = 100; P.lock = 0; L.state = "wander"; L._last_grab = -99; await tp(Vector3(2, .1, -31 - 6 * c)); P.bot = false; P.facing = [0.0, PI / 2, PI][c]; L.global_position = P.global_position + P.fwd() * 1.3; G.grab_grace = 0; await wait(.1); L.grab(); await wait(.7); await shot("grab_%d" % (c * 3)); await wait(.8); await shot("grab_%d" % (c * 3 + 1)); await wait(1.0); await shot("grab_%d" % (c * 3 + 2)); await wait(3)
	else:
		G.add_tape("clear", "g1_clear"); G.add_tape("pass", "g1_clear"); await tp(Vector3(0, .1, -59.2)); G.checkpoint = 4; P.bot = false
		await until(func(): M.hud.skip = true; return not M._feed.is_empty(), 20); await wait(.3); M._mic(M._feed[1])
		for i in 10: await wait(.9); await shot("mic_%02d" % i)
