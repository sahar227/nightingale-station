extends "res://dev/sim.gd"
## film the twist entered crouched, entered running, and the pair being fooled: frames to dev/look
func shot(n): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://dev/look/%s.png" % n)
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60; start(false); G.checkpoint = 3; G.stats["obeyed"] = true; await tp(Vector3(0, .1, -58.4)); P.stance(OS.get_environment("HOW") == "crouch", false); P.bot_sprint = OS.get_environment("HOW") == "run"; P.bot_dir = Vector3(0, 0, -1)
	await until(func(): return M.choir_t, 5); P.bot_dir = Vector3.ZERO
	for i in 6: await wait(1.25); await shot("rv_%s_%d" % [OS.get_environment("HOW"), i])
