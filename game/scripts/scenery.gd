extends RefCounted
## What makes it a place: the quay crane, masts, the drowned dish field, paint on the ground, screens, steam and alarm lamps.
var L; var alarms: Array = []; var blink: ShaderMaterial; var screens: Array = []
func _init(l): L = l
func shade(n: String, p := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % n)
	for k in p: m.set_shader_parameter(k, p[k])
	return m
## a bar between two points
func beam(a: Vector3, b: Vector3, t: float, m: Material, solid := false) -> MeshInstance3D:
	var v := b - a; var mi: MeshInstance3D = L.box((a + b) / 2, Vector3(t, v.length(), t), m, solid); var y := v.normalized(); var x := y.cross(Vector3.FORWARD if absf(y.y) > .9 else Vector3.UP).normalized(); mi.basis = Basis(x, y, x.cross(y)); return mi
func ball(p: Vector3, r: float, m: Material):
	var mi := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = r; s.height = r * 2; s.radial_segments = 10; s.rings = 6; mi.mesh = s; mi.material_override = m; mi.position = p; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; L.world.add_child(mi)
func yard():
	blink = shade("blink"); _crane(); _pier(); _paint()
	mast(Vector3(-35.5, -2, -12), 40); mast(Vector3(34, -2, -14), 34); mast(Vector3(33.5, -2, 33), 26)
	for p in [[6.6, 4.5, 6.0, 5.5], [8.0, 4.5, -4.0, 7.0], [-14.5, 4.5, 4.0, 6.0], [-15.6, 4.5, -16.0, 8.0], [15.5, 4.5, -18.5, 6.0]]:   # whips on the roof
		beam(Vector3(p[0], p[1], p[2]), Vector3(p[0], p[1] + p[3], p[2]), .05, Mats.get_mat("steel")); ball(Vector3(p[0], p[1] + p[3], p[2]), .07, blink)
	for q in [[-2.0, 41.5, 1.5, 3.2], [9.0, 34.0, 1.3, 2.6], [-6.5, 16.5, 1.4, 3.0], [3.0, 5.6, 0, 0], [16.5, 11.0, 1.3, 2.6]]:
		if q[3] > 0: L.box(Vector3(q[0], .012, q[1]), Vector3(.9, .03, .6), Mats.get_mat("darkmetal"), false); steam(Vector3(q[0], 0, q[1]), q[2], q[3])
	steam(Vector3(3, 5.4, 2), 1.4, 2.6); steam(Vector3(-4, 5.4, -7), 1.4, 2.4)
	for p in [Vector3(-2.2, 3.9, 8.45), Vector3(2.2, 3.9, 8.45), Vector3(-17.2, 4.2, 8.45), Vector3(17.2, 4.2, 8.45), Vector3(0, 3.7, -4.35), Vector3(-10, 3.7, -21.6)]: alarm(p)
func steam(p: Vector3, w: float, h: float):
	var mi := MeshInstance3D.new(); mi.mesh = QuadMesh.new(); mi.material_override = shade("steam", {"noise": L.noise_tex}); mi.scale = Vector3(w, h, 1); mi.position = p; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-1.5, 0, -1.5), Vector3(3, 1.4, 3)); mi.visibility_range_end = 38; L.add_child(mi)
func alarm(p: Vector3):
	L.box(p, Vector3(.16, .20, .16), Mats.get_mat("darkmetal"), false); var m := Mats.glow(Color(1, .05, .02), 0.0); var mi := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = .11; s.height = .2; s.radial_segments = 12; s.rings = 6; mi.mesh = s; mi.material_override = m; mi.position = p + Vector3.DOWN * .15; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; L.add_child(mi)
	var o := OmniLight3D.new(); o.light_color = Color(1, .07, .03); o.omni_range = 11; o.light_energy = 0; o.visible = false; o.position = p + Vector3(0, -.35, .35 if p.z > 0 else -.35); L.add_child(o); alarms.append([o, m])
