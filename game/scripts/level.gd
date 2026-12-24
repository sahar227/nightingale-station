extends Node3D
## Nightingale Station, built in code from the Sculta prop set. North is -Z.
var P := {}; var inter: Array = []; var lockers: Array = []; var doors: Array = []; var real_vend: Array = []
var generator_pos := Vector3(12, 0, -36); var breaker_pos := Vector3(18.3, 0, 2); var power_t := 0.0; var fixer = null
var nav: NavigationRegion3D; var world: Node3D; var voice_door; var glows := {}; var room: Array = []; var noise_tex: NoiseTexture2D; var choir: Node3D; var env: Environment; var sky: ShaderMaterial; var beacon: Node3D
var hook: Node3D; var hook_state := 0; var fixtures: Array = []; var _mc := {}
var m_conc; var m_wall; var m_int; var m_floor; var m_metal; var m_roof; var m_ground; var m_wood

func _init(): G.level = self
func _ready():
	var ps: Node = load("res://assets/models/props.glb").instantiate(); Mats.apply(ps)
	for c in ps.get_children(): P[String(c.name)] = c
	noise_tex = Mats.noise()
	m_ground = wet("Asphalt031", Color(.26, .27, .29), .3, .55); m_conc = wet("Concrete034", Color(.30, .30, .29), .3, .45)
	m_wall = wet("Concrete042A", Color(.58, .60, .60), .3, 0.0, .8, 1.0); m_int = wet("PaintedMetal012", Color(.30, .37, .335), .35, 0.0, .8, .7); m_floor = wet("Tiles138", Color(.95, 1.0, 1.0), .5, 0.0, .45, .6); m_floor.set_shader_parameter("dirt", .35); m_metal = Mats.world("MetalPlates006", Color(.4, .42, .44), .5, .6, .5); m_roof = wet("Asphalt025C", Color(.6, .6, .62), .35, .6); m_wood = Mats.get_mat("wood")
	world = Node3D.new(); nav = NavigationRegion3D.new(); add_child(nav); nav.add_child(world)
	var T := Time.get_ticks_msec()
	scn = load("res://scripts/scenery.gd").new(self)
	for f in [_environment, _terrain, _yard, scn.yard, _building, scn.inside, _courtyard, scn.court, _lighthouse, _bake, _doors_init, _lite]:
		f.call()
		if OS.has_feature("editor") or "--dev" in OS.get_cmdline_user_args(): print("level %s %d ms" % [f.get_method(), Time.get_ticks_msec() - T]); T = Time.get_ticks_msec()

