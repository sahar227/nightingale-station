extends Node
## Dev harness: --dev shots <name...> | --dev sim
var pass_n := 0; var fail_n := 0
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; var a := Array(OS.get_cmdline_user_args()); var i := a.find("--dev"); var m: String = a[i + 1]; var r := a.slice(i + 2); if DisplayServer.get_name() != "headless": get_window().mode = Window.MODE_WINDOWED; get_window().size = Vector2i(1600, 900)
	print("dev start ", Time.get_ticks_msec()); RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	if m == "parse": for p in ["scripts", "dev"]: for f in DirAccess.get_files_at("res://" + p): if f.ends_with(".gd"): load("res://%s/%s" % [p, f])
	if m == "shots": await shots(r)
	if m == "stats": await stats()
	if m == "film": await film(r[0], r[1], int(r[2]) if r.size() > 2 else 3)
	if m == "sim":
		var sc = load("res://dev/sim.gd"); if not sc.can_instantiate(): print("  FAIL sim.gd does not parse"); get_tree().quit(1); return
		var sm = sc.new(); add_child(sm); await sm.run("after" if G.has_meta("after_death") and G.get_meta("after_death") else r[0])
	print("DEVDONE"); get_tree().quit()
func snap(n: String):
	for k in 3: await get_tree().process_frame
	if OS.has_feature("web"): print("SNAP ", n); await wait(.7); return
	var o := OS.get_environment("OUT"); get_viewport().get_texture().get_image().save_png("res://dev/" + ("look/%s_%s.png" % [o, n] if o != "" else "s_%s.png" % n))
func until_said(id: String): while not G.said.has(id): await get_tree().process_frame
func wait(t: float): await get_tree().create_timer(t).timeout
func shots(names: Array):
	for a in OS.get_cmdline_user_args(): # profiling switches
		if a == "offpose": for g in G.guards + [G.player, G.listener]: g.pose.active = false
		if a == "offsim": get_parent().process_mode = Node.PROCESS_MODE_INHERIT; for g in G.guards + [G.player, G.listener]: g.model.hide()
	var M = get_parent(); await wait(.5)
	var L := {"title": null, "top": [Vector3(0, 78, 5), Vector3(0, 0, 4.9)], "quay": [Vector3(-14, 2.0, 55), Vector3(14, 6.5, 53)], "comms": [Vector3(8, 2.2, -6), Vector3(17, 1.5, -10)], "pier": [Vector3(3, 2.2, 71), Vector3(-1, 1.5, 55)], "yard": [Vector3(1, 2.4, 45), Vector3(0, 2, 20)], "door": [Vector3(3.5, 2, 15), Vector3(1, 1.8, 8)], "lobby": [Vector3(3, 2.2, 6.5), Vector3(-3, 1, -3)], "server": [Vector3(-3.0, 2.4, -5.2), Vector3(-9, 1, -14)], "court": [Vector3(-4, 1.9, -23.6), Vector3(0, 3.0, -50)], "choir": [Vector3(2.4, 1.9, -59.5), Vector3(0, 1.7, -64)], "drain": [Vector3(-27.7, .1, 42), Vector3(-27.7, -.6, 20)], "roof": [Vector3(14, 7.5, 6), Vector3(-6, 5, -12)], "barracks": [Vector3(8, 2.3, -2.5), Vector3(16, .8, 4)]}
	for n in names:
		if n.begins_with("off") or n in ["easy", "info"]: continue
		if n == "title": M.tcam.current = true; M.hud.title(); M.hud.fade = 0; await wait(1.5); await snap(n); continue
		if n.begins_with("k_"):
			var L2 = G.level.lite; L2.auto = false; L2.scale = 1.0; get_viewport().scaling_3d_scale = 1.0
			match n:
				"k_s2": L2.max_shadows = 2
				"k_s1": L2.max_shadows = 1
				"k_one": L2.moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; L2.moon.directional_shadow_max_distance = 32
				"k_moon0": L2.moon.shadow_enabled = false
				"k_glow0": G.level.env.glow_enabled = false
				"k_msaa0": get_viewport().msaa_3d = 0
				"k_half": get_viewport().scaling_3d_scale = .6
			print("KNOB ", n); await wait(.6); continue
		if n.begins_with("p_"): await scene_shot(n.substr(2)); continue
		var c = L[n]; M.hud.mode = "none"; M.hud.fade = 0; M.set_process(false); M.tcam.current = true; M.tcam.fov = 65; M.tcam.near = .1; M.tcam.global_position = c[0]
		if n == "top": M.tcam.rotation = Vector3(-PI / 2, 0, 0); G.level.env.volumetric_fog_enabled = false; G.level.env.ambient_light_energy = 2
		else: M.tcam.look_at(c[1])
		await wait(1.3); await snap(n); await wait(.6); var f0 := Engine.get_frames_drawn(); var t0 := Time.get_ticks_msec(); await wait(1.2); if "info" in names: drawinfo()
		print(n, " scale=%.2f" % (G.level.lite.scale if G.level.lite else 1.0), " avgfps=", snappedf((Engine.get_frames_drawn() - f0) * 1000.0 / (Time.get_ticks_msec() - t0), .1), " cpu=", snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000, .1), " phys=", snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000, .1), " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " t=", Time.get_ticks_msec(), " fps=", Engine.get_frames_per_second(), " gpu=", snappedf(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), .1))