## red lamps turn while the station is hunting you
var _al := 0.0
func tick(dt: float):
	var want := 1.0 if G.phase == "alert" else 0.0
	if want == 0.0 and _al == 0.0: return
	_al = move_toward(_al, want, dt * 1.5); var i := 0
	for a in alarms: i += 1; var k: float = _al * pow(maxf(0.0, sin(G.time * 5.2 + i * 1.1)), 2.0) if G.power else 0.0; a[0].visible = k > .01; a[0].light_energy = k * 5.0; a[1].emission_energy_multiplier = k * 9.0
func mast(p: Vector3, h: float):
	var st := Mats.get_mat("darkmetal"); var r := .55; var n := int(h / 2.2); var c := []
	for k in 3: c.append(Vector3(cos(k * TAU / 3) * r, 0, sin(k * TAU / 3) * r)); beam(p + c[k], p + c[k] + Vector3.UP * h, .09, st)
	for i in n:
		for k in 3: var a: Vector3 = p + c[k] + Vector3.UP * i * h / n; var b: Vector3 = p + c[(k + 1) % 3] + Vector3.UP * (i + 1) * h / n; beam(a, b, .045, st)
	for y in [h, h * .66, h * .33]: ball(p + Vector3(0, y, 0), .22, blink)
	for k in 3: L.cable(p + Vector3.UP * h * .9, p + Vector3(cos(k * TAU / 3 + .5) * h * .32, 0, sin(k * TAU / 3 + .5) * h * .32), .25, .025)
	for y in [.55, .72, .84]: beam(p + Vector3(-1.4, h * y, 0), p + Vector3(1.4, h * y, 0), .06, st)
func _crane():
	var y := Mats.get_mat("ypaint"); var d := Mats.get_mat("darkmetal"); var x0 := 18.6; var x1 := 27.4; var z0 := 50.2; var z1 := 56.8; var H := 17.0
	for x in [x0, x1]:
		for z in [z0, z1]: L.box(Vector3(x, H / 2, z), Vector3(.75, H, .75), y); L.box(Vector3(x, .35, z), Vector3(1.3, .7, 1.9), d)
		L.box(Vector3(x, 4.6, (z0 + z1) / 2), Vector3(.5, .7, z1 - z0), y, false); L.box(Vector3(x, H, (z0 + z1) / 2), Vector3(.8, 1.0, z1 - z0 + 1.2), y, false); beam(Vector3(x, 5, z0), Vector3(x, H - .4, z1), .28, y); beam(Vector3(x, 5, z1), Vector3(x, H - .4, z0), .28, y)
	for z in [z0, z1]: L.box(Vector3((x0 + x1) / 2, H + .1, z), Vector3(x1 - x0, .9, .7), y, false)
	for x in [21.4, 24.6]:
		L.box(Vector3(x, H + 1.0, 62.0), Vector3(.5, 1.0, 40), y, false)
		for k in 13: beam(Vector3(x, H + 1.5, 43.5 + k * 3.0), Vector3(x, H + 3.0, 45.0 + k * 3.0), .14, y); beam(Vector3(x, H + 3.0, 45.0 + k * 3.0), Vector3(x, H + 1.5, 46.5 + k * 3.0), .14, y)
		L.box(Vector3(x, H + 3.0, 62.0), Vector3(.2, .2, 37), y, false)
	for k in 14: L.box(Vector3(23, H + .9, 43 + k * 2.9), Vector3(3.2, .2, .25), d, false)
	L.box(Vector3(23, H + 2.6, 47.5), Vector3(4.2, 2.8, 5.0), Mats.get_mat("gpaint"), false); L.box(Vector3(23, H - .8, 63.5), Vector3(2.0, 2.0, 2.2), Mats.get_mat("gpaint"), false); L.box(Vector3(23, H - .7, 64.62), Vector3(1.7, 1.0, .05), Mats.get_mat("warmglow"), false)
	for x in [21.6, 24.4]: beam(Vector3(x, H + 1, 53.5), Vector3(23, H + 11, 53.5), .34, y)
	for z in [80.0, 68.0, 44.0]: beam(Vector3(23, H + 11, 53.5), Vector3(23, H + 1.6, z), .09, d)
	ball(Vector3(23, H + 11.3, 53.5), .26, blink); ball(Vector3(23, H + 2.2, 82), .24, blink); ball(Vector3(23, H + 4.3, 45.2), .2, blink)
	L.cable(Vector3(22.6, H + .4, 70), Vector3(22.6, 7.6, 70), 0, .03); L.cable(Vector3(23.4, H + .4, 70), Vector3(23.4, 7.6, 70), 0, .03); L.box(Vector3(23, 7.4, 70), Vector3(5.6, .35, 2.2), y, false)
	for k in 26: L.box(Vector3(x0 - .52, .9 + k * .6, z0), Vector3(.05, .05, .5), d, false)
	for x in [x0, x1]: for z in [z0, z1]: for k in 4: L.box(Vector3(x, .9 + k * .5, z), Vector3(.77, .24, .77), Mats.get_mat("black"), false)
	var f: Dictionary = L.light(Vector3(23, H - .2, 53.5), 24, 26, Color(.78, .90, 1), 34, true, true, 1.2); f.energy = .55; L.streak(f, Vector3(23, H - .2, 53.5), Color(.7, .85, 1), .30, 0.0, .9); L.box(Vector3(23, H - .1, 53.5), Vector3(1.2, .16, .5), Mats.get_mat("lamp"), false)
	var tx: Label3D = Label3D.new(); tx.text = "KRAN 4"; tx.font_size = 96; tx.pixel_size = .010; tx.position = Vector3(23, H + 2.6, 44.96); tx.rotation.y = PI; tx.modulate = Color(.8, .78, .7); tx.shaded = true; tx.double_sided = false; L.world.add_child(tx)