func wet(n: String, c: Color, s: float, p: float, rm := .62, sk := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/wet.gdshader")
	for k in [["alb", "c"], ["nrm", "n"], ["rgh", "r"]]: m.set_shader_parameter(k[0], Mats.tex(n, k[1]))
	m.set_shader_parameter("noise", noise_tex); m.set_shader_parameter("tint", c); m.set_shader_parameter("scale", s); m.set_shader_parameter("puddle", p); m.set_shader_parameter("rmul", rm); m.set_shader_parameter("streak", sk); return m

# ---------------------------------------------------------------- builders
func prop(n: String) -> MeshInstance3D:
	var c: MeshInstance3D = P[n].duplicate(); c.transform = Transform3D.IDENTITY; return c
func box(c: Vector3, s: Vector3, m: Material, solid := true, layer := 1, rot := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = s; mi.mesh = b; mi.material_override = m; mi.position = c; mi.rotation.y = rot; world.add_child(mi)
	if solid: _col(mi, s, layer)
	return mi
func _col(p: Node3D, s: Vector3, layer := 1, off := Vector3.ZERO) -> StaticBody3D:
	var sb := StaticBody3D.new(); sb.collision_layer = layer; sb.collision_mask = 0; var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = s; cs.shape = bs; cs.position = off; sb.add_child(cs); p.add_child(sb); return sb
func put(n: String, p: Vector3, rot := 0.0, solid := true, sc := 1.0) -> MeshInstance3D:
	var c := prop(n); c.set_meta("prop", n); c.position = p; c.rotation.y = rot; c.scale = Vector3.ONE * sc; world.add_child(c)
	if solid: var a := c.mesh.get_aabb(); _col(c, a.size, 1, a.get_center())
	if n == "rack": _rack_sides(c)
	return c
## side panels, vents, a service tag and a run of cable: the parts of a rack you crouch behind
func _rack_sides(c: MeshInstance3D):
	var a := c.mesh.get_aabb(); var m := Mats.paint(Color(.20, .25, .27), .18, .5, 0.0); var dk := Mats.get_mat("black"); var o := a.get_center(); var h := a.size.y; var w := a.size.z
	for s in [-1.0, 1.0]:
		var x: float = o.x + s * (a.size.x / 2 + .006); var l := [[Vector3(x, o.y, o.z), Vector3(.012, h * .94, w * .90), m], [Vector3(x + s * .006, a.position.y + h * .14, o.z), Vector3(.012, .03, w * .8), Mats.get_mat("steel")], [Vector3(x + s * .008, a.position.y + h * .62, o.z + w * .28), Vector3(.006, .11, .16), Mats.plain(Color(.52, .40, .10), .8)]]
		for k in 5: l.append([Vector3(x + s * .008, a.position.y + h * (.74 + .035 * k), o.z), Vector3(.008, .022, w * .6), dk])
		l.append([Vector3(x + s * .02, o.y - h * .08, o.z - w * .34), Vector3(.035, h * .78, .05), Mats.get_mat("rubber")]); bits(c, l)
func slab(x0: float, x1: float, z0: float, z1: float, top: float, th: float, m: Material) -> MeshInstance3D: return box(Vector3((x0 + x1) / 2, top - th / 2, (z0 + z1) / 2), Vector3(x1 - x0, th, z1 - z0), m)
## wall along x (axis 0) or z (axis 1), with openings [centre, width, height]
func wall(axis: int, at: float, a: float, b: float, y0: float, y1: float, m: Material, ops := [], t := .3):
	var cur := a
	ops.sort_custom(func(p, q): return p[0] < q[0])
	for o in ops + [[b + .001, 0.0, 0.0]]:
		var e: float = o[0] - o[1] / 2
		if e - cur > .02: _w(axis, at, cur, e, y0, y1, m, t)
		if o[1] > 0:
			if y0 + o[2] < y1: _w(axis, at, e, e + o[1], y0 + o[2], y1, m, t)
			var fr := Mats.get_mat("darkmetal")
			for s in [e, e + o[1]]: box(Vector3(s, y0 + o[2] / 2, at) if axis == 0 else Vector3(at, y0 + o[2] / 2, s), Vector3(.10, o[2], t + .08) if axis == 0 else Vector3(t + .08, o[2], .10), fr, false)
		cur = e + o[1]
func _w(ax, at, a, b, y0, y1, m, t): box(Vector3((a + b) / 2, (y0 + y1) / 2, at) if ax == 0 else Vector3(at, (y0 + y1) / 2, (a + b) / 2), Vector3(b - a, y1 - y0, t) if ax == 0 else Vector3(t, y1 - y0, b - a), m)
func fence(a: Vector2, b: Vector2):
	var v := b - a; var L := v.length(); var r := -v.angle(); var c := (a + b) / 2; var m := ShaderMaterial.new(); m.shader = load("res://shaders/fence.gdshader")
	var mi := box(Vector3(c.x, 1.3, c.y), Vector3(L, 2.6, .02), m, false, 2, r); mi.cast_shadow = 0; _col(mi, Vector3(L, 3.4, .12), 2)
	var n := int(L / 2.6) + 1
	for i in n + 1: var p := a.lerp(b, float(i) / n); var cy := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = .035; cm.bottom_radius = .035; cm.height = 2.7; cm.radial_segments = 10; cy.mesh = cm; cy.material_override = Mats.get_mat("steel"); cy.position = Vector3(p.x, 1.35, p.y); world.add_child(cy)
	box(Vector3(c.x, 2.62, c.y), Vector3(L, .04, .04), Mats.get_mat("steel"), false, 2, r)
func label(t: String, p: Vector3, rot := 0.0, size := .004, c := Color(.9, .85, .7)):
	var l := Label3D.new(); l.text = t; l.font_size = 96; l.pixel_size = size; l.position = p; l.rotation.y = rot; l.modulate = c; l.outline_size = 0; l.shaded = true; l.double_sided = false; world.add_child(l)
func light(p: Vector3, rng: float, en: float, col: Color, ang: float, power := true, shadow := true, fog := 1.0) -> Dictionary:
	var s := SpotLight3D.new(); s.position = p; s.rotation.x = -PI / 2; s.spot_range = rng; s.spot_angle = ang; s.light_energy = en; s.light_color = col; s.shadow_enabled = shadow; s.shadow_bias = .04; s.light_volumetric_fog_energy = fog; s.spot_attenuation = .8; s.light_specular = .4; s.distance_fade_enabled = true; s.distance_fade_begin = 48; s.distance_fade_length = 10; s.distance_fade_shadow = 40; world.add_child(s)
	var e := {"node": s, "pos": p + Vector3.DOWN * .15, "shoot": p, "range": rng, "energy": 1.25, "dir": Vector3.DOWN, "cos": cos(deg_to_rad(ang)), "on": true, "power": power, "glass": null}; G.lights.append(e); return e
func lamp(x: float, z: float, rot: float):
	var c := put("lamppost", Vector3(x, 0, z), rot, false); _col(c, Vector3(.2, 5.5, .2), 1, Vector3(0, 2.75, 0)); var h := Vector3(x, 5.68, z) + Vector3(sin(rot), 0, cos(rot)) * 1.15
	var l := light(h, 14, 22, Color(1, .72, .40), 58, true, true, 1.6); l.shoot = h + Vector3.UP * .1; l.glass = [c, "lamp"]; streak(l, h, Color(1, .70, .38), .5, -.13 if z < -22 else 0.0)
## wet reflection that belongs to a lamp: shares its fate when shot out or in a blackout
func streak(l: Dictionary, h: Vector3, c: Color, s: float, ground := 0.0, wide := .55):
	var q := MeshInstance3D.new(); var qm := QuadMesh.new(); q.mesh = qm; q.set_meta("fx", true); var m := ShaderMaterial.new(); m.shader = load("res://shaders/streak.gdshader"); m.set_shader_parameter("noise", noise_tex); m.set_shader_parameter("col", c); m.set_shader_parameter("strength", s * (.8 if Lite.on() else .42)); m.set_shader_parameter("high", h.y - ground); m.set_shader_parameter("ground", ground); m.set_shader_parameter("wide", wide)
	q.material_override = m; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.custom_aabb = AABB(Vector3(-40, -8, -40), Vector3(80, 10, 80)); q.position = h; add_child(q)
	if not l.is_empty(): l["wet"] = q
func ceil_light(x: float, z: float, col := Color(.80, .95, 1), en := 4.0, rot := 0.0):
	var g := StandardMaterial3D.new(); g.emission_enabled = true; g.emission = col; g.emission_energy_multiplier = 4; g.albedo_color = Color(.1, .1, .1); box(Vector3(x, 4.02, z), Vector3(1.5, .08, .3), Mats.get_mat("gpaint"), false, 1, rot); var t := box(Vector3(x, 3.965, z), Vector3(1.35, .03, .2), g, false, 1, rot); t.cast_shadow = 0
	var l := light(Vector3(x, 3.9, z), 10, en * 2.4, col, 76, true, true, .35); l.glass = [t, "m"]
	var o := OmniLight3D.new(); o.position = Vector3(x, 2.9, z); o.omni_range = 9; o.light_energy = en * .30; o.light_specular = 0; o.omni_attenuation = .8; o.light_color = col; world.add_child(o); l["fill"] = o
func locker(p: Vector3, rot: float):
	var ln := put("locker", p, rot); lockers.append({"node": ln, "rot": rot, "pos": p + Vector3(sin(rot), 0, cos(rot)) * .5, "stand": p + Vector3(sin(rot), 0, cos(rot)) * .75, "body": null})
func add_inter(p: Vector3, r: float, t: String, fn: Callable) -> Dictionary: var d := {"pos": p, "r": r, "text": t, "fn": fn, "on": true}; inter.append(d); return d
## places where a body can go over the edge: [from, to, way out], on the ground plane
const SEA := [[Vector2(-30, 58), Vector2(-3.4, 58), Vector2(0, 1)], [Vector2(3.4, 58), Vector2(29, 58), Vector2(0, 1)], [Vector2(2.6, 59), Vector2(2.6, 61), Vector2(1, 0)], [Vector2(-2.6, 59), Vector2(-2.6, 69), Vector2(-1, 0)], [Vector2(-2, 70), Vector2(2, 70), Vector2(0, 1)], [Vector2(30, 0), Vector2(30, 57), Vector2(1, 0)]]
func sea_edge(p: Vector3, reach: float) -> Dictionary:
	var q := Vector2(p.x, p.z); var best := {}; var bd := reach
	if absf(p.y) > .6: return best
	for e in SEA:
		var c := Geometry2D.get_closest_point_to_segment(q, e[0], e[1]); var d := c.distance_to(q)
		if d < bd: bd = d; best = {"at": Vector3(c.x, 0, c.y), "out": Vector3(e[2].x, 0, e[2].y), "d": d}
	return best
var logs_at := {}
func tape_log(i: int, p: Vector3):
	if "log%d" % i in G.logs: return
	var c := put("parrot", p, randf() * 6, false, 1.0); var m := OmniLight3D.new(); m.light_color = Color(1, .6, .2); m.omni_range = 1.6; m.light_energy = .8; c.add_child(m); m.position.y = .3
	logs_at[i] = p
	add_inter(p + Vector3.UP * .3, 1.7, "Play Dr. Hale's tape", func(it): it.on = false; G.logs.append("log%d" % i); G.radio("log%d" % i, false, true); G.sfx("tape_on"); G.toast.emit("DR. HALE'S TAPES  %d / 3" % G.logs.size()); c.queue_free())
func ammo(p: Vector3, n: int):
	var c := put("pistol", p, randf() * 6, false, 1.4); c.rotation.z = PI / 2
	add_inter(p + Vector3.UP * .2, 1.6, "Take %d darts" % n, func(it): it.on = false; G.darts += n; G.sfx("ui_ok", null, -8); G.toast.emit("+%d DARTS" % n); c.queue_free())
func rock(p: Vector3, s: Vector3, seed_: int):
	if not _mc.has(seed_ % 5):
		var sm := SphereMesh.new(); sm.radial_segments = 40 if not Lite.on() else 22; sm.rings = 22 if not Lite.on() else 12; var a := sm.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var f := FastNoiseLite.new(); f.seed = seed_; f.frequency = 1.3; f.noise_type = FastNoiseLite.TYPE_CELLULAR; f.cellular_return_type = FastNoiseLite.RETURN_DISTANCE; var f2 := FastNoiseLite.new(); f2.seed = seed_; f2.frequency = 1.1
		for i in v.size(): v[i] *= 1.0 + f.get_noise_3dv(v[i]) * .55 + f2.get_noise_3dv(v[i]) * .5
		a[Mesh.ARRAY_VERTEX] = v; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); var st := SurfaceTool.new(); st.create_from(am, 0); st.generate_normals(); _mc[seed_ % 5] = st.commit()
	var mi := MeshInstance3D.new(); mi.mesh = _mc[seed_ % 5]; mi.material_override = _rockm(); mi.position = p; mi.scale = s; mi.rotation = Vector3(seed_, seed_ * 2.3, seed_ * .7); world.add_child(mi)
func _rockm():
	if not _mc.has("m"): _mc["m"] = Mats.world("Rock058", Color(.30, .31, .32), .22, .55, 0, 1.6)
	return _mc["m"]

# ---------------------------------------------------------------- queries
func indoors(p: Vector3) -> bool: return (absf(p.x) < 18 and p.z > -22 and p.z < 8 and p.y < 4.2) or (Vector2(p.x, p.z + 64).length() < 6.1 and p.y < 5)
func surface_at(p: Vector3) -> String:
	if p.y < -.85: return "w"
	if p.z < -22 and p.z > -57 and p.y < -.12: return "w"
	if p.y > .7 and not indoors(p) and p.y < 4.1: return "m"
	return "c"
func vendors() -> Array:
	var a := real_vend.duplicate()
	if G.player.disguised: a.append({"node": G.player, "pos": G.player.global_position, "front": G.player.fwd(), "fake": true})
	return a

# ---------------------------------------------------------------- environment
var fill: DirectionalLight3D
func _environment():
	var we := WorldEnvironment.new(); env = Environment.new(); we.environment = env; add_child(we); var s := Sky.new(); sky = ShaderMaterial.new(); sky.shader = load("res://shaders/sky.gdshader"); s.sky_material = sky; s.radiance_size = Sky.RADIANCE_SIZE_128; s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY; env.sky = s; env.background_energy_multiplier = 1.0 if Lite.on() else .55; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(.42, .54, .70); env.ambient_light_energy = .52; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 2.5; env.glow_enabled = true; env.glow_intensity = .55; env.glow_bloom = .04; env.glow_hdr_threshold = 1.5; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	if not Lite.on(): env.ssao_enabled = true; env.ssao_radius = 1.4; env.ssao_intensity = 2.2; env.ssr_enabled = true; env.ssr_max_steps = 48; env.ssr_fade_in = .1; env.ssr_fade_out = 2.0
	env.volumetric_fog_enabled = not Lite.on(); env.volumetric_fog_density = .0095; env.volumetric_fog_albedo = Color(.62, .70, .82); env.volumetric_fog_length = 70; env.volumetric_fog_ambient_inject = .12; env.volumetric_fog_anisotropy = .45
	env.adjustment_enabled = true; env.adjustment_contrast = 1.10; env.adjustment_saturation = 1.04
	var moon := DirectionalLight3D.new(); moon.light_color = Color(.55, .70, 1); moon.light_energy = .72; moon.light_specular = .25; moon.rotation_degrees = Vector3(-42, 205, 0); moon.shadow_enabled = true; moon.directional_shadow_max_distance = 70; moon.light_angular_distance = 1.2; moon.light_volumetric_fog_energy = .3; add_child(moon); fill = DirectionalLight3D.new(); fill.light_color = Color(.42, .55, .80); fill.light_energy = .13; fill.light_specular = 0; fill.rotation_degrees = Vector3(-28, 20, 0); fill.light_volumetric_fog_energy = 0; fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; add_child(fill); moon.light_specular = .45; env.sdfgi_use_occlusion = true; env.sdfgi_cascades = 4; env.sdfgi_min_cell_size = .25; env.sdfgi_energy = 2.2; env.sdfgi_bounce_feedback = .45; env.sdfgi_read_sky_light = true; apply_quality()
var lite: Lite; var scn
func _lite():
	if Lite.on(): lite = Lite.new(); add_child(lite); lite.setup(self); lite.quality(G.quality)
func apply_quality():
	if Lite.on():
		if lite: lite.quality(G.quality)
		return
	var q := G.quality; env.ssr_enabled = q >= 1; env.volumetric_fog_enabled = q >= 1; env.ssao_enabled = q >= 1; env.sdfgi_enabled = q >= 1; var vp := get_viewport(); vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if q < 2 else Viewport.SCALING_3D_MODE_BILINEAR; vp.scaling_3d_scale = [.55, .72, 1.0][q]; vp.use_taa = q == 2
	RenderingServer.environment_set_volumetric_fog_volume_size(64 if q < 2 else 96, 64)

func _terrain():
	var wm := ShaderMaterial.new(); wm.shader = load("res://shaders/water.gdshader"); wm.set_shader_parameter("noise", noise_tex); wm.set_shader_parameter("waves", 1.1); wm.set_shader_parameter("ripple", .4)
	var sea := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(420, 420); pm.subdivide_width = 180; pm.subdivide_depth = 180; sea.mesh = pm; sea.material_override = wm; sea.position = Vector3(0, -2.3, 0); add_child(sea)
	var sa := AudioStreamPlayer3D.new(); sa.stream = G.stream("sea", true); sa.position = Vector3(0, 0, 72); sa.unit_size = 14; sa.max_distance = 60; sa.autoplay = true; add_child(sa)
	# quay + pier
	slab(-36, 30, 46, 58, 0, 3, m_conc); slab(-2.6, 2.6, 58, 70, 0, .3, m_wood)
	for i in 50: var pl := box(Vector3(randf_range(-.05, .05), .012 + randf() * .012, 58.12 + i * .24), Vector3(5.3, .05, .215), m_wood, false); pl.rotation = Vector3(randf_range(-.006, .006), randf_range(-.008, .008), randf_range(-.003, .003))
	for z in [59.5, 63, 66.5, 69.6]: for x in [-2.75, 2.75]: var pp := MeshInstance3D.new(); var pc := CylinderMesh.new(); pc.top_radius = .17; pc.bottom_radius = .20; pc.height = 5; pp.mesh = pc; pp.material_override = m_wood; pp.position = Vector3(x, -1.7, z); world.add_child(pp)
	for p in [[-6, 57.4], [-14, 57.4], [6, 57.4], [14, 57.4], [22, 57.4], [-22, 57.4]]: put("bollard", Vector3(p[0], 0, p[1]))
	put("boat", Vector3(4.0, -1.75, 64), PI * .02, false)
	# main ground with the storm drain left open
	slab(-26.5, 30, -.5, 46, 0, 3, m_ground); slab(-16.2, 30, -3, -.5, 0, 3, m_ground); slab(-26.5, 30, -22, -3, 0, 3, m_ground); slab(-36, -29, -22, 46, 0, 3, m_ground)
	slab(-29, -26.5, -3, 46, -1.3, 1, m_conc); slab(-26.5, -16.2, -3, -.5, -1.3, 1, m_conc); slab(-29, -26.5, -22, -3, 0, 3, m_ground)
	var tw := ShaderMaterial.new(); tw.shader = load("res://shaders/water.gdshader"); tw.set_shader_parameter("noise", noise_tex); tw.set_shader_parameter("ripple", .8); tw.set_shader_parameter("alpha", .82)
	box(Vector3(-27.75, -1.2, 21.5), Vector3(2.5, .02, 49), tw, false); box(Vector3(-22.6, -1.2, -1.75), Vector3(12.8, .02, 2.5), tw, false)
	box(Vector3(-27.75, -.12, 22), Vector3(2.7, .1, 1.6), m_metal); box(Vector3(-27.75, -.12, 46.3), Vector3(2.7, .24, 2.4), m_conc); box(Vector3(-27.75, -.45, 47.55), Vector3(2.7, .9, .3), m_conc)
	# drain entrance: open the quay with a stepped inlet
	for r in [[Vector3(-31.2, 2, 20), Vector3(.2, 8, 80)], [Vector3(30.1, 3, 20), Vector3(.2, 9, 80)], [Vector3(-17, 2, 58.1), Vector3(29, 6, .2)], [Vector3(16.3, 2, 58.1), Vector3(27.4, 6, .2)], [Vector3(-2.7, 2, 64), Vector3(.2, 6, 12)], [Vector3(2.7, 2, 64), Vector3(.2, 6, 12)], [Vector3(0, 2, 70.1), Vector3(6, 6, .2)]]:
		var n := Node3D.new(); n.position = r[0]; world.add_child(n); _col(n, r[1], 2)
	var rng := RandomNumberGenerator.new(); rng.seed = 4
	for i in 90:
		var side := -1.0 if i % 2 else 1.0; var z := rng.randf_range(-84, 57); var x := side * (rng.randf_range(33.5, 42) if z > -22 else rng.randf_range(23.5, 34)); rock(Vector3(x, rng.randf_range(-3, -.6), z), Vector3(rng.randf_range(2, 6), rng.randf_range(1.5, 4.5), rng.randf_range(2, 6)), i)
	for i in 26: var a := rng.randf() * PI; rock(Vector3(cos(a) * rng.randf_range(15, 22), rng.randf_range(-3, -.8), -66 - sin(a) * rng.randf_range(11, 17)), Vector3(rng.randf_range(2, 6), rng.randf_range(1.5, 4), rng.randf_range(2, 6)), i)

const TINT := [Color(.36, .075, .05), Color(.06, .16, .26), Color(.10, .22, .17), Color(.42, .24, .06), Color(.30, .31, .32), Color(.13, .14, .17)]
func container(x: float, z: float, deg: float, lv: int, ci: int):
	for l in lv:
		var c := put("container", Vector3(x, l * 2.6, z), deg_to_rad(deg)); var k := "c%d" % ((ci + l * 2) % 6)
		if not _mc.has(k): _mc[k] = Mats.paint(TINT[(ci + l * 2) % 6], .40 + .05 * ((ci + l) % 5), .48)
		for i in c.mesh.get_surface_count(): if c.mesh.surface_get_material(i).resource_name == "cpaint": c.set_surface_override_material(i, _mc[k])
		var code := "NGLU %06d %d" % [(int(absf(x * 7919 + z * 104729 + l * 37))) % 1000000, ci]
		for sd in [1.0, -1.0]: _mark(c, code + "\n22G1", Vector3(1.9 * sd, 2.1, 1.228 * sd), 0.0 if sd > 0 else PI, .0021)
		if (ci + l) % 3 == 0:
			for sd in [1.0, -1.0]: _mark(c, ["HALCYON LINE", "NORDVIK", "TERN & SONS"][(ci + int(absf(x))) % 3], Vector3(-.5, 1.25, 1.228 * sd), 0.0 if sd > 0 else PI, .0075)

func _mark(p: Node3D, t: String, at: Vector3, r: float, z: float):
	var l := Label3D.new(); l.text = t; l.font_size = 96; l.pixel_size = z; l.position = at; l.rotation.y = r; l.modulate = Color(.78, .77, .72, .62); l.outline_size = 0; l.shaded = true; l.double_sided = false; l.render_priority = 1; p.add_child(l)

func _yard():
	# dock clutter
	for p in [[-9, 49.2, .1], [-10.2, 49.6, .5], [8.5, 51, .3], [22, 48.0, 0.0], [23.3, 48.1, .1], [-20, 51, .7]]: put("crate", Vector3(p[0], -.03, p[1]), p[2])
	for p in [[6, 49], [6.7, 49.3], [6.3, 49.9], [-15, 48], [-15.7, 48.2], [15, 55], [-6.4, 10], [27, 30], [27.4, 30.8], [-24.5, 36], [25.5, 12]]: put("drum", Vector3(p[0], 0, p[1]), p[0])
	put("spool", Vector3(12, 0, 53)); put("spool", Vector3(-24, 0, 53)); put("boat", Vector3(-28, .1, 53.5), 1.2); put("barrier", Vector3(-5, 0, 53)); put("barrier", Vector3(4.5, 0, 54.5), .3); put("barrier", Vector3(-12, 0, 54), 1.4)
	fence(Vector2(-31, 46), Vector2(-29.2, 46)); fence(Vector2(-26.4, 46), Vector2(-20.55, 46)); fence(Vector2(-19.45, 46), Vector2(-3, 46)); _fence_hole(-20, 46); fence(Vector2(3, 46), Vector2(18.9, 46)); fence(Vector2(25.1, 46), Vector2(30, 46))
	box(Vector3(-6, 1.7, 46.03), Vector3(3.5, .95, .03), Mats.plain(Color(.035, .06, .065), .7), false); label("NIGHTINGALE STATION\nNO TALKING AFTER DARK", Vector3(-6, 1.7, 46.06), 0, .0032)
	box(Vector3(-6, 1.7, 46.03), Vector3(3.1, 1.0, .03), Mats.get_mat("gpaint"), false)
	for c in [[22, 46, 0, 1, 1], [23.5, 40.3, 90, 1, 0], [12.5, 31, 0, 2, 2], [18.5, 28, 90, 1, 3], [17, 21.6, 0, 1, 1], [11.5, 16, 90, 1, 5], [10, 9.45, 0, 1, 0], [-8, 39.5, 0, 2, 3], [-17, 38, 90, 1, 1], [-12, 31, 0, 1, 0], [-20, 27.5, 0, 2, 4], [-14, 20, 0, 1, 1], [-21.5, 15, 90, 2, 0], [-10, 13.5, 0, 1, 4], [4.5, 36, 90, 1, 5]]: container(c[0], c[1], c[2], c[3], c[4])
	_low_yard()
	put("crate", Vector3(-13.6, -.03, 13.2)); put("crate", Vector3(8.2, -.03, 20)); put("generator", Vector3(25, 0, 20), PI / 2); put("spool", Vector3(-1, 0, 30)); put("crate", Vector3(-24, -.03, 22), .3); put("barrier", Vector3(9, 0, 25.5), .4); put("barrier", Vector3(-3, 0, 16), .1)
	lamp(-4.2, 43.5, 1.2); if G.easy: G.lights[-1].energy *= .55; G.lights[-1].node.light_energy *= .6
	lamp(9.5, 41, -.4); lamp(7.8, 27, -1.6); lamp(-15.5, 24.5, .9); lamp(-3.5, 12, .6); lamp(27, 25, -1.6); lamp(-9, 56.5, PI * .95); lamp(22, 5, .3)
	for x in [4.6, 5.75]:
		var v := put("vending", Vector3(x, 0, 8.6)); real_vend.append({"node": v, "pos": v.position, "front": Vector3(0, 0, 1), "fake": false}); var o := OmniLight3D.new(); o.position = Vector3(x, 1.3, 9.5); o.omni_range = 3.5; o.light_energy = .9; o.light_specular = .15; o.light_color = Color(.85, .95, 1); world.add_child(o); G.loop3d("hum", v, -16, 9, 1.5)
	locker(Vector3(-25.6, 0, 8), PI / 2); locker(Vector3(14.6, 0, 26), -PI / 2); locker(Vector3(27, 0, 35), -PI / 2); locker(Vector3(-2.6, 0, 48.0), 0.0)
	ammo(Vector3(-20, 5.25, 27.5), 3); ammo(Vector3(25, .05, 9), 2)

func _building():
	var W = m_wall; var H := 4.3
	slab(-16.2, 18, -22, 8, .03, .06, m_floor); slab(-18, -16.2, -.5, 8, .03, .06, m_floor); slab(-18, -16.2, -22, -3, .03, .06, m_floor)
	box(Vector3(-16.1, -.65, -1.75), Vector3(.2, 1.36, 2.5), m_conc)
	wall(0, 8, -18, 18, 0, H, W, [[0.0, 1.7, 2.5], [14.0, .95, .94]]); wall(0, -22, -18, 18, 0, H, W, [[-4.0, 1.7, 2.5]]); wall(1, -18, -22, 8, 0, H, W); wall(1, 18, -22, 8, 0, H, W)
	wall(0, -4, -17.85, 17.85, 0, H, m_int, [[-17.2, .95, .94], [0.0, 1.7, 2.5], [12.0, 1.7, 2.5], [16.2, .95, .94]], .2); wall(1, -6, -4, 7.85, 0, H, m_int, [[3.0, 1.7, 2.5]], .2); wall(1, 6, -4, 7.85, 0, H, m_int, [[3.0, 1.7, 2.5]], .2); wall(1, 6, -21.85, -4, 0, H, m_int, [[-14.0, 1.7, 2.5]], .2)
	# roof with a skylight over the server racks
	slab(-18.3, -11, -22.3, 8.3, H + .2, .2, m_roof); slab(-9, 18.3, -22.3, 8.3, H + .2, .2, m_roof); slab(-11, -9, -22.3, -14, H + .2, .2, m_roof); slab(-11, -9, -12, 8.3, H + .2, .2, m_roof)
	for r in [[-10, -14.05, 2.2, .12], [-10, -11.95, 2.2, .12], [-11.05, -13, .12, 2.2], [-8.95, -13, .12, 2.2]]: box(Vector3(r[0], H + .32, r[1]), Vector3(r[2], .24, r[3]), Mats.get_mat("darkmetal"))
	var hatch := box(Vector3(-8.9, H + 1.2, -13), Vector3(.05, 1.7, 2.0), Mats.get_mat("glass"), false); hatch.rotation.z = -.35
	put("dish", Vector3(10, H + .2, -12), 2.4); put("aircon", Vector3(3, H + .17, 2), .2); put("aircon", Vector3(-4, H + .17, -7), 1.6); put("aircon", Vector3(13, H + .17, 0)); tape_log(1, Vector3(3.2, H + 1.18, 2)); var bl := OmniLight3D.new(); bl.position = Vector3(-10, H - .5, -13); bl.omni_range = 5; bl.light_color = Color(.4, .8, 1); bl.light_energy = .6; world.add_child(bl)
	label("SIGNALS BLOCK", Vector3(0, 3.35, 8.22), 0, .0045); label("VOICE LOCK\nSAY WHO YOU ARE", Vector3(1.55, 1.72, 8.23), 0, .0011, Color(.5, 1, .7)); put("breaker", Vector3(1.55, 1.3, 8.2), 0, false, .45)
	# lights
	ceil_light(0, 2, Color(1, .9, .72)); ceil_light(-12, 3, Color(.80, .95, 1), 2.6); ceil_light(12, 5.5, Color(1, .72, .45), 1.6); ceil_light(12.5, -.6, Color(1, .70, .42), 1.5); ceil_light(-13, -8.5, Color(.55, .85, 1), 3.4, PI / 2); ceil_light(-1, -8.5, Color(.55, .85, 1), 3.4, PI / 2); ceil_light(-4, -18.5, Color(.55, .85, 1), 3.4); ceil_light(12, -13, Color(1, .88, .7))
	var fr := light(Vector3(0, 3.6, 8.75), 7, 5, Color(.85, .95, 1), 60, true, true, 1.5)
	if G.easy: fr.energy *= .45; fr.node.light_energy *= .6
	box(Vector3(0, 3.7, 8.45), Vector3(.5, .12, .6), Mats.get_mat("darkmetal"), false); fr.glass = null
	# lobby
	put("desk", Vector3(-3.6, .03, 0), PI / 2); put("crt", Vector3(-3.6, .79, .3), PI / 2, false); put("chair", Vector3(-4.7, .03, 0), PI / 2, false); locker(Vector3(3.6, .03, -3.55), 0.0); locker(Vector3(4.3, .03, -3.55), 0.0); put("barrier", Vector3(3.8, .03, 6.6))
	# storage
	for p in [[-8, 6.6, 0], [-9.3, 6.7, .1], [-15.5, 6.5, .3], [-8, -2.8, .2]]: put("crate", Vector3(p[0], 0, p[1]), p[2])
	put("crate", Vector3(-8.1, .95, 6.6), .3); put("drum", Vector3(-11.5, .03, 7)); put("drum", Vector3(-12.2, .03, 7.1)); put("spool", Vector3(-12, .03, -2.7)); locker(Vector3(-7.2, .03, .2), -PI / 2); ammo(Vector3(-9.3, .98, 6.7), 3)
	# barracks
	put("bunk", Vector3(16.8, .03, 5.8)); put("bunk", Vector3(16.8, .03, 1.6)); put("bunk", Vector3(7.3, .03, 6.4)); locker(Vector3(14.6, .03, -3.6), 0.0); locker(Vector3(9.4, .03, -3.6), 0.0); put("desk", Vector3(11.5, .03, 7.2), PI); tape_log(2, Vector3(11.3, .80, 7.2))
	_barracks()
	# server hall
	for x in [-15.2, -12.6, -7.4, -4.8, 1.4, 3.9]:
		for k in 4:
			if x > 0 and k == 0: continue
			put("rack", Vector3(x, .03, -7.6 - k * .66 - (3.4 if k > 1 else 0.0)), PI / 2 if int(x * 10) % 4 == 0 else -PI / 2)
	for k in 3: put("rack", Vector3(-10.4 + k * .64, .03, -13), 0)
	var s2 := OmniLight3D.new(); s2.position = Vector3(-1.6, 1.7, -10.5); s2.omni_range = 8; s2.light_color = Color(.30, .72, .95); s2.light_energy = .8; s2.light_specular = .15; world.add_child(s2)
	var sh := OmniLight3D.new(); sh.position = Vector3(-8, 1.2, -11); sh.omni_range = 9; sh.light_color = Color(.2, .8, 1); sh.light_energy = 1.0; sh.light_specular = .2; world.add_child(sh); G.loop3d("hum", sh, -9, 16, 3)
	locker(Vector3(-17.4, .03, -19.5), PI / 2); locker(Vector3(5.6, .03, -20.5), -PI / 2)
	# comms
	for z in [-7.0, -9.4]: put("desk", Vector3(16.9, .03, z), -PI / 2); put("crt", Vector3(16.9, .79, z), -PI / 2, false); put("chair", Vector3(15.8, .03, z), -PI / 2, false)
	put("desk", Vector3(9, .03, -20.8), 0); put("crt", Vector3(9, .79, -20.9), 0, false); locker(Vector3(17.4, .03, -17), -PI / 2); put("desk", Vector3(-.5, .03, -19.7), 0); put("mug", Vector3(-.95, .80, -19.6), 1.0, false); tape_log(3, Vector3(-.2, .80, -19.6)); put("rack", Vector3(13.5, .03, -21.2)); put("rack", Vector3(14.2, .03, -21.2)); ammo(Vector3(16.9, .82, -8.6), 4)
	# breaker
	var bk := put("breaker", Vector3(18.25, 1.35, 2), PI / 2, false); breaker_pos = Vector3(18.9, 0, 2); add_inter(bk.position, 1.9, "Pull the fuse", func(_it): if G.power: set_power(false))
	_crawl_ways()
	_dress()
	# block the sides so the building matters, but leave the roof open
	wall(0, -21.8, -31, -18, 0, 4.3, m_wall); wall(0, -21.8, 18, 30, 0, 4.3, m_wall)

func cable(a: Vector3, b: Vector3, sag: float, r := .018):
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var pts: Array = []
	for i in 21: var t := i / 20.0; pts.append(a.lerp(b, t) + Vector3.DOWN * sag * 4 * t * (1 - t))
	var side := (b - a).normalized().cross(Vector3.UP).normalized()
	for i in 20:
		for k in 5:
			var q: Array = []
			for e in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]: var an: float = e[1] * TAU / 5; q.append(pts[e[0]] + (side * cos(an) + Vector3.UP * sin(an)) * r)
			for v in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[v])
	st.index(); st.generate_normals(); var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = Mats.get_mat("black"); world.add_child(mi)