func drawinfo():
	var vp := get_viewport().get_viewport_rid(); var V := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE; var D := RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
	print("DRAWS visible ", RenderingServer.viewport_get_render_info(vp, V, D), " shadow ", RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, D), " canvas ", RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, D))
	var cam := get_viewport().get_camera_3d(); var cnt := {}; var lit := []
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree(): continue
		var bb: AABB = n.global_transform * n.get_aabb(); var inside := true
		for pl in cam.get_frustum(): if pl.distance_to(bb.get_support(-pl.normal)) > 0: inside = false
		if not inside or n is MeshInstance3D and n.mesh == null: continue
		var p: Node = n; var k: String = "lite" if n.get_parent() == G.level else "other"
		while p: 
			if p.has_meta("prop"): k = p.get_meta("prop"); break
			if p in G.guards: k = "guard"; break
			if p == G.player: k = "player"; break
			if p == G.listener: k = "tallow"; break
			if p == G.level.world: k = "world:" + (n.get_parent().name if n.get_parent() != p else n.name); break
			p = p.get_parent()
		if k == "lite" and n.cast_shadow == 3: k = "shadowmesh"
		cnt[k] = cnt.get(k, 0) + (n.mesh.get_surface_count() if n is MeshInstance3D else 1)
	for l in get_tree().root.find_children("*", "Light3D", true, false): if l.is_visible_in_tree() and l.shadow_enabled: lit.append([l.get_class(), snappedf(l.global_position.distance_to(cam.global_position), .1), l.get("spot_range")])
	print("SURF ", cnt); print("SHADOWED ", lit)
func _calm():
	G.player.bot_dir = Vector3.ZERO
	for i in G.guards.size(): if i != 1: G.guards[i].global_position = Vector3(-28 + i, .1, 12); G.guards[i].route = []; G.guards[i].goto(G.guards[i].global_position)
