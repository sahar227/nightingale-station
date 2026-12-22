extends "res://dev/pt/clear_c.gd"
func h(tag): print("HEAD ", tag, " height=", snappedf(P.bone_pos("Head").y - P.global_position.y, .01), " clip=", P.clip, " spd=", snappedf(P.ap.speed_scale,.01), " moving=", snappedf(P.moving,.01), " prone=", P.prone)
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60
	start(); M.hud.fade = 0; G.checkpoint = 1; park(); if G.dog: G.dog.queue_free(); G.dog = null
	await tp(Vector3(0,.1,40)); await wait(1); h("standing")
	P.toggle_prone(); await wait(2); h("X pressed standing still, 2 s later")
	P.bot_dir = Vector3(0,0,-1)
	for k in 5: await wait(.5); h("then crawling %.1f s" % ((k+1)*.5))
	P.bot_dir = Vector3.ZERO; await wait(1); h("stopped again")
	P.toggle_crouch(); await wait(1); P.toggle_prone(); await wait(1); h("crouch still -> X")
	P.bot_dir = Vector3(0,0,-1); await wait(1); h("then crawling 1 s")
	P.bot_dir = Vector3.ZERO; P.toggle_crouch(); await wait(.5); P.toggle_crouch(); await wait(.5); P.bot_dir = Vector3(0,0,-1); await wait(1); P.toggle_prone(); await wait(1.2); h("X while walking"); P.bot_dir = Vector3.ZERO; await wait(1); h("and stopped")