# ---------------------------------------------------------------- crouch and crawl spaces
## Containers up on timber blocks: a hands-and-knees gap underneath that no guard can follow into
func raised(x: float, z: float, deg: float, ci: int):
	var c0 := world.get_child_count(); container(x, z, deg, 1, ci); (world.get_child(c0) as Node3D).position.y = .97; var B := Basis(Vector3.UP, deg_to_rad(deg))
	for i in [-1, 1]: for k in [-1, 1]:
		var q := Vector3(x, 0, z) + B * Vector3(2.72 * i, 0, .88 * k)
		for n in 4: box(q + Vector3.UP * (.12 + n * .242), Vector3(.62, .235, .24) if n % 2 == 0 else Vector3(.26, .235, .60), m_wood, false, 1, deg_to_rad(deg))
		_col(box(q + Vector3.UP * .485, Vector3(.02, .02, .02), m_wood, false, 1, deg_to_rad(deg)), Vector3(.60, .97, .56))
func _fence_hole(x: float, z: float):
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/fence.gdshader"); var mi := box(Vector3(x, 1.79, z), Vector3(1.1, 1.62, .02), m, false, 2); mi.cast_shadow = 0; _col(mi, Vector3(1.1, 1.9, .12), 2, Vector3(0, .14, 0))
	# the cut flap, folded back
	var fl := box(Vector3(x + .32, .42, z + .30), Vector3(.62, .82, .02), m, false); fl.rotation = Vector3(.5, .9, 0); fl.cast_shadow = 0; box(Vector3(x, 2.62, z), Vector3(1.1, .04, .04), Mats.get_mat("steel"), false)
func low_wall(p: Vector3, r: float): put("barrier", p, r, true, 1.32)
func _low_yard():
	raised(-5.5, 25, 90, 2); raised(4, 22, 0, 3); raised(20, 34.5, 0, 4)
	low_wall(Vector3(6.25, 0, 13.2), 0); low_wall(Vector3(5.05, 0, 12.0), PI / 2)   # listening nook by the front door
	# waist-high cover beside the lit lane
	for q in [[-2.7, 38.5, 1.57], [2.7, 33.0, 1.57], [-2.8, 20.2, 1.57], [2.5, 17.2, 1.57], [-12.5, 26.6, 0.0], [-19, 23.0, .2], [22.5, 28.5, 1.4], [15.5, 13.0, .1]]: low_wall(Vector3(q[0], 0, q[1]), q[2])
	for q in [[-6.2, 42.6, .1], [6.0, 14.2, 0.0], [23.0, 17.5, 1.57]]:
		for n in 7: put("pallet", Vector3(q[0] + .02 * (n % 3), n * .15, q[1]), q[2] + .04 * ((n * 7) % 3 - 1), false)
		_col(box(Vector3(q[0], .53, q[1]), Vector3(.02, .02, .02), m_wood, false, 1, q[2]), Vector3(1.2, 1.06, 1.0))