func scene_shot(n: String):
	var M = get_parent(); var P = G.player; M.set_process(false); P.bot = true
	if not G.started: M.begin(); G._radio_q.clear(); M.hud.help_t = 0; M.hud.fade = 0; M.hud.fade_to = 0
	match n:
		"start": P.global_position = Vector3(0, .1, 60); P.bot_dir = Vector3(0, 0, -1); await wait(1.2)
		"sneak": P.global_position = Vector3(-10, .1, 53); P.yaw = .7; P.crouch = false; P.toggle_crouch(); P.bot_dir = Vector3(-.3, 0, -.6); await wait(1.0)
		"vend": P.bot_dir = Vector3.ZERO; P.global_position = Vector3(2.5, .1, 28); P.yaw = .9; P.toggle_disguise(); var g = G.guards[2]; g.global_position = Vector3(0, .1, 30); g.drink_cd = 0; await wait(9); 
		"alert": P.global_position = Vector3(0, .1, 34); P.yaw = PI * .05; G.guards[1].global_position = Vector3(0, .1, 27); G.guards[1].become_alert(true); await wait(1.0)
		"listener": P.global_position = Vector3(-12, .1, -31); P.yaw = -.5; await wait(1.2)
		"dog": P.global_position = Vector3(9, .1, 40); P.yaw = -1.5; G.dog.global_position = Vector3(12.5, .1, 40.5); G.dog_friend = true; G.dog.friend = true; G.dog.state = "follow"; await wait(1.5)
		"flash": P.global_position = Vector3(-2, .1, 38); P.yaw = .15; P.bot_dir = Vector3(0, 0, -.7); await wait(.7); G.weather.strike(); await wait(.12)
		"roof": P.global_position = Vector3(8, 4.6, 6); P.yaw = .5; P.bot_dir = Vector3(-.4, 0, -.6); await wait(1.2)
		"inside": P.global_position = Vector3(3, .1, 5.8); P.yaw = .5; P.crouch = false; P.toggle_crouch(); P.bot_dir = Vector3(-.3, 0, -.5); await wait(1.0)
		"crawl": _calm(); P.global_position = Vector3(4, .1, 24.6); P.yaw = .75; P.pitch = -.12; P.stance(false, true); P.bot_dir = Vector3(0, 0, -1); await wait(1.3); G.guards[1].global_position = Vector3(1.4, .1, 21); G.guards[1].facing = 2.6; await wait(.6)
		"duct": _calm(); P.global_position = Vector3(-17.2, .1, -7); P.yaw = 0; P.pitch = -.05; P.stance(false, true); P.bot_dir = Vector3(0, 0, -1); await wait(1.4)
		"hole": _calm(); P.global_position = Vector3(-20, .1, 47.6); P.yaw = .6; P.pitch = -.15; P.stance(false, true); P.bot_dir = Vector3(0, 0, -1); await wait(1.3)
		"intake": _calm(); P.global_position = Vector3(14, .1, 9.6); P.yaw = .5; P.facing = PI; await wait(.6)
		"map1": P.global_position = Vector3(-3, .1, 57); P.yaw = -.2; P.stance(true, false); await wait(2.0)
		"map2": G.checkpoint = 1; P.global_position = Vector3(8.6, .1, 14.6); P.yaw = .5; P.stance(true, false); await wait(.3); P.global_position = Vector3(6.3, .1, 12.1); await wait(2.4)
		"map3": G.checkpoint = 2; M.hud.objective(M.obj(2)); P.global_position = Vector3(12, .1, 2); P.yaw = .2; await wait(1.6)
		"crouch2": _calm(); P.global_position = Vector3(0, .1, 41); P.yaw = PI / 2; P.stance(true, false); P.bot_dir = Vector3(0, 0, -1); await wait(1.45)
		"crouch": _calm(); P.global_position = Vector3(0, .1, 41); P.yaw = 1.0; P.stance(true, false); P.bot_dir = Vector3(0, 0, -1); await wait(1.2)
		"idlec": _calm(); P.global_position = Vector3(0, .1, 40); P.yaw = 1.8; P.stance(true, false); await wait(1.2)
		"cover": _calm(); P.global_position = Vector3(-3.6, .1, 38.6); P.yaw = -1.1; P.stance(true, false); P.bot_dir = Vector3(1, 0, 0); G.guards[1].global_position = Vector3(1.4, .1, 34.5); G.guards[1].facing = -.6; await wait(1.4)
		"held": _calm(); var g = G.guards[1]; g.global_position = Vector3(0, .1, 26); g.facing = PI; g.route = []; g.home = g.global_position; g.home_f = PI; P.global_position = Vector3(.2, .1, 28.3); P.yaw = .04; P.pitch = -.1; P.facing = PI; P.bot_aim = true; await wait(1.6)
		"choke": _calm(); var g = G.guards[1]; g.global_position = Vector3(0, .1, 26); g.facing = PI; P.global_position = Vector3(0, .1, 26.9); P.yaw = 1.1; P.pitch = -.1; P._find_target(); P.interact(); await wait(.9)
		"down": _calm(); var g = G.guards[1]; g.global_position = Vector3(0, .1, 26); g.facing = PI; P.global_position = Vector3(1.2, .1, 28); P.yaw = .3; P.pitch = -.35; g.taken(P); await wait(3.0)
		"drag": _calm(); var g = G.guards[1]; g.global_position = Vector3(0, .1, 26); g.facing = PI; P.global_position = Vector3(.8, .1, 26.6); P.yaw = 1.2; P.pitch = -.2; g.taken(P); await wait(2.6); P.global_position = g.global_position + Vector3(.7, 0, .2); await wait(.2); P._find_target(); P.interact(); P.bot_dir = Vector3(1, 0, .3); await wait(2.0)
		"carry": _calm(); var g = G.guards[1]; g.route = []; g.global_position = Vector3(1, .1, 53.5); P.global_position = Vector3(5, .1, 51); g.taken(null); await wait(2.6); P.global_position = g.global_position + Vector3(.8, .1, 0); await wait(.2); P._find_target(); P.interact(); await wait(1.8); P.yaw = -2.4; P.bot_dir = Vector3(-.6, 0, .5); await wait(1.0)
		"walk": _calm(); P.global_position = Vector3(0, .1, 40); P.yaw = 2.6; P.bot_dir = Vector3(0, 0, -1); await wait(1.4)
		"run": _calm(); P.global_position = Vector3(0, .1, 42); P.yaw = 1.2; P.bot_sprint = true; P.bot_dir = Vector3(0, 0, -1); await wait(1.3)
		"choir": M.set_process(true); P.global_position = Vector3(0, .1, -58.6); G.checkpoint = 4; M.choir_scene(); await wait(5)
		"gate": _calm(); P.bot = false; P.global_position = Vector3(.6, .1, 50.5); P.yaw = -.1; G.add_tape("clear", "g1_clear"); await wait(1.6)
		"feed": _calm(); P.bot = false; G.checkpoint = 3; M.hud.objective("The tower is sealed. Cut its power feeds  0 / 3"); P.global_position = Vector3(13.2, .1, -36.9); P.yaw = -.35; P.stance(true, false); await wait(1.4)
		"tower": _calm(); P.bot = false; G.checkpoint = 3; G.feeds = [0]; P.global_position = Vector3(1.5, .1, -48); P.yaw = .1; P.stance(true, false); await wait(1.2)
		"gossip": P.bot = false; G.checkpoint = 2; P.global_position = Vector3(2.6, .1, -6.5); P.yaw = .3; P.stance(true, false); await wait(4.5)
		"wheel":
			_calm(); for k in ["clear", "pass", "come", "whistle", "snore"]: G.add_tape(k, "g1_clear")
			P.wheel = true; P.wheel_i = 1; await wait(.3)
		"reveal": M.set_process(true); P.global_position = Vector3(0, .1, -59.2); G.checkpoint = 4; M.choir_scene(); await until_said("e2m"); await wait(1.3)
		"keys": M.hud.mode = "pause"; M.hud.page = "keys"; M.hud.sel = 6; await wait(.3)
		"board", "paged": P.bot = false; G.checkpoint = 2; G.add_tape("clear", "g1_clear"); G.add_tape("pass", "s_pass"); P.global_position = G.level.BOARD + Vector3(0, .1, .25); P.yaw = 0; P.pitch = -.1; P.stance(true, false); await wait(5.5); if n == "paged": G.chatted = true; M.page(); await wait(float(OS.get_environment("AT")) if OS.get_environment("AT") != "" else 4.2)
		"horn", "called": _calm(); P.bot = false; G.checkpoint = 3; G.feeds = [0]; G.add_tape("pass", "s_pass"); G.listener.global_position = G.listener.POST; M.hud.objective(M.obj(3)); P.global_position = G.level.HORN + Vector3(.1, .1, .75); P.yaw = 0 if n == "horn" else 1.0; P.stance(true, false); await wait(1.5); M.hud.objective(M.obj(3)); if n == "called": G.level.call_away(); await wait(5.0)
		"masts": _calm(); P.bot = false; G.checkpoint = 3; G.feeds = [0]; P.global_position = Vector3(-6, .1, -34); P.yaw = 1.3; await wait(1.0)
		"crank": _calm(); P.bot = false; G.checkpoint = 3; G.feeds = [0, 1]; M.hud.objective(M.obj(3)); P.global_position = Vector3(-17.6, .1, -42.6); P.yaw = 1.2; P.facing = -PI / 2; P.stance(true, false); await wait(.6); G.level.cut_feed(2); await wait(2.0)
		"sentry": _calm(); P.bot = false; G.checkpoint = 3; G.feeds = [0, 1, 2]; M.hud.objective(M.obj(3)); P.global_position = Vector3(-15.5, .1, -43.5); P.yaw = -.95; P.stance(true, false); G.listener.global_position = Vector3(-5, .1, -44); G.listener.sentry(); await wait(4.0); G.radio("lie", false, true); await wait(.7)
		"grab": _calm(); P.bot = false; G.checkpoint = 3; P.global_position = Vector3(2, .1, -31); G.listener.global_position = Vector3(3.2, .1, -31.6); G.grab_grace = 0; await wait(.2); G.listener.grab(); await wait(1.35)
		"thrown": G.listener.st = 1.02; await wait(.42)
		"landed": await wait(.75)
		"pull", "mic":
			M.set_process(true); P.global_position = Vector3(0, .1, -59.2); G.checkpoint = 4; if n == "mic": G.add_tape("clear", "g1_clear")
			M.choir_scene(); for i in 7: await wait(.7); M.hud.skip = true
			while M._feed.is_empty(): await wait(.3); M.hud.skip = true
			await wait(.4); (M._pull if n == "pull" else M._mic).call(M._feed[0 if n == "pull" else 1]); await wait(1.5 if n == "pull" else 2.0)
		"free": M.set_process(true); P.global_position = Vector3(0, .1, -58.6); G.checkpoint = 4; M.choir_scene(); await wait(2); M.hud.skip = true; await wait(.6); M.hud.skip = true; await wait(.8); M.hud.skip = true; await wait(3.0)
		"settings", "controls", "records", "credits": M.hud.story = false; M.hud.mode = "pause"; M.hud.page = n.substr(2) if n.begins_with("p_") else n; await wait(.3)
		"spot": _calm(); P.bot = false; P.global_position = Vector3(0, .1, 34); P.yaw = .5; var g = G.guards[1]; g.global_position = Vector3(1, .1, 25); G.guards = [g]; P._look_idle = 9; g.become_alert(true); await get_tree().create_timer(.75, true, false, true).timeout
		"choice": M.hud.story = true; await wait(.3)
		"end": M._end(1); await wait(14)
		"rank": M.hud.results(); await wait(4.2)
	if n in ["down", "choke", "held", "drag"]:
		var t: Vector3 = (P.global_position if n == "cover" else G.guards[1].global_position) + Vector3.UP * (.2 if n == "down" else .9); M.tcam.current = true; M.tcam.near = .05; M.tcam.fov = 50; M.tcam.global_position = t + (Vector3(-1.0, 1.7, 2.0) if n == "down" else Vector3(-2.2, .5, 1.6)); M.tcam.look_at(t); var fl := OmniLight3D.new(); M.add_child(fl); fl.position = M.tcam.position + Vector3.UP; fl.light_energy = 1.5; fl.omni_range = 7; await wait(.15)
	await snap("p_" + n)

