extends "res://dev/sim.gd"
## staged: main route shots with god mode; guards pinned out of the way
var n := 0
func shot(name: String):
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://dev/pt/clear_%s.png" % name)
	print("SHOT ", name, " pos=", P.global_position.snapped(Vector3.ONE*.1), " cp=", G.checkpoint, " exp=", snappedf(P.exposure,.01), " phase=", G.phase, " tip=", M.hud.tipq.slice(0,1), " qlen=", M.hud.tipq.size(), " obj=", M.hud.obj)
func play():
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60
	start(); M.hud.fade = 0
	var L := [Vector3(0,.1,64), Vector3(0,.1,55), Vector3(0,.1,46), Vector3(2,.1,40), Vector3(4,.1,31), Vector3(10,.1,22), Vector3(14,.1,14), Vector3(14,.1,9.4)]
	for q in L:
		P.stance(true, false); await tp(q); var r: PackedVector2Array = []
		for k in 40: await get_tree().process_frame

		aim_route(); await wait(.7); n += 1; await shot("route%02d" % n)
	await tp(Vector3(14,.1,9)); P._find_target(); print("prompt ", P.prompt); P.interact(); await wait(1.2); P.stance(false,true); P.bot_dir = Vector3(0,0,-1); await wait(1.0); aim_route(); await wait(.4); await shot("intake_in")
	for q in [Vector3(14,.1,4), Vector3(12,.1,0), Vector3(12,.1,-6), Vector3(8,.1,-14), Vector3(3,.1,-14), Vector3(-2,.1,-19), Vector3(-4,.1,-24), Vector3(-9,.1,-29), Vector3(-14,.1,-37), Vector3(-9,.1,-47), Vector3(-2,.1,-54), Vector3(0,.1,-57.5)]:
		P.bot_dir = Vector3.ZERO; P.stance(true,false); await tp(q); await wait(.9); aim_route(); await wait(.6); n += 1; await shot("route%02d" % n)
func aim_route():
	var a := P.global_position as Vector3; var r = M.hud.map.pts; var acc := 0.0
	if r.size() < 2: return
	for i in r.size():
		var v := Vector2(r[i].x - a.x, r[i].y - a.z)
		if v.length() > 3 or i == r.size()-1: P.yaw = atan2(-v.x, -v.y); P.pitch = -.12; return