var grille: Dictionary
## prying the intake open without thunder: somebody always comes to look
func _pried(p: Vector3):
	if G.thunder_masking(): return
	var l: Array = G.guards.filter(func(g): return g.zone != "inside" and g.can_task()); l.sort_custom(func(a, b): return a.global_position.distance_to(p) < b.global_position.distance_to(p))
	if l.size(): l[0].bark("huh", true); l[0].investigate(p, true); G.toast.emit("THE WHOLE YARD HEARD THAT")
func _crawl_ways():
	var dm := Mats.get_mat("darkmetal"); var gp := Mats.get_mat("gpaint"); var st := Mats.get_mat("steel")
	# 1. floor vent from the yard into the barracks, behind a grille you have to pry off
	var g := Node3D.new(); g.position = Vector3(14, .48, 8.20); world.add_child(g); var body := _col(g, Vector3(.95, .94, .06))
	for k in 8: var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(.90, .035, .05); b.mesh = bm; b.material_override = st; b.position.y = -.385 + k * .11; b.rotation.x = .6; g.add_child(b)
	for e in [[-.46, 0, .05, .94], [.46, 0, .05, .94], [0, .46, .95, .05], [0, -.46, .95, .05]]: var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(e[2], e[3], .05); b.mesh = bm; b.material_override = dm; b.position = Vector3(e[0], e[1], 0); g.add_child(b)
	grille = add_inter(Vector3(14, .5, 8.3), 1.5, "Pry off the grille  (loud: wait for thunder)", func(it):
		it.on = false; body.queue_free(); G.player.lock = 1.6; G.sfx("lever", g.position, 3, .6); G.sfx("struggle", g.position, -8, .6); ring(g.position, 14.0); G.noise(g.position, 14.0, "coin", G.player); _pried(g.position); G.player.pose.jolt(Vector3(-.12, 0, 0))
		var t := create_tween(); t.tween_property(g, "position", Vector3(15.1, .06, 8.75), .45).set_delay(.35); t.parallel().tween_property(g, "rotation", Vector3(-PI / 2, .4, 0), .45).set_delay(.35); G.toast.emit("[X]  Crawl through"))
	label("AIR INTAKE", Vector3(14, 1.12, 8.17), 0, .0010)
	# 2. a floor duct along the server hall wall: from the stores, past the patrol, to the far end
	var z0 := -4.12; var z1 := -17.7; var L := z0 - z1; var zc := (z0 + z1) / 2
	box(Vector3(-17.2, 1.00, zc), Vector3(1.16, .05, L), gp); box(Vector3(-16.67, .505, zc), Vector3(.05, .95, L), gp, true)
	for k in int(L / 1.36) + 1: box(Vector3(-16.64, .52, z0 - k * 1.36), Vector3(.05, .97, .06), dm, false); box(Vector3(-17.2, 1.035, z0 - k * 1.36), Vector3(1.16, .03, .06), dm, false)
	for k in 4: var o := OmniLight3D.new(); o.position = Vector3(-17.2, .90, z0 - 1.6 - k * 3.6); o.omni_range = 2.6; o.light_energy = .5; o.light_specular = .15; o.light_color = Color(.45, .9, .7); world.add_child(o)
	label("CABLE DUCT", Vector3(-17.2, 1.12, -3.87), 0, .0011); label("CABLE DUCT", Vector3(16.2, 1.12, -3.87), 0, .0011); label("CABLE DUCT", Vector3(16.2, 1.12, -4.13), PI, .0011)
	# 3. crouch-high partitions in the server hall and the comms room
	for q in [[-9.2, -7.2, 0.0, 2.2], [-1.6, -11.6, PI / 2, 2.0], [-6.2, -16.4, 0.0, 2.2], [11.4, -9.2, PI / 2, 2.4], [12.0, -16.4, 0.0, 2.4]]:
		box(Vector3(q[0], .55, q[1]), Vector3(q[3], 1.04, .10), gp, true, 1, q[2]); box(Vector3(q[0], 1.09, q[1]), Vector3(q[3] + .06, .05, .15), dm, false, 1, q[2])
	for m in [Vector3(0, .035, 6.7), Vector3(-14.9, .035, -1.2)]: mats.append(m); box(m, Vector3(1.5, .025, .8) if m.x == 0 else Vector3(1.0, .025, .8), Mats.get_mat("canvas"), false)

# ---------------------------------------------------------------- wet prints and bullets
var prints: Array = []; var mats: Array = []; var _ptex: ImageTexture
const PRINT_LIFE := 45.0
func add_print(p: Vector3, f: float, wetness: float, small: bool):
	if _ptex == null:
		var im := Image.create(32, 64, false, Image.FORMAT_RGBA8)
		for y in 64: for x in 32:
			var u := (x - 15.5) / 15.5; var v := (y - 31.5) / 31.5; var sole := 1.0 - smoothstep(.75, 1.0, Vector2(u / .72, (v + .38) / .60).length()); var heel := 1.0 - smoothstep(.75, 1.0, Vector2(u / .56, (v - .68) / .28).length())
			im.set_pixel(x, y, Color(.02, .025, .03, clampf(maxf(sole, heel), 0, 1) * (.75 if y % 6 < 4 else .35)))
		_ptex = ImageTexture.create_from_image(im)
	if lite: prints.append({"pos": p, "t": G.time, "n": lite.footprint(_ptex, p, f, small, clampf(.35 + wetness * .6, 0, 1)), "a": clampf(.35 + wetness * .6, 0, 1)}); _trim(); return
	var d := Decal.new(); d.texture_albedo = _ptex; d.size = Vector3(.12, .3, .30) if not small else Vector3(.12, .3, .16); d.position = p; d.rotation.y = f + PI; d.albedo_mix = .85; d.modulate = Color(1, 1, 1, clampf(.35 + wetness * .6, 0, 1)); world.add_child(d); prints.append({"pos": p, "t": G.time, "n": d, "a": d.modulate.a})
	_trim()
func _trim():
	if prints.size() > 80: prints[0].n.queue_free(); prints.pop_front()
func _dry():
	while prints.size() and G.time - prints[0].t > PRINT_LIFE: prints[0].n.queue_free(); prints.pop_front()
	for q in prints:
		var a: float = q.a * (1.0 - smoothstep(.5, 1.0, (G.time - q.t) / PRINT_LIFE))
		if q.n is Decal: q.n.modulate.a = a
		else: q.n.material_override.albedo_color.a = a
func tracer(a: Vector3, e: Vector3, hit: bool):
	var d := (e - a).normalized(); var to := e
	if not hit:
		var q := PhysicsRayQueryParameters3D.create(a, a + d * 40, 1); var h := get_world_3d().direct_space_state.intersect_ray(q); to = h.position if h else a + d * 40
		if h: G.sfx(["step_m1", "step_c1"][randi() % 2], h.position, 2, 1.8); var o := OmniLight3D.new(); o.position = h.position + h.normal * .15; o.light_color = Color(1, .7, .35); o.omni_range = 2.5; o.light_energy = 3; world.add_child(o); create_tween().tween_property(o, "light_energy", 0.0, .12).finished.connect(o.queue_free)
	var L := a.distance_to(to)
	if L < 1.0: return
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(.012, .012, L); mi.mesh = bm; var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_color = Color(1, .75, .4, .55); mi.material_override = m; mi.cast_shadow = 0; world.add_child(mi); mi.global_position = (a + to) / 2
	if absf(d.y) < .99: mi.look_at(to)
	var t := create_tween(); t.tween_property(m, "albedo_color:a", 0.0, .09); t.finished.connect(mi.queue_free)
func ring(p: Vector3, r: float, c := Color(1, .66, .26), secs := .9):
	var q := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(r, r) * 2; q.mesh = pm; var m := ShaderMaterial.new(); m.shader = load("res://shaders/ring.gdshader"); m.set_shader_parameter("col", c); q.material_override = m; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.position = Vector3(p.x, floorf(p.y * 2 + .25) / 2 + .06, p.z); add_child(q)
	var t := q.create_tween(); t.tween_method(func(k): m.set_shader_parameter("k", k), 0.0, 1.0, secs).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD); t.parallel().tween_method(func(k): m.set_shader_parameter("a", k), 1.0, 0.0, secs + .5).set_ease(Tween.EASE_IN); t.tween_callback(q.queue_free)
func spark(p: Vector3, n: Vector3):
	var o := OmniLight3D.new(); o.position = p + n * .1; o.light_color = Color(1, .75, .4); o.omni_range = 1.8; o.light_energy = 2.5; add_child(o); o.create_tween().tween_property(o, "light_energy", 0.0, .14).finished.connect(o.queue_free)
## Set dressing: windows, pipework, ducts, clutter
func cabinet(x: float, z: float, r: float):
	var c := box(Vector3(x, .7, z), Vector3(.5, 1.34, .6), Mats.get_mat("gpaint"), true, 1, r)
	for k in 4: var d := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(.45, .29, .02); d.mesh = b; d.material_override = Mats.get_mat("gpaint"); d.position = Vector3(0, -.48 + k * .32, .305); c.add_child(d); var h := MeshInstance3D.new(); var hb := BoxMesh.new(); hb.size = Vector3(.14, .02, .03); h.mesh = hb; h.material_override = Mats.get_mat("steel"); h.position = Vector3(0, -.42 + k * .32, .325); c.add_child(h)
func board(p: Vector3, r: float, n := 7):
	var c := box(p, Vector3(1.8, 1.1, .04), Mats.get_mat("wood"), false, 1, r); var rng := RandomNumberGenerator.new(); rng.seed = int(p.x * 100 + p.z * 10)
	for k in n: var q := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(.21, .297, .004); q.mesh = b; q.material_override = Mats.plain(Color(.75, .73, .66) * rng.randf_range(.6, 1.0), .9, 0); q.position = Vector3(-.7 + (k % 4) * .44 + rng.randf_range(-.05, .05), .25 - (k / 4) * .5 + rng.randf_range(-.04, .04), .025); q.rotation.z = rng.randf_range(-.12, .12); c.add_child(q)
func _interior():
	var dm := Mats.get_mat("darkmetal"); var gp := Mats.paint(Color(.10, .17, .155), .25, .5, .2)
	for z in [-1.0, 1.9, 5.0]: box(Vector3(0, 4.12, z), Vector3(35.7, .3, .16), dm, false)
	for z in [-7.0, -10.5, -14.5, -18.0]: box(Vector3(0, 4.12, z), Vector3(35.7, .3, .16), dm, false)
	# painted dado rail and skirting along the inner walls
	for w in [[0, 7.83, -17.8, -1.0], [0, 7.83, 1.0, 13.5], [0, 7.83, 14.5, 17.8], [0, -21.83, -17.8, -5.0], [0, -21.83, -3.0, 17.8], [0, -3.88, -16.7, -1.0], [0, -3.88, 1.0, 11.0], [0, -3.88, 13.0, 15.7], [0, -3.88, 16.7, 17.8], [0, -4.12, -16.5, -1.0], [0, -4.12, 1.0, 11.0], [0, -4.12, 13.0, 15.7], [0, -4.12, 16.7, 17.8], [1, -5.88, -3.8, 2.0], [1, -5.88, 4.0, 7.8], [1, -6.12, -3.8, 2.0], [1, -6.12, 4.0, 7.8], [1, 5.88, -3.8, 2.0], [1, 5.88, 4.0, 7.8], [1, 6.12, -3.8, 2.0], [1, 6.12, 4.0, 7.8], [1, 5.88, -21.8, -15.0], [1, 5.88, -13.0, -4.2], [1, 6.12, -21.8, -15.0], [1, 6.12, -13.0, -4.2], [1, 17.83, -21.8, 7.8], [1, -17.83, -21.8, 7.8]]:
		var m: float = (w[2] + w[3]) / 2; var L: float = w[3] - w[2]
		for h in [[.10, .17, .05], [1.24, .07, .05], [.68, 1.06, .02]]: box(Vector3(m, h[0], w[1]) if w[0] == 0 else Vector3(w[1], h[0], m), Vector3(L, h[1], h[2]) if w[0] == 0 else Vector3(h[2], h[1], L), dm if h[1] < .2 else gp, false)
	# lobby: reception counter, benches, notices
	box(Vector3(-2.4, .55, -.1), Vector3(.5, 1.08, 3.0), gp); box(Vector3(-2.4, 1.11, -.1), Vector3(.66, .05, 3.16), Mats.get_mat("wood"), false)
	for z in [-1.9, 5.6]: box(Vector3(5.45, .48, z), Vector3(.5, .07, 1.7), Mats.get_mat("wood")); box(Vector3(5.7, .85, z), Vector3(.06, .4, 1.7), Mats.get_mat("wood"), false); box(Vector3(5.45, .24, z - .7), Vector3(.45, .42, .06), dm, false); box(Vector3(5.45, .24, z + .7), Vector3(.45, .42, .06), dm, false)
	board(Vector3(-3.4, 2.1, -3.84), 0); board(Vector3(-3.6, 2.1, 7.8), PI, 5); board(Vector3(10.6, 2.1, 7.8), PI, 6); board(Vector3(17.8, 2.2, -12.6), -PI / 2, 8)
	for p in [[-5.6, -2.9, PI / 2], [-5.6, -2.35, PI / 2], [-5.6, -1.8, PI / 2], [17.5, -13.5, -PI / 2], [17.5, -14.05, -PI / 2], [6.5, -19.5, PI / 2], [6.5, -20.05, PI / 2]]: cabinet(p[0], p[1], p[2])
	label("NIGHTINGALE STATION\nLISTENING SINCE 1961", Vector3(-4.0, 3.1, -3.86), 0, .0024, Color(.75, .70, .55)); label("SERVER HALL", Vector3(1.9, 2.75, -3.86), 0, .0022); label("STORES", Vector3(-5.86, 2.75, 3), PI / 2, .0022); label("BARRACKS", Vector3(5.86, 2.75, 3), -PI / 2, .0022)
	put("papers", Vector3(-2.4, 1.14, .6), .3, false); put("mug", Vector3(-2.35, 1.14, -.9), 1, false)
	# storage shelving
	for x in [-17.3]:
		for y in [.5, 1.15, 1.8]: box(Vector3(x, y, 5.2), Vector3(.6, .04, 2.2), dm, false)
		for z in [4.12, 6.28]: box(Vector3(x, 1.0, z), Vector3(.6, 2.0, .04), dm)
		for k in 9: box(Vector3(x, .5 + .65 * (k / 3) + .17, 4.5 + (k % 3) * .7), Vector3(.42, .28 + .05 * (k % 2), .45), Mats.get_mat(["canvas", "wood", "gpaint"][(k * 7) % 3]), false, 1, .1 * (k % 3 - 1))