## film strip: --fixed-fps 30 ... --dev film <walk|crouch|run|drag|dragturn|start> <side|front|back> [every n frames]
func film(n: String, view: String, every: int):
	var M = get_parent(); var P = G.player; M.set_process(false); P.bot = true; await wait(.3); M.begin(); G._radio_q.clear(); M.hud.help_t = 0; M.hud.fade = 0; M.hud.fade_to = 0; M.hud.hide(); G.grace = 999; _calm()
	G.level.env.volumetric_fog_enabled = false; G.level.env.ambient_light_energy = 2.2; var dir := Vector3(0, 0, -1); P.global_position = Vector3(0, .1, 41); P.yaw = 0; P.facing = PI; var g = G.guards[1]
	match n:
		"crouch", "crouchstop": P.stance(true, false)
		"run": P.bot_sprint = true
		"drag", "dragturn": g.route = []; g.global_position = Vector3(0, .1, 41); g.facing = 0.0; P.global_position = Vector3(3, .1, 41); await wait(.3); g.taken(null); await wait(3.0); var c: Vector3 = g.rag.at("Chest"); P.global_position = Vector3(c.x, .1, c.z) + Vector3(0, 0, -.75); await wait(.2); P._find_target(); P.interact(); await wait(.1)
	if n in ["toss", "stow"]:
		var at := Vector3(10, .1, 55.6) if n == "toss" else Vector3(-2.6, .1, 50.6); g.route = []; g.global_position = at; g.facing = 1.4; P.global_position = at + Vector3(3, 0, -2); await wait(.3); g.taken(null); await wait(2.6); var c: Vector3 = g.rag.at("Chest"); P.global_position = Vector3(c.x, .1, c.z) + Vector3(-.7, 0, 0); await wait(.2); P._find_target(); P.interact(); while P.busy(): await wait(.05)
		await wait(.3); P._find_target(); P.bot_dir = Vector3(0, 0, 1 if n == "toss" else -1);
		while P.prompt.contains("Let go"): await wait(.05); P._find_target()
		P.bot_dir = Vector3.ZERO; P.interact()
	elif not n.begins_with("drag"): P.bot_dir = dir; await wait(1.2)
	var l := OmniLight3D.new(); M.add_child(l); l.omni_range = 9; l.light_energy = 2.0; var c2 := Camera3D.new(); M.add_child(c2); c2.fov = 38; c2.near = .05; c2.current = true
	for k in 24:
		if n.begins_with("drag"): P.bot_dir = dir if k > (28 / every) else Vector3.ZERO
		if n == "dragturn" and k > 9: P.bot_dir = Vector3(1, 0, 0)
		if n.ends_with("stop") and k > 7: P.bot_dir = Vector3.ZERO
		for j in every:
			var p: Vector3 = P.get_global_transform_interpolated().origin + Vector3.UP * .85 + (Vector3(0, -.25, .4) if n.begins_with("drag") else Vector3.ZERO); var o: Vector3 = {"side": Vector3(-3.2 if n.begins_with("drag") else 3.2, .15, 0), "front": Vector3(.5, .2, -3.2), "back": Vector3(-1.6, .9, 2.8)}[view]
			if n in ["toss", "stow"]: p = Vector3(10, -.1, 58) if n == "toss" else Vector3(-2.6, .8, 48.9); o = Vector3(4.6, 1.5, 1.2) if n == "toss" else Vector3(4.4, 1.3, 1.6)
			c2.global_position = p + o; c2.look_at(p); l.global_position = p + o * .6 + Vector3.UP * 1.4; await get_tree().process_frame
		await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.crop(im.get_width(), im.get_height()); var h := im.get_height(); var w := h * (1.25 if n.begins_with("drag") or n in ["toss", "stow"] else .8); im = im.get_region(Rect2i(int((im.get_width() - w) / 2), 0, int(w), h)); im.resize(int(w * 360 / h), 360); im.save_png("res://dev/film/%s_%s_%02d.png" % [n, view, k])