## lanterns down the pier: the first thing you walk along
func _pier():
	var bulb := Mats.glow(Color(1, .70, .34), 5.0); bulb.resource_name = "bulb"; var w := Mats.get_mat("wood"); var last := {}
	for z in [68.6, 64.4, 60.2]:
		for x in [-2.45, 2.45]:
			L.box(Vector3(x, 1.25, z), Vector3(.14, 2.5, .14), w, false); var top := Vector3(x, 2.46, z)
			if last.has(x):
				L.cable(last[x], top, .30, .012); for k in [.2, .4, .6, .8]: ball((last[x] as Vector3).lerp(top, k) + Vector3.DOWN * (.30 * 4 * k * (1 - k) + .07), .045, bulb)
			last[x] = top
		var o := OmniLight3D.new(); o.position = Vector3(0, 2.1, z - 1.6); o.omni_range = 5.0; o.light_energy = .85; o.light_color = Color(1, .68, .34); L.world.add_child(o)
	for x in [-2.45, 2.45]:
		var end := Vector3(x * 1.9, 2.5, 57.2); L.box(Vector3(end.x, 1.25, end.z), Vector3(.14, 2.5, .14), w, false); L.cable(last[x], end, .3, .012); for k in [.2, .4, .6, .8]: ball((last[x] as Vector3).lerp(end, k) + Vector3.DOWN * (.30 * 4 * k * (1 - k) + .07), .045, bulb)
	L.streak({}, Vector3(-2.45, 2.4, 60.2), Color(1, .68, .34), .22, 0.0, .3); L.streak({}, Vector3(2.45, 2.4, 60.2), Color(1, .68, .34), .22, 0.0, .3)