func _dress():
	_interior()
	for x in [-14.5, -9.5, 10.5, 15]: put("window", Vector3(x, 2.35, 8.16), 0, false); var o := OmniLight3D.new(); o.position = Vector3(x, 2.2, 9.0); o.omni_range = 4.5; o.light_energy = .9; o.light_color = Color(1, .66, .3); world.add_child(o); G.lights.append({"node": o, "pos": o.position, "shoot": Vector3(0, -99, 0), "range": 4.0, "energy": .4, "dir": Vector3.DOWN, "cos": -2.0, "on": true, "power": true, "glass": null})
	for z in [-3.5, -9, -15]: put("window", Vector3(18.16, 2.35, z), PI / 2, false)
	for x in [-17.4, -6.8, 7.6, 17.4]: put("downpipe", Vector3(x, 0, 8.15), 0, false)
	for z in [-20, 6.5]: put("downpipe", Vector3(18.15, 0, z), PI / 2, false)
	for x in [-15.8, -11.8]: put("pipes", Vector3(x, .75, 8.15), 0, false)
	for z in [-7, -11, -15]: put("pipes", Vector3(18.15, .7, z), PI / 2, false)
	for x in [-14, -6, 2]: box(Vector3(x, .09, 7.82), Vector3(7.8, .16, .06), Mats.get_mat("black"), false)
	for x in [-15.6, -11.6, -7.6, -3.6, .4, 4.0]: put("duct", Vector3(x, 3.75, -20.6), 0, false)
	for x in [7.9, 11.9, 15.9]: put("duct", Vector3(x, 3.75, -4.7), 0, false)
	for x in [-15.8, -11.8, -7.8]: put("pipes", Vector3(x, 3.3, -4.12), PI, false); put("pipes", Vector3(x, 3.0, 7.84), PI, false)
	for x in [-3.9, 3.9]: put("pipes", Vector3(x, 3.6, -3.88), 0, false)
	for z in [-6.2, -10.2]: put("pipes", Vector3(-17.84, 3.4, z), PI / 2, false)
	for p in [[1.4, 7.7], [-2.4, -21.7], [6.3, -12.4], [5.7, 1.4]]: put("extinguisher", Vector3(p[0], .35, p[1]), PI, false)
	for p in [[-3.6, .8, -.45, .4], [16.8, .8, -7.6, 1.1], [16.9, .8, -10.1, 2], [8.5, .8, -20.7, .2], [11.0, .8, 7.1, 3], [-4.2, .8, -63.2, 1.8]]: put("papers", Vector3(p[0], p[1], p[2]), p[3], false)
	for p in [[-3.4, .77, .0], [16.6, .77, -9.0], [9.6, .77, -20.5], [11.9, .77, 7.3]]: put("mug", Vector3(p[0], p[1], p[2]), p[2], false)
	for p in [[-22, 41, .2], [-22.2, 41.1, .5], [13.5, 23, 1.2], [26.5, 16.5, .1], [-24.8, 11, .4], [10.8, 48.8, .3], [-17.5, 5, .2]]: put("pallet", Vector3(p[0], 0, p[1]), p[2], false)
	put("pallet", Vector3(-22.1, .15, 41), .35, false); put("pallet", Vector3(26.5, .15, 16.5), .3, false)
	for p in [[-11, 55.6], [16.5, 49], [24.8, 10.8], [-13.2, 9.8], [15.8, -30]]: put("cablecoil", Vector3(p[0], 0 if p[1] > -20 else -.2, p[1]), p[0], false)
	for p in [[-10.9, 8.3, 0.0], [12.8, 8.3, 0.0]]: var f := put("floodlight", Vector3(p[0], 4.05, p[1] + .1), p[2], false); f.rotation.x = .7; var l := light(Vector3(p[0], 4.0, p[1] + .4), 13, 12, Color(.72, .86, 1), 40, true, true, 1.4); l.node.rotation = Vector3(-.85, PI, 0); l.dir = -l.node.basis.z; l.glass = [f, "lamp"]
	cable(Vector3(-4.2, 5.5, 43.5), Vector3(-15.5, 5.5, 24.5), 1.0); cable(Vector3(-15.5, 5.5, 24.5), Vector3(-3.5, 5.5, 12), .8); cable(Vector3(-3.5, 5.5, 12), Vector3(-6, 4.4, 8), .2); cable(Vector3(9.5, 5.5, 41), Vector3(7.8, 5.5, 27), .8); cable(Vector3(7.8, 5.5, 27), Vector3(-3.5, 5.5, 12), 1.0); cable(Vector3(27, 5.5, 25), Vector3(22, 5.5, 5), .9); cable(Vector3(22, 5.5, 5), Vector3(18, 4.3, 2), .15)

func _courtyard():
	slab(-20, 20, -57.2, -22, -.25, 3, m_conc); var wm := ShaderMaterial.new(); wm.shader = load("res://shaders/water.gdshader"); wm.set_shader_parameter("noise", noise_tex); wm.set_shader_parameter("alpha", .80); wm.set_shader_parameter("deep", Color(.07, .10, .11) if not Lite.on() else Color(.045, .062, .068)); if Lite.on(): wm.set_shader_parameter("alpha", .90)
	box(Vector3(0, -.14, -39.6), Vector3(40, .02, 35), wm, false)
	wall(1, -20, -57.2, -21.8, -.3, 3.4, m_wall, [], .5); wall(1, 20, -57.2, -21.8, -.3, 3.4, m_wall, [], .5); wall(0, -57.2, -20, -4.6, -.3, 3.0, m_wall, [], .5); wall(0, -57.2, 4.6, 20, -.3, 3.0, m_wall, [], .5)
	for s in [[-4, -22.4, -4, -25.5], [-5, -26.2, -9.5, -28.8], [-11, -29.6, -13.6, -34], [-14, -35.4, -13.6, -41], [-12.8, -42.6, -9.5, -47], [-8, -48.2, -3.6, -51.8], [-2.4, -52.8, -.6, -57]]:
		var a := Vector2(s[0], s[1]); var b := Vector2(s[2], s[3]); var v := b - a; var base := box(Vector3((a.x + b.x) / 2, -.1, (a.y + b.y) / 2), Vector3(v.length(), .22, 1.25), m_wood, true, 1, -v.angle()); base.mesh = null
		for k in int(v.length() / .26): var bp := MeshInstance3D.new(); var bb := BoxMesh.new(); bb.size = Vector3(.235, .05, 1.3 + randf() * .12); bp.mesh = bb; bp.material_override = m_wood; bp.position = Vector3(-v.length() / 2 + .13 + k * .26, .09, randf_range(-.04, .04)); bp.rotation.y = randf_range(-.03, .03); base.add_child(bp)
		for q in [-.45, .45]: var jb := MeshInstance3D.new(); var jm := BoxMesh.new(); jm.size = Vector3(v.length(), .12, .12); jb.mesh = jm; jb.material_override = m_wood; jb.position = Vector3(0, 0, q); base.add_child(jb)
	var g := put("generator", Vector3(13, -.22, -36), PI / 2); generator_pos = g.position; slab(10.8, 15, -38.5, -33.5, -.03, .25, m_conc); G.loop3d("generator", g, 2, 24, 4.5); var go := OmniLight3D.new(); go.position = Vector3(11.8, 2.2, -36); go.omni_range = 7; go.light_color = Color(1, .55, .2); go.light_energy = 1.6; world.add_child(go)
	put("container", Vector3(-16.6, -.25, -47), PI / 2); put("boat", Vector3(15, -.2, -47), .7); put("spool", Vector3(4, -.25, -27)); put("crate", Vector3(6, -.25, -43)); put("crate", Vector3(7.1, -.25, -43.3), .4); put("drum", Vector3(-3, -.25, -34)); put("drum", Vector3(-2.3, -.25, -34.5)); put("barrier", Vector3(-6, -.25, -39), .9); put("barrier", Vector3(3.5, -.25, -51), .2)
	lamp(-17.5, -26, 1.4); lamp(17.5, -44, -1.6); lamp(-17.5, -53, 1.1)
	# hanging cargo over the middle
	box(Vector3(2, 4.6, -36.5), Vector3(.3, 9.8, .3), Mats.get_mat("ypaint")); box(Vector3(0, 9.4, -36.5), Vector3(6.5, .35, .35), Mats.get_mat("ypaint"), false); hook = Node3D.new(); hook.position = Vector3(-1.6, 7.6, -36.5); add_child(hook); var hk := prop("hook"); hook.add_child(hk); hk.position.y = .5; var cr := prop("crate"); cr.scale = Vector3.ONE * 1.9; hook.add_child(cr); cr.position.y = -2.0
	var ring := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 2.2; tm.outer_radius = 2.35; ring.mesh = tm; ring.material_override = Mats.plain(Color(.8, .5, .02), .6); ring.position = Vector3(-1.6, -.17, -36.5); ring.scale.y = .1; world.add_child(ring)
	put("breaker", Vector3(10.6, 1.1, -33.0), -PI / 2 + .3, false, .8); box(Vector3(10.7, .3, -33.0), Vector3(.12, 1.4, .12), Mats.get_mat("darkmetal"), false); add_inter(Vector3(10.6, 1.0, -33), 1.9, "Release the cargo", func(it): it.on = false; drop_hook())
	locker(Vector3(-19.5, -.2, -38), PI / 2)
## somebody lives here: a card game left half played, wet coats, boots, a heater
func _barracks():
	var dm := Mats.get_mat("darkmetal"); var st := Mats.get_mat("steel"); var wd := Mats.get_mat("wood"); var rb := Mats.get_mat("rubber"); var cl := Mats.plain(Color(.16, .19, .13), .95); var rd := Mats.plain(Color(.20, .045, .035), .95); var cr := Mats.plain(Color(.55, .50, .38), .9)
	bits(world, [[Vector3(11.6, .036, 3.2), Vector3(3.4, .012, 2.4), rd], [Vector3(11.6, .040, 3.2), Vector3(3.1, .012, 2.1), Mats.plain(Color(.24, .12, .06), .95)], [Vector3(11.6, .044, 3.2), Vector3(2.7, .012, 1.7), rd]])
	var t := Node3D.new(); t.position = Vector3(11.6, .04, 3.2); t.rotation.y = .2; world.add_child(t)
	bits(t, [[Vector3(0, .72, 0), Vector3(1.1, .05, .8), wd], [Vector3(-.46, .35, -.3), Vector3(.06, .7, .06), wd], [Vector3(.46, .35, -.3), Vector3(.06, .7, .06), wd], [Vector3(-.46, .35, .3), Vector3(.06, .7, .06), wd], [Vector3(.46, .35, .3), Vector3(.06, .7, .06), wd]]); _col(t, Vector3(1.1, .75, .8), 1, Vector3(0, .375, 0))
	for k in 9: var c := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(.062, .002, .09); c.mesh = bm; c.material_override = cr if k % 4 else rd; c.position = Vector3(-.36 + (k % 5) * .16, .747 + k * .0006, [-.24, .24][k / 5] + .02 * (k % 3)); c.rotation.y = -.5 + .27 * k; t.add_child(c)
	put("mug", Vector3(11.95, .79, 3.4), .6, false); put("chair", Vector3(10.6, .04, 3.1), 1.5, false); put("chair", Vector3(12.65, .04, 3.5), -2.1, false)
	# coats on hooks and boots under them, along the north wall
	bits(world, [[Vector3(12.0, 1.78, -3.78), Vector3(2.8, .10, .04), wd]])
	for k in 5:
		var x := 10.9 + k * .55; bits(world, [[Vector3(x, 1.72, -3.70), Vector3(.03, .05, .12), st]])
		if k != 2: bits(world, [[Vector3(x, 1.22, -3.68), Vector3(.40, .92, .14), cl], [Vector3(x - .20, 1.28, -3.68), Vector3(.11, .70, .12), cl], [Vector3(x + .20, 1.28, -3.68), Vector3(.11, .70, .12), cl], [Vector3(x, 1.64, -3.65), Vector3(.22, .12, .16), cl]])
		for s in [-.08, .08]: bits(world, [[Vector3(x + s, .15, -3.62), Vector3(.10, .24, .11), rb], [Vector3(x + s, .07, -3.55), Vector3(.10, .08, .26), rb]])
	# the heater everybody fights over
	bits(world, [[Vector3(7.05, .40, 1.4), Vector3(.18, .56, 1.0), dm], [Vector3(7.05, .10, 1.4), Vector3(.24, .05, 1.1), dm]])
	for k in 4: bits(world, [[Vector3(7.16, .22 + .12 * k, 1.4), Vector3(.03, .025, .86), Mats.glow(Color(1, .26, .05), 2.6)]])
	var o := OmniLight3D.new(); o.position = Vector3(7.7, .5, 1.4); o.omni_range = 3.2; o.light_color = Color(1, .36, .12); o.light_energy = 1.0; world.add_child(o)
	for q in [[15.4, 6.2], [15.4, 2.0], [8.7, 6.8]]: bits(world, [[Vector3(q[0], .20, q[1]), Vector3(.42, .34, .74), cl], [Vector3(q[0], .385, q[1]), Vector3(.45, .04, .77), dm], [Vector3(q[0] - .22, .30, q[1]), Vector3(.02, .07, .10), st]])
	label("LIGHTS OUT 22:00\nDO NOT HUM", Vector3(8.3, 2.2, 7.84), PI, .0020, Color(.85, .78, .6))