## what is in the scene: nodes, surfaces, triangles, shadow lights
func stats():
	await wait(1.0); var by := {}; var lights := []; var tot := [0, 0, 0]
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var k := "%s" % n.get_class(); var t := 0; var sf := 1
		if n is MeshInstance3D and n.mesh:
			sf = n.mesh.get_surface_count(); for i in sf: var a = n.mesh.surface_get_arrays(i); t += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[0].size()) / 3
			k = ("skinned " if n.skin else "") + (n.mesh.resource_name if n.mesh.resource_name != "" else n.mesh.get_class())
			if n.mesh is BoxMesh or n.mesh is ArrayMesh and n.mesh.resource_name == "": k += " " + (n.get_active_material(0).resource_name if n.get_active_material(0) else "")
		if not by.has(k): by[k] = [0, 0, 0]
		by[k][0] += 1; by[k][1] += sf; by[k][2] += t; tot[0] += 1; tot[1] += sf; tot[2] += t
	var ks := by.keys(); ks.sort_custom(func(a, b): return by[a][1] > by[b][1]); print("TOTAL nodes/surfaces/tris ", tot)
	for k in ks.slice(0, 45): print("  %-44s %s" % [k, by[k]])
	for l in get_tree().root.find_children("*", "Light3D", true, false): lights.append(l)
	print("lights ", lights.size(), " shadowed ", lights.filter(func(l): return l.shadow_enabled).size(), " omni ", lights.filter(func(l): return l is OmniLight3D).size(), " omni shadow ", lights.filter(func(l): return l is OmniLight3D and l.shadow_enabled).size())