func _strip(a: Vector2, b: Vector2, w := .12, m: Material = null):
	var v := b - a; L.box(Vector3((a.x + b.x) / 2, .006, (a.y + b.y) / 2), Vector3(v.length(), .012, w), m if m else _pm, false, 1, -v.angle()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
var _pm: Material; var _pw: Material
func _paint():
	_pm = Mats.paint(Color(.50, .33, .05), .46, .5, .6, 2.0); _pw = Mats.paint(Color(.42, .43, .42), .46, .5, .6, 2.0)
	for x in [-3.5, 3.5]: for k in 7: _strip(Vector2(x, 15.2 + k * 4.1), Vector2(x, 18.2 + k * 4.1))
	for k in 6: _strip(Vector2(-2.0 + k * .7, 9.0), Vector2(-2.6 + k * .7 + .1, 10.6), .22)   # keep clear, at the voice lock
	_strip(Vector2(-2.7, 8.9), Vector2(2.7, 8.9)); _strip(Vector2(-2.7, 10.7), Vector2(2.7, 10.7)); _strip(Vector2(-2.7, 8.9), Vector2(-2.7, 10.7)); _strip(Vector2(2.7, 8.9), Vector2(2.7, 10.7))
	_strip(Vector2(-30, 56.9), Vector2(-3.4, 56.9), .18); _strip(Vector2(3.4, 56.9), Vector2(29.5, 56.9), .18)
	for q in [[-8, 42.2, "A 1"], [-15.2, 33.6, "A 2"], [-16.6, 17.6, "B 4"], [12.5, 28.9, "C 2"], [14.4, 19.0, "C 5"], [7.8, 37.6, "D 1"], [0, 21.0, "SLOW"], [0, 40.5, "QUIET\nZONE"]]:
		var l := Label3D.new(); l.text = q[2]; l.font_size = 128; l.pixel_size = .0075 if q[2].length() < 4 else .0080; l.position = Vector3(q[0], .02, q[1]); l.rotation = Vector3(-PI / 2, 0, 0); l.modulate = Color(.42, .42, .38, .34); l.outline_size = 0; l.shaded = true; l.double_sided = false; L.world.add_child(l)
## a channel buoy the last storm threw over the wall. Its lamp never got the news
func _buoy(p: Vector3, lean: Vector3):
	var n := Node3D.new(); n.position = p; n.rotation = lean; L.world.add_child(n); var red := Mats.paint(Color(.46, .055, .04), .5, .45); var wt := Mats.paint(Color(.55, .55, .50), .5, .45); var st := Mats.get_mat("darkmetal")
	var cyl := func(y: float, h: float, r0: float, r1: float, m: Material): var mi := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = r1; c.bottom_radius = r0; c.height = h; c.radial_segments = 20; c.rings = 1; mi.mesh = c; mi.material_override = m; mi.position = Vector3(0, y, 0); n.add_child(mi)
	cyl.call(.05, .7, .7, 1.45, red); cyl.call(.62, .46, 1.45, 1.45, red); cyl.call(.62, .10, 1.52, 1.52, st); cyl.call(.95, .22, 1.40, .85, wt); cyl.call(3.35, .12, .50, .50, st); cyl.call(3.55, .30, .16, .16, st); cyl.call(2.2, .46, .20, .30, Mats.paint(Color(.36, .26, .08), .3, .5))
	for k in 4:
		var a := k * PI / 2 + .4; var c0 := Vector3(cos(a) * .82, 1.0, sin(a) * .82); var c1 := Vector3(cos(a) * .42, 3.35, sin(a) * .42); var c2 := Vector3(cos(a + PI / 2) * .42, 3.35, sin(a + PI / 2) * .42)
		for q in [[c0, c1], [c0.lerp(c1, .45), c0.lerp(c1, .45).rotated(Vector3.UP, PI / 2)], [c0, c2]]:
			var v: Vector3 = q[1] - q[0]; var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(.06, .06, v.length()); mi.mesh = bm; mi.material_override = red; mi.transform = Transform3D(Basis.looking_at(v.normalized(), Vector3.RIGHT), (q[0] + q[1]) / 2); n.add_child(mi)
	var top: Vector3 = p + n.basis * Vector3(0, 3.85, 0); ball(top, .16, blink); var o := OmniLight3D.new(); o.position = top + Vector3(0, .1, 0); o.omni_range = 7.5; o.light_color = Color(1, .22, .10); o.light_energy = 1.1; o.shadow_enabled = false; L.world.add_child(o)
	L._col(n, Vector3(2.5, 1.9, 2.5), 1, Vector3(0, .6, 0)); L.cable(p + n.basis * Vector3(1.2, .3, 0), p + Vector3(3.6, .05, 1.4), .02, .05)
## the flooded court is an ear: dishes that still listen
func court():
	_buoy(Vector3(-2.0, .15, -45.6), Vector3(.20, .5, -.26))
	for d in [[Vector3(15.6, -.25, -28.4), 2.3, 2.5], [Vector3(10.6, -.25, -52.6), 2.0, .5], [Vector3(-9.0, -.25, -38.6), 1.9, .9], [Vector3(-17.4, -.25, -33.4), 1.6, -.6]]:
		L.put("dish", d[0], d[2], false, d[1]); var n := Node3D.new(); n.position = d[0]; L.world.add_child(n); L._col(n, Vector3(.55 * d[1], 3.0, .55 * d[1]), 1, Vector3(0, 1.5, 0)); L.box(d[0] + Vector3(0, .12, 0), Vector3(1.0 * d[1], .5, 1.0 * d[1]), L.m_conc, true, 1, d[2])
		ball(d[0] + Vector3(0, 3.25 * d[1], 0), .09, blink)
	for d in [[Vector3(26.5, -1, -33), 4.2, -1.9], [Vector3(-27.5, -1, -44), 4.6, 1.6], [Vector3(25.5, -1, -55), 3.4, -2.4]]: L.put("dish", d[0], d[2], false, d[1]); ball(d[0] + Vector3(0, 3.25 * d[1], 0), .16, blink)
	for q in [[-3.0, -29.5], [2.4, -48.6], [-15.9, -39.8], [9.0, -44.5], [-6.0, -53.8], [5.4, -31.6]]:   # cable posts standing in the water
		L.box(Vector3(q[0], .35, q[1]), Vector3(.16, 1.3, .16), Mats.get_mat("wood"), false); ball(Vector3(q[0], 1.05, q[1]), .05, blink)
func screen(p: Vector3, r: float, w: float, h: float, seed_: float, c: Color):
	var mi := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(w, h); mi.mesh = q; var m := shade("screen", {"seed": seed_, "col": c}); mi.material_override = m; mi.position = p; mi.rotation.y = r; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; L.add_child(mi); screens.append(m)
func power(on: bool): for m in screens: m.set_shader_parameter("on", 1.0 if on else 0.0)
func inside():
	var dm := Mats.get_mat("darkmetal"); var gr := Color(.25, 1, .55); var am := Color(1, .62, .22); var cy := Color(.35, .80, 1)
	# comms room: the listening wall
	for i in 5:
		for k in 2: var z := -10.9 - i * 1.15; var y := 1.55 + k * .78; if i > 3 and k == 0: continue
		var z2 := -5.9 - i * 1.06
		for k in 2: L.box(Vector3(17.80, 1.62 + k * .76, z2), Vector3(.10, .72, 1.0), Mats.get_mat("black"), false); screen(Vector3(17.74, 1.62 + k * .76, z2), -PI / 2, .90, .62, i * 3 + k * 2, [gr, am, cy][(i + k) % 3])
	var g := OmniLight3D.new(); g.position = Vector3(16.6, 2.0, -8.0); g.omni_range = 5.5; g.light_energy = .9; g.light_color = Color(.45, 1, .75); L.world.add_child(g)
	# lobby: the station's crest and a live trace behind the desk
	L.box(Vector3(-5.86, 2.0, -.1), Vector3(.05, 1.3, 2.5), Mats.get_mat("black"), false); screen(Vector3(-5.82, 2.0, -.1), PI / 2, 2.35, 1.15, 0, am)
	# server hall: a lit rail over every rack row, cable trays, floor markings
	var strip := Mats.glow(Color(.25, .85, 1), 2.6); strip.resource_name = "strip"
	for x in [-15.2, -12.6, -7.4, -4.8, 1.4, 3.9]:
		L.box(Vector3(x, 2.16, -10.3), Vector3(.10, .035, 6.4), strip, false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; L.box(Vector3(x, 3.05, -10.3), Vector3(.5, .07, 7.2), dm, false)
		for z in [-7.0, -13.4]: beam(Vector3(x, 3.05, z), Vector3(x, 4.1, z), .03, dm)
	for x in [-10.0, -1.7]: var o := OmniLight3D.new(); o.position = Vector3(x, 2.3, -10.4); o.omni_range = 6.5; o.light_energy = .75; o.light_color = Color(.30, .80, 1); o.light_specular = .3; L.world.add_child(o)
	for a in [[-10.0, -5.3, -10.0, -12.2], [-1.6, -5.3, -1.6, -16.6]]:
		for s in [-.75, .75]: var v := Vector2(a[0] + s, a[1]); L.box(Vector3(v.x, .036, (a[1] + a[3]) / 2), Vector3(.07, .012, absf(a[3] - a[1])), _pm, false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