## Two places where a stolen voice can be sent into another room: the switchboard in the server hall, and the yard speaker by the generator.
const BOARD := Vector3(-2.3, 0, -5.95); const COMMS := Vector3(14.6, 0, -6.4); const HORN := Vector3(11.6, -.2, -40.6); const HORNS := [Vector3(-16.4, 0, -29.0), Vector3(16.4, 0, -44.6)]
var board_i: Dictionary; var horn_i: Dictionary; var _horn_l: Array = []
func _voices():
	var dm := Mats.get_mat("darkmetal"); var st := Mats.get_mat("steel"); var gp := Mats.paint(Color(.10, .17, .155), .25, .5, .2); var am := Mats.glow(Color(1, .62, .2), 3); var gn := Mats.glow(Color(.2, 1, .45), 3); var rb := Mats.get_mat("rubber")
	var n := Node3D.new(); n.position = Vector3(BOARD.x, .03, BOARD.z - .42); world.add_child(n)   # a waist-high console: cover, if you stay low behind it
	bits(n, [[Vector3(0, .5, 0), Vector3(2.1, 1.0, .46), gp], [Vector3(0, 1.02, .02), Vector3(2.2, .05, .56), dm], [Vector3(0, 1.17, -.12), Vector3(1.7, .26, .20), dm], [Vector3(0, 1.17, -.015), Vector3(1.6, .20, .01), st], [Vector3(.72, 1.09, .10), Vector3(.07, .07, .24), rb], [Vector3(.72, 1.10, .20), Vector3(.08, .09, .07), rb], [Vector3(.72, 1.10, .0), Vector3(.08, .09, .07), rb]])
	for k in 12: bits(n, [[Vector3(-.70 + .112 * k, 1.21, -.006), Vector3(.035, .035, .01), am if k == 8 else (gn if k % 5 == 1 else dm)], [Vector3(-.70 + .112 * k, 1.13, -.006), Vector3(.05, .05, .012), rb]])
	var face := Mats.paint(Color(.24, .30, .27), .2, .5, 0.0); var iv := Mats.plain(Color(.62, .58, .46), .5)   # doors, handles, a jack field with cords left hanging
	for k in 3: bits(n, [[Vector3(-.68 + .68 * k, .46, .236), Vector3(.62, .74, .02), face], [Vector3(-.44 + .68 * k, .50, .252), Vector3(.03, .16, .02), st], [Vector3(-.68 + .68 * k, .74, .250), Vector3(.30, .05, .01), iv], [Vector3(-.68 + .68 * k, .20, .250), Vector3(.40, .012, .01), dm], [Vector3(-.68 + .68 * k, .24, .250), Vector3(.40, .012, .01), dm]])
	for k in 14: bits(n, [[Vector3(-.90 + .14 * k, .93, .240), Vector3(.045, .045, .02), rb], [Vector3(-.90 + .14 * k, .93, .252), Vector3(.018, .018, .01), st]])
	for k in 4: var x: float = [-.76, -.34, .22, .64][k]; var cc := Mats.plain([Color(.45, .06, .04), Color(.50, .36, .05), Color(.06, .20, .32), Color(.45, .06, .04)][k], .6); bits(n, [[Vector3(x, .84, .27), Vector3(.018, .20, .018), cc], [Vector3(x + .07, .745, .27), Vector3(.15, .018, .018), cc], [Vector3(x + .14, .84, .27), Vector3(.018, .20, .018), cc]])
	_col(n, Vector3(2.1, 1.25, .5), 1, Vector3(0, .62, 0)); label("COMMS ROOM SPEAKER", Vector3(BOARD.x, 1.31, BOARD.z - .42), 0, .0006, Color(1, .75, .4)); var o := OmniLight3D.new(); o.position = Vector3(BOARD.x, 1.7, BOARD.z + .1); o.omni_range = 2.4; o.light_color = Color(1, .66, .3); o.light_energy = .8; world.add_child(o)
	board_i = add_inter(Vector3(BOARD.x, 1.0, BOARD.z - .2), 1.7, "", func(_it): get_parent().page())
	bits(world, [[Vector3(15.4, 3.1, -4.3), Vector3(.5, .36, .22), dm], [Vector3(15.4, 3.1, -4.42), Vector3(.42, .28, .02), st]])
	var h := Node3D.new(); h.position = HORN; world.add_child(h)
	bits(h, [[Vector3(0, .6, 0), Vector3(.12, 1.2, .12), st], [Vector3(0, 1.32, 0), Vector3(.52, .56, .22), Mats.get_mat("ypaint")], [Vector3(-.10, 1.36, .115), Vector3(.22, .30, .02), dm], [Vector3(.14, 1.32, .15), Vector3(.07, .30, .07), rb], [Vector3(-.10, 1.12, .115), Vector3(.10, .04, .02), am], [Vector3(0, 1.64, 0), Vector3(.62, .05, .34), dm]]); _col(h, Vector3(.5, 1.7, .3), 1, Vector3(0, .85, 0)); label("YARD SPEAKERS", Vector3(HORN.x, 1.49, HORN.z + .19), 0, .0007, Color(1, .75, .4)); var ho := OmniLight3D.new(); ho.position = HORN + Vector3(0, 1.9, .5); ho.omni_range = 3.4; ho.light_color = Color(1, .66, .3); ho.light_energy = 1.1; world.add_child(ho)
	horn_i = add_inter(HORN + Vector3(0, 1.2, .25), 1.7, "", func(_it): call_away())
	for i in 2: # horns on masts, lit so you can see where the voice will come from
		var q: Vector3 = HORNS[i] + Vector3([-1.6, 1.6][i], 0, 0); var sd: float = [1.0, -1.0][i]; bits(world, [[q + Vector3(0, 2.2, 0), Vector3(.14, 4.8, .14), st]])
		for a in [-.5, .5]:
			var c := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = .34; cm.bottom_radius = .07; cm.height = .62; cm.radial_segments = 14; c.mesh = cm; c.material_override = Mats.get_mat("ypaint"); c.position = q + Vector3(sd * .34, 3.9, a * .5); c.rotation = Vector3(0, a * sd, -PI / 2 * sd); world.add_child(c)
		var lm := Mats.glow(Color(1, .62, .2), 1).duplicate(); bits(self, [[q + Vector3(sd * .1, 3.4, 0), Vector3(.12, .12, .12), lm]]); var l := OmniLight3D.new(); l.position = q + Vector3(sd * .8, 3.2, 0); l.omni_range = 6; l.light_color = Color(1, .62, .28); l.light_energy = .5; add_child(l); _horn_l.append([lm, l, 0.0])
func horn_i_for() -> int: return 1 if 1 in G.feeds else 0   # always the far side from the feed that is left
func call_away():
	if G.cur_tape() == "": G.toast.emit("No tape to play. Hold R near a voice"); return
	var i := horn_i_for(); var k: String = G.cur_tape(); var nd := Node3D.new(); nd.position = HORNS[i] + Vector3.UP * .2; add_child(nd); G.sfx("lever", HORN, -4, 1.4); G.play_tape(k, nd, null); _horn_l[i][2] = 6.0; var pl: Dictionary = G.stats.get("played", {}); pl[k] = pl.get(k, 0) + 1; G.stats["played"] = pl
	if is_instance_valid(G.listener): G.listener.called(nd, k)
func _voice_tick(dt: float):
	if board_i.is_empty() or Engine.get_physics_frames() % 6: return
	var k: String = G.cur_tape(); var nm: String = G.tape_name(k) if k != "" else ""; var more := "   ([Q] other voice)" if G.tapes.size() > 1 else ""
	board_i.text = ("Send into the comms room: " + nm + more) if k != "" else "Switchboard: you need a voice on tape"; horn_i.text = ("Call across the yard: " + nm + more) if k != "" else "Yard speakers: you need a voice on tape"
	if feed_n.size() == 3 and 1 not in G.feeds: # it is standing over that one
		var L = G.listener; var over: bool = real_play() and G.feeds.size() > 0 and is_instance_valid(L) and L.state in ["wander", "scan", "hunt"] and L.global_position.distance_to(L.POST) < 3.0; feed_n[1].it.on = true; feed_n[1].it.text = "BLOCKED: it is standing over this one. Lure it away" if over else "Cut the feed  (loud)"; blocked = over
	board_i.on = not get_parent()._paging; horn_i.on = _horn_l[0][2] + _horn_l[1][2] <= 0
	for q in _horn_l: q[2] = maxf(0, q[2] - dt * 6); var on: float = q[2]; q[0].emission_energy_multiplier = 1.0 + (6.0 * absf(sin(G.time * 9)) if on > 0 else 0.0); q[1].light_energy = .5 + (2.4 if on > 0 else 0.0)
func drop_hook():
	if hook_state: return
	hook_state = 1; G.sfx("lever", Vector3(10.6, 1, -33), 2); await get_tree().create_timer(.35).timeout
	var t := create_tween(); t.tween_property(hook, "position:y", 1.7, .62).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); await t.finished
	var p := Vector3(-1.6, 0, -36.5); G.sfx("crash", p, 6, 1, 90); G.player.shake = .5
	if is_instance_valid(G.listener) and Vector2(G.listener.global_position.x - p.x, G.listener.global_position.z - p.z).length() < 3.0: G.listener.stun()
	if G.player.global_position.distance_to(p) < 2.2: G.player.hurt(200, p)
	G.noise(p, 40, "loud", self)

func _lighthouse():
	var C := Vector3(0, 0, -64); slab(-15, 15, -80, -57.2, 0, 3, m_conc)
	var wm := Mats.world("PaintedMetal012", Color(.62, .62, .60), .14, .8)
	for i in 24:
		var a := (i + .5) * TAU / 24; if absf(angle_difference(a, PI / 2)) < .24: continue
		var b := box(C + Vector3(cos(a) * 5.95, 2.6, sin(a) * 5.95), Vector3(.35, 5.2, 1.62), wm); b.rotation.y = -a
	box(C + Vector3(0, 4.3, 5.95), Vector3(3.2, 1.8, .4), wm); label("LAMP ROOM  ·  CHOIR", C + Vector3(0, 3.62, 6.17), 0, .0035)
	var lh := put("lighthouse", C, 0, false); lh.mesh = lh.mesh
	var ce := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 6; cm.bottom_radius = 6; cm.height = .2; ce.mesh = cm; ce.material_override = m_metal; ce.position = C + Vector3(0, 5.1, 0); world.add_child(ce)
	var fl := MeshInstance3D.new(); var fm := CylinderMesh.new(); fm.top_radius = 5.8; fm.bottom_radius = 5.8; fm.height = .06; fl.mesh = fm; fl.material_override = Mats.world("Tiles138", Color(.5, .5, .55), .5, .25); fl.position = C + Vector3(0, .01, 0); world.add_child(fl)
	choir = put("choir", C, 0, false, 1.15); _col(choir, Vector3(1.6, 3, 1.6), 1, Vector3(0, 1.5, 0)); glows["amber"] = Mats.get_mat("amber").duplicate(); glows["slot"] = Mats.get_mat("redlamp").duplicate()
	for i in choir.mesh.get_surface_count():
		var n: String = choir.mesh.surface_get_material(i).resource_name
		if n == "amber": choir.set_surface_override_material(i, glows.amber)
		if n == "redlamp": choir.set_surface_override_material(i, glows.slot)
	for k in (2 if Lite.on() else 5): var a := k * TAU / 5 + (.3 if not Lite.on() else 1.0); var o := SpotLight3D.new(); world.add_child(o); o.position = C + Vector3(cos(a) * 3.8, 4.6, sin(a) * 3.8); o.look_at(C + Vector3(0, 1.6, 0)); o.spot_range = 8; o.spot_angle = 26; o.light_energy = 3.2; o.light_color = Color(1, .72, .42); o.shadow_enabled = k < 2; o.light_volumetric_fog_energy = 3; fixtures.append(o)
	for a in [.6, 1.0, 2.2, 2.6]: put("rack", C + Vector3(cos(a) * 5.0, .03, -sin(a) * 5.0), -a + PI / 2 + PI, true)
	for q in [[Vector3(0, 4.3, 3.4), 9.0, 2.6, Color(1, .62, .34)], [Vector3(0, 1.9, -4.0), 3.4, 1.3, Color(1, .20, .10)], [Vector3(3.2, 2.4, 2.1), 2.6, 1.3, Color(1, .84, .62)], [Vector3(-3.6, 1.7, .6), 4.2, .9, Color(.45, .85, 1)]] + ([[Vector3(-1.2, 2.7, 5.0), 4.6, 2.4, Color(.50, .66, 1)]] if Lite.on() else []): var o := OmniLight3D.new(); o.position = C + q[0]; o.omni_range = q[1]; o.light_energy = q[2]; o.light_color = q[3]; o.light_specular = .4; o.shadow_enabled = false; world.add_child(o); room.append(o)
	# the two answers: a cable behind it, a microphone in front
	var dk := Mats.get_mat("darkmetal"); box(C + Vector3(0, .55, -4.7), Vector3(1.1, 1.1, .5), dk); box(C + Vector3(0, .62, -4.43), Vector3(.8, .7, .03), m_metal, false); label("MAIN FEED", C + Vector3(0, .92, -4.40), 0, .0016)
	for i in 9: var t := i / 8.0; var cb := box(C + Vector3(sin(t * 5) * .16, .10 + .28 * absf(cos(t * PI)), lerpf(-4.35, -1.0, t)), Vector3(.15, .15, .47), Mats.get_mat("rubber"), false); cb.rotation = Vector3(-.25 * sin(t * PI * 2), cos(t * 5) * .22, 0)
	box(C + Vector3(3.3, .02, 1.5), Vector3(.42, .04, .42), dk, false); box(C + Vector3(3.3, .72, 1.5), Vector3(.03, 1.4, .03), Mats.get_mat("steel"), false); var hd := MeshInstance3D.new(); var hc := CapsuleMesh.new(); hc.radius = .048; hc.height = .17; hd.mesh = hc; hd.material_override = Mats.get_mat("steel"); hd.position = C + Vector3(3.26, 1.48, 1.44); hd.rotation = Vector3(0, 0, .5); world.add_child(hd)
	put("desk", C + Vector3(-4.2, .03, 1.4), PI / 2); put("crt", C + Vector3(-4.2, .79, 1.2), PI / 2, false)
	beacon = Node3D.new(); beacon.position = C + Vector3(0, 23.4, 0); add_child(beacon)
	for s in [0.0, PI]: var b := SpotLight3D.new(); b.rotation = Vector3(-.10, s, 0); b.spot_range = 150; b.spot_angle = 5.5; b.light_energy = 60; b.light_color = Color(1, .93, .78); b.light_volumetric_fog_energy = 9; b.shadow_enabled = false; beacon.add_child(b)
	var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/beam.gdshader")
	for s in 2:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 20:
			var a0 := i * TAU / 20; var a1 := (i + 1) * TAU / 20; var L := 95.0; var r := 7.0; var A := Vector3(cos(a0) * .9, sin(a0) * .9, 1); var B := Vector3(cos(a1) * .9, sin(a1) * .9, 1); var D := Vector3(cos(a0) * r, sin(a0) * r - 9, L); var E := Vector3(cos(a1) * r, sin(a1) * r - 9, L)
			for v in [[A, 1], [B, 1], [D, 0], [B, 1], [E, 0], [D, 0]]: st.set_color(Color(1, 1, 1, v[1])); st.add_vertex(v[0])
		st.index(); st.generate_normals(); var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = bm; mi.rotation.y = s * PI; mi.cast_shadow = 0; beacon.add_child(mi)

func _bake():
	_feeds(); _voices()   # before the walking map, so paths go round them
	var nm := NavigationMesh.new(); nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS; nm.geometry_collision_mask = 3; nm.cell_size = .2; nm.cell_height = .1; nm.agent_radius = .4; nm.agent_height = 1.8; nm.agent_max_climb = .3; nm.agent_max_slope = 40; nm.filter_baking_aabb = AABB(Vector3(-31, -1.6, -72), Vector3(62, 3.6, 143)); nm.region_min_size = 8
	NavigationServer3D.map_set_cell_size(get_world_3d().navigation_map, .2); NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, .1); nav.navigation_mesh = nm; nav.bake_navigation_mesh(false)

# ---------------------------------------------------------------- doors
func door(p: Vector3, axis: int, locked := false) -> Dictionary:
	var b := AnimatableBody3D.new(); b.sync_to_physics = false; b.collision_layer = 1; b.position = p; add_child(b); var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1.66, 2.46, .1) if axis == 0 else Vector3(.1, 2.46, 1.66); mi.mesh = bm; mi.material_override = Mats.world("MetalPlates013", Color(.55, .58, .6), .5, .6, .4); b.add_child(mi); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = bm.size; cs.shape = bs; b.add_child(cs)
	var lm := Mats.glow(Color(1, .1, .05) if locked else Color(.2, 1, .45), 3).duplicate(); for s in [-1, 1]: var l := MeshInstance3D.new(); var lb := BoxMesh.new(); lb.size = Vector3(.5, .03, .02) if axis == 0 else Vector3(.02, .03, .5); l.mesh = lb; l.material_override = lm; l.position = Vector3(0, .5, s * .055) if axis == 0 else Vector3(s * .055, .5, 0); b.add_child(l)
	var d := {"b": b, "p": p, "dir": Vector3(1.62, 0, 0) if axis == 0 else Vector3(0, 0, 1.62), "locked": locked, "k": 0.0, "hold": 0.0, "lamp": lm, "was": false}; doors.append(d); return d
func _doors_init():
	_gate(); voice_door = door(Vector3(0, 1.26, 8), 0, true); door(Vector3(-4, 1.26, -22), 0); door(Vector3(0, 1.26, -4), 0); door(Vector3(12, 1.26, -4), 0); door(Vector3(-6, 1.26, 3), 1); door(Vector3(6, 1.26, 3), 1); door(Vector3(6, 1.26, -14), 1)
	if G.checkpoint >= 2: voice_door.locked = false
## the tower is sealed until its three power feeds are cut. Each cut is loud: use the generator, the thunder, or a decoy.
var real := false   # test bots walk through gates unless this is set
const FEEDS := [Vector3(14.4, -.2, -39.6), Vector3(16.4, -.2, -54.6), Vector3(-18.6, -.2, -42.6)]
var feed_n: Array = []; var tower := {"b": null, "k": 0.0, "lamps": []}
func real_play() -> bool: return real or not G.player.bot
func next_feed(p: Vector3):
	if 0 not in G.feeds: return FEEDS[0]   # the first is a lesson: the generator covers it
	var best = null
	for i in 3: if i not in G.feeds and (best == null or p.distance_to(FEEDS[i]) < p.distance_to(best)): best = FEEDS[i]
	return best
func bits(p: Node3D, l: Array):
	for q in l: var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = q[1]; mi.mesh = bm; mi.material_override = q[2]; mi.position = q[0]; p.add_child(mi)
func _feeds():
	var dm := Mats.get_mat("darkmetal"); var st := Mats.get_mat("steel"); var hz := Mats.plain(Color(.42, .24, .02), .75); var rb := Mats.get_mat("rubber")
	for i in 3:
		var n := Node3D.new(); n.position = FEEDS[i]; n.rotation.y = [0.0, 0.0, PI / 2][i]; world.add_child(n); var live := Node3D.new(); live.position = n.position; live.rotation = n.rotation; add_child(live);   # the box is merged with the scenery, what moves or changes colour is not
		var lamp := Mats.glow(Color(1, .1, .05), 5).duplicate(); var o := OmniLight3D.new(); o.position = Vector3(0, 1.9, .5); o.omni_range = 5; o.light_color = Color(1, .16, .08); o.light_energy = 1.6; live.add_child(o)
		bits(n, [[Vector3(0, .75, 0), Vector3(.78, 1.5, .42), dm], [Vector3(0, 1.0, .22), Vector3(.62, .72, .03), st], [Vector3(0, .42, .22), Vector3(.62, .16, .03), hz], [Vector3(0, 1.52, 0), Vector3(.86, .05, .5), dm]]); bits(live, [[Vector3(0, 1.62, 0), Vector3(.20, .24, .20), lamp]])
		var gp := Mats.paint(Color(.15, .21, .19), .35, .5); var bl := Mats.get_mat("black"); var iv := Mats.plain(Color(.72, .68, .55), .5)   # door, louvres, dials, conduit, a plate with its name
		bits(n, [[Vector3(0, .06, 0), Vector3(1.05, .16, .68), m_conc], [Vector3(0, .80, .225), Vector3(.70, 1.30, .03), gp], [Vector3(-.40, .78, 0), Vector3(.03, 1.36, .44), gp], [Vector3(.40, .78, 0), Vector3(.03, 1.36, .44), gp], [Vector3(-.335, .80, .25), Vector3(.03, 1.30, .03), st], [Vector3(.335, .80, .25), Vector3(.03, 1.30, .03), st], [Vector3(-.17, 1.24, .25), Vector3(.20, .20, .02), st], [Vector3(-.17, 1.24, .262), Vector3(.16, .16, .01), iv], [Vector3(-.15, 1.25, .27), Vector3(.012, .09, .008), bl], [Vector3(.31, .95, .26), Vector3(.05, .12, .05), st], [Vector3(-.5, .9, -.05), Vector3(.07, 1.7, .07), st], [Vector3(-.5, 1.74, -.05), Vector3(.24, .07, .07), st], [Vector3(.12, 1.62, 0), Vector3(.02, .30, .30), st], [Vector3(-.12, 1.62, 0), Vector3(.02, .30, .30), st], [Vector3(0, 1.78, 0), Vector3(.26, .02, .30), st]])
		for k in 5: bits(n, [[Vector3(-.17, .66 + .05 * k, .25), Vector3(.24, .018, .02), bl]])
		for k in 4: bits(n, [[Vector3(-.24 + .16 * k, .30, .25), Vector3(.08, .12, .012), hz if k % 2 == 0 else bl]])
		var pl: Vector3 = FEEDS[i] + n.basis * Vector3(.02, 1.455, .245); label("TOWER FEED %d" % (i + 1), pl, n.rotation.y, .0009, Color(.95, .82, .5))
		var h := Node3D.new(); h.position = Vector3(.18, 1.0, .25); live.add_child(h); bits(h, [[Vector3(0, .15, .05), Vector3(.05, .34, .05), hz], [Vector3(0, .32, .05), Vector3(.18, .06, .06), rb]])
		for k in 7: var t := k / 6.0; var cb := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(.13, .13, .5); cb.mesh = bm; cb.material_override = rb; cb.position = Vector3(-.2 + sin(k * 1.3) * .08, .12 + .5 * (1 - t) * (1 - t), -.3 - k * .42); cb.rotation = Vector3(-.5 * (1 - t), sin(k * 2.1) * .2, 0); n.add_child(cb)
		_col(n, Vector3(.8, 1.7, .5), 1, Vector3(0, .85, 0)); var f := {"o": o, "lamp": lamp, "h": h}; feed_n.append(f)
		f["it"] = add_inter(FEEDS[i] + n.basis.z * .3 + Vector3.UP * 1.0, 1.8, ["Cut the feed  (the generator covers it)", "Cut the feed  (loud)", "Crank the feed down  (slow, clanks)"][i], func(_it): cut_feed(i)); if i in G.feeds: _feed_off(f)
	var b := AnimatableBody3D.new(); b.sync_to_physics = false; b.collision_layer = 1; b.position = Vector3(0, 1.65, -57.72); add_child(b); tower.b = b
	bits(b, [[Vector3.ZERO, Vector3(3.3, 3.3, .16), Mats.world("MetalPlates013", Color(.5, .52, .55), .5, .6, .4)], [Vector3(0, 0, .1), Vector3(.05, 3.3, .04), dm], [Vector3(0, -.9, .1), Vector3(3.3, .22, .03), hz]]); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(3.3, 3.3, .2); cs.shape = bs; b.add_child(cs)
	for i in 3: var lm := Mats.glow(Color(1, .1, .05), 6).duplicate(); tower.lamps.append(lm); bits(self, [[Vector3(-.5 + i * .5, 3.95, -57.78), Vector3(.22, .22, .12), lm]])
	if G.checkpoint >= 4: tower.k = 1.0
func _feed_off(f): f.it.on = false; f.o.light_color = Color(.2, 1, .45); f.o.light_energy = .5; f.lamp.emission = Color(.2, 1, .45); f.h.rotation.x = 2.4
var blocked := false
func cut_feed(i: int):
	var P = G.player; if i in G.feeds: return
	if i == 1 and blocked: G.toast.emit("NOT WHILE IT STANDS THERE\nplay it a voice over the yard speakers"); return
	var at: Vector3 = FEEDS[i] + Vector3.UP; var f: Dictionary = feed_n[i]
	if i == 2: # a hand crank: four long seconds, and every turn clanks. Wait for thunder, or give it something else to listen to.
		if crank.on: crank.on = false; return
		crank.on = true; P.facing = atan2(FEEDS[i].x - P.global_position.x, FEEDS[i].z - P.global_position.z); P.model.rotation.y = P.facing; var tick := 0.0; var where: Vector3 = P.global_position
		while crank.k < 1.0 and crank.on:
			await get_tree().physics_frame
			if not is_inside_tree() or P.dead: crank.on = false; return
			var dt := get_physics_process_delta_time(); crank.k += dt / 4.0; G.stats["crank"] = crank.k; tick -= dt; f.h.rotation.x = crank.k * TAU * 3.0; P.pose.r_target = f.h.global_position; P.pose.r_w = 1.0
			if tick <= 0: tick = .8; G.sfx("lever", at, 0, randf_range(.8, .95), 50); var cr: float = G.d(7.5, 9.0) if G.stats.get("cdeaths", 0) < 2 else G.d(5.0, 8.0); ring(FEEDS[i], cr, Color(1, .3, .15)); G.noise(FEEDS[i], cr, "crank", P); P.pose.jolt(Vector3(-.10, .05, 0)); Pad.rumble(.3, .1, .1)
			if P.global_position.distance_to(where) > .45: crank.on = false   # step away to stop; the crank keeps its place
		if not crank.on: return
		crank.on = false
	else:
		P.lock = .9; P.pose.jolt(Vector3(-.2, 0, 0)); await get_tree().create_timer(.45).timeout
		if not is_inside_tree() or P.dead: return
	if i in G.feeds: return
	G.feeds.append(i); _feed_off(f); G.sfx("lever", at, 6, .75, 70); G.sfx("powerdown", at, 2, 1.2, 60); P.shake = .22; Pad.rumble(.7, .7, .2); spark(at, Vector3.UP); var n: int = G.feeds.size(); var L = G.listener; var up: bool = is_instance_valid(L)
	var busy: bool = i == 1 and up and L.global_position.distance_to(at) > 6.0; var cr2 := 5.0 if busy else 16.0   # drawn off first: the clever way is the quiet way
	if i != 2 and n < 3: ring(FEEDS[i], cr2, Color(1, .3, .15)); G.noise(FEEDS[i], cr2, "crank", P)
	var heard: bool = up and L.state == "hunt"
	G.toast.emit("FEED CUT  %d / 3\n%s" % [n, "it heard that: crouch, and get clear" if heard else ("it is busy elsewhere" if busy else "nothing heard it")]); G.safe_pos = [3, P.global_position]; Store.save_run()
	if n < 3:
		await get_tree().create_timer(2.2).timeout
		if is_inside_tree(): G.speak("pa%d" % n, tower.b, "", 6)
	else: confront()
## the tower groans open, the Listener comes, and for the first time Marlow lies to you. Die here and it all happens again
func confront():
	var P = G.player; var L = G.listener; var up: bool = is_instance_valid(L)
	if true:
		G.sfx("powerdown", tower.b.global_position, 6, .7, 80); G.weather.masking = false; if G.weather.state == "thunder" or G.weather.t < 16: G.weather.state = "wait"; G.weather.t = 22
		if up and real_play(): L.sentry()
		var t := 0.0
		while t < 9.0 and (t < 1.6 or up and is_instance_valid(L) and L.state == "sentry" and not L.sentry_ready): await get_tree().create_timer(.1).timeout; t += .1; if not is_inside_tree(): return
		await get_tree().create_timer(1.3).timeout
		if is_inside_tree() and not P.dead: G.radio("lie", false, true)
var crank := {"on": false, "k": G.stats.get("crank", 0.0)}   # the crank remembers, even through a rewind
## the yard gate: opens for any voice it has heard on duty
var gate := {"b": null, "k": 0.0, "open": false, "lamp": null}
func _gate():
	var b := AnimatableBody3D.new(); b.sync_to_physics = false; b.collision_layer = 2; b.position = Vector3(0, 0, 46); add_child(b); gate.b = b; gate.open = G.checkpoint > 0; gate.k = 1.0 if gate.open else 0.0
	var fm := ShaderMaterial.new(); fm.shader = load("res://shaders/fence.gdshader"); var st := Mats.get_mat("steel"); var parts := [[Vector3(0, 1.3, 0), Vector3(5.9, 2.5, .02), fm]]
	for x in [-2.95, -1.0, 1.0, 2.95]: parts.append([Vector3(x, 1.3, 0), Vector3(.07, 2.6, .07), st])
	for y in [.08, 2.58]: parts.append([Vector3(0, y, 0), Vector3(5.95, .07, .07), st])
	for q in parts: var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = q[1]; mi.mesh = bm; mi.material_override = q[2]; mi.position = q[0]; mi.cast_shadow = 0 if q[2] == fm else 1; b.add_child(mi)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(5.95, 3.6, .14); cs.shape = bs; cs.position.y = 1.7; b.add_child(cs)
	var post := Node3D.new(); post.position = Vector3(2.55, 0, 46.55); add_child(post)
	gate.lamp = Mats.glow(Color(1, .1, .05), 4).duplicate()
	for q in [[Vector3(0, .65, 0), Vector3(.12, 1.3, .12), st], [Vector3(0, 1.42, 0), Vector3(.34, .44, .16), Mats.get_mat("darkmetal")], [Vector3(0, 1.58, .085), Vector3(.24, .035, .02), gate.lamp], [Vector3(0, 1.36, .085), Vector3(.2, .2, .02), st]]: var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = q[1]; mi.mesh = bm; mi.material_override = q[2]; mi.position = q[0]; post.add_child(mi)
	var o := OmniLight3D.new(); o.position = Vector3(0, 1.6, .4); o.omni_range = 3.2; o.light_energy = 1.1; o.light_color = Color(1, .15, .08); post.add_child(o); gate["o"] = o
	_mark(post, "SPEAK", Vector3(0, 1.72, .09), 0, .0012)
## the door has opinions about the wrong voice
const WRONG := {"snore": "The door is not impressed.", "whistle": "The door is not a dog.", "chat": "The door does not care for gossip.", "come": "The door cannot come here. It is a door.", "clear": "Good to know. Still locked.", "hum": "The door hums along. It stays shut."}
func door_wrong(p: Vector3, kind: String, d: float):
	if not voice_door.locked or not G.power or p.distance_to(voice_door.p) > 6: return
	await get_tree().create_timer(d + .2).timeout
	if is_inside_tree(): G.speak("door_no", voice_door.b, "", 2); G.toast.emit(WRONG.get(kind, "Voice not recognised."))
func gate_hear(p: Vector3, d: float):
	if gate.open or p.distance_to(Vector3(1, 0, 46)) > 8: return
	await get_tree().create_timer(d + .2).timeout
	if is_inside_tree() and not gate.open: gate_open(); G.toast.emit("THE GATE BELIEVES YOU"); G.sfx("ui_ok", Vector3(2.5, 1.5, 46), 4); G.radio("m_gate")
func gate_open(): gate.open = true; G.sfx("door", Vector3(0, 1, 46), 0, .7)
func voice_door_open(): voice_door.hold = 6.0; G.speak("door_ok", voice_door.b, "", 2)
func voice_door_hear(p: Vector3, d: float):
	if p.distance_to(voice_door.p) > 6: return
	await get_tree().create_timer(d + .2).timeout
	if is_inside_tree(): voice_door.locked = false; voice_door_open(); G.toast.emit("The door believes you.")
## the tower door grinds, but does not open until the lie has been told and answered
var _heldt := 0.0; var _seal_t := 0.0
func _held(dt: float) -> bool:
	if not real_play() or G.feeds.size() < 3 or G.checkpoint > 3 or not is_instance_valid(G.listener) or not G.listener.active: return false
	_heldt += dt; return _heldt < 25.0 and (G.listener.state == "sentry" or not G.said.has("lie"))
func _physics_process(dt):
	if is_instance_valid(gate.b):
		if not gate.open and (G.player.bot and not real or G.guards.any(func(g): return g.state in ["alert", "search"] and absf(g.global_position.x) < 3.2 and absf(g.global_position.z - 46) < 2.0)): gate_open()
		gate.k = move_toward(gate.k, 1.0 if gate.open else 0.0, dt * .55); gate.b.position.x = -5.75 * smoothstep(0, 1, gate.k); var gc := Color(.2, 1, .45) if gate.open else Color(1, .12, .06); gate.lamp.emission = gc; gate.o.light_color = gc
	if is_instance_valid(tower.b):
		var shut: bool = G.feeds.size() < 3 and not (G.player.bot and not real) or get_parent().choir_t; var held := _held(dt)
		if (tower.k > 0.0 and tower.k < 1.0) == false and (tower.k < .5) != shut: G.sfx("door", tower.b.global_position, 4, .55, 60)
		tower.k = move_toward(tower.k, 0.0 if shut else (.10 if held and tower.k <= .10 else 1.0), dt * .5); tower.b.position.y = 1.65 + 3.1 * smoothstep(0, 1, tower.k)
		for i in 3: tower.lamps[i].emission = Color(.2, 1, .45) if i < G.feeds.size() else Color(1, .1, .05)
	var seal := false
	for d in doors:
		var near := false; var q: Vector3 = d.p - Vector3.UP * 1.2
		if is_instance_valid(G.player) and (not d.locked or not G.power or G.player.global_position.z < d.p.z): near = G.player.global_position.distance_to(q) < 1.9
		for g in G.guards: if g.state != "down" and g.state != "sleep" and g.global_position.distance_to(q) < (1.9 if not d.locked or g.state != "patrol" or g.global_position.z < d.p.z else 0.0): near = true
		d.hold = maxf(0, d.hold - dt)
		if d.hold > 0: near = true
		if d.p.x == -4.0 and d.p.z == -22.0 and (G.phase == "alert" or G.guards.any(func(g): return g.state == "alert")) and real_play() and G.player.global_position.z > -21.95: # an alarm seals the way out: no running for it
			near = false; seal = true; if G.player.global_position.distance_to(q) < 3.4 and G.time > _seal_t: _seal_t = G.time + 9.0; G.toast.emit("SEALED WHILE THE ALARM IS ON\nlose them, and it opens"); G.sfx("ui_no" if FileAccess.file_exists("res://audio/sfx/ui_no.ogg") else "lever", d.p, 0)
		elif d.p.x == -4.0 and d.p.z == -22.0 and real_play() and G.pair_posted() and G.player.global_position.z > -21.95: # two men are leaning on it
			near = false; if G.player.global_position.distance_to(q) < 2.2 and G.time > _seal_t: _seal_t = G.time + 6.0; G.toast.emit("THEY ARE LEANING ON THE DOOR\nget them away from it first")
		else: seal = false
		if near and not d.was: G.sfx("door", d.p, -4)
		d.was = near; d.k = move_toward(d.k, 1.0 if near else 0.0, dt * 2.2); d.b.position = d.p + d.dir * smoothstep(0, 1, d.k); d.lamp.emission = Color(1, .1, .05) if d.locked and d.hold <= 0 and G.power or seal else Color(.2, 1, .45)
	if Engine.get_physics_frames() % 30 == 0: _dry()
	if not G.power:
		power_t -= dt
		if power_t <= 0: set_power(true)
	_voice_tick(dt)
	if beacon: beacon.rotation.y += dt * .42
	scn.tick(dt)
	var vc := get_viewport().get_camera_3d()
	if vc: fill.light_energy = move_toward(fill.light_energy, .02 if indoors(vc.global_position) else .13, dt * .5)
	if is_instance_valid(G.weather): sky.set_shader_parameter("flash", G.weather.flash); env.ambient_light_energy = move_toward(env.ambient_light_energy, (lite.ambient(vc.global_position) if lite and vc else .52) + G.weather.flash * .5 + (.9 if not G.power and vc and indoors(vc.global_position) else 0.0), dt * 6)

func set_power(on: bool):
	if G.power == on: return
	G.power = on; G.sfx("powerup" if on else "powerdown", null, 0); G.sfx("lever", breaker_pos + Vector3.UP, 2)
	for l in G.lights: if l.power and l.on: _show(l, on)
	scn.power(on)
	if on: G.toast.emit("Power restored"); return
	power_t = 75; G.toast.emit("BLACKOUT\nlocks, lights and cameras are dead")
	var c: Array = G.guards.filter(func(g): return g.can_task() and g.zone == "yard" and g.rank != "serg"); c.sort_custom(func(a, b): return a.global_position.distance_to(breaker_pos) < b.global_position.distance_to(breaker_pos))
	await get_tree().create_timer(G.d(45, 25)).timeout
	if is_inside_tree() and not G.power and c.size() and is_instance_valid(c[0]) and c[0].can_task(): c[0].bark("power", true); c[0].state = "fix"; c[0].st = 4; c[0].goto(breaker_pos)
func _show(l: Dictionary, on: bool):
	l.node.visible = on
	if l.has("fill"): l.fill.visible = on
	if l.has("wet"): l.wet.visible = on
	if l.get("glass") != null:
		var g: MeshInstance3D = l.glass[0]
		if l.glass[1] == "m": g.material_override.emission_energy_multiplier = 4.0 if on else 0.0
		else: for i in g.mesh.get_surface_count(): if g.mesh.surface_get_material(i).resource_name == "lamp": g.set_surface_override_material(i, Mats.get_mat("lamp") if on else Mats.get_mat("black"))
func break_light(l: Dictionary):
	l.on = false; _show(l, false); G.sfx("glass", l.shoot, 2); G.noise(l.shoot + Vector3.DOWN * 3, 9, "glass", G.player)
	if l.has("cb"): l.cb.call()
	for g in G.guards: if g.can_task() and g.global_position.distance_to(l.pos) < 14: g.bark("dark", true); break

## crown of spray and a spreading ring
func splash(p: Vector3):
	var c := CPUParticles3D.new(); c.one_shot = true; c.explosiveness = .92; c.amount = 90; c.lifetime = 1.3; c.direction = Vector3.UP; c.spread = 38; c.initial_velocity_min = 2.0; c.initial_velocity_max = 6.5; c.gravity = Vector3(0, -9.8, 0); c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; c.emission_sphere_radius = .45; c.scale_amount_min = .4; c.scale_amount_max = 1.6
	var sm := SphereMesh.new(); sm.radius = .028; sm.height = .07; sm.radial_segments = 6; sm.rings = 3; var mt := StandardMaterial3D.new(); mt.albedo_color = Color(.75, .85, .92, .6); mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.roughness = .1; mt.emission_enabled = true; mt.emission = Color(.25, .32, .38); sm.material = mt; c.mesh = sm; c.position = p; add_child(c); c.emitting = true
	var ring := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = .86; tm.outer_radius = 1.0; ring.mesh = tm; var rm := mt.duplicate(); ring.material_override = rm; ring.position = p + Vector3.UP * .25; ring.scale = Vector3(.3, .05, .3); add_child(ring)
	var tw := create_tween().set_parallel(); tw.tween_property(ring, "scale", Vector3(2.8, .02, 2.8), 1.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD); tw.tween_property(rm, "albedo_color:a", 0.0, 1.8); tw.tween_property(rm, "emission_energy_multiplier", 0.0, 1.8)
	await get_tree().create_timer(2.5).timeout; c.queue_free(); ring.queue_free()
