class_name Lite extends Node
## Browser / WebGL path. The Compatibility renderer has no volumetric fog, SSR, SDFGI or decals and pays once per object and
## again per shadowed light, so here the static level is merged, shadows go to the nearest lamps only, and haze is faked.
const CELL := 18.0; const SCELL := 16.0; const SKIP := ["lamppost", "floodlight", "parrot", "pistol", "choir", "locker", "hook"]
var L; var lamps: Array = []; var _t := 0.0; var moon: DirectionalLight3D; var max_shadows := 4; var merged := 0
var scale := 1.0; var _ft := 0.0; var _fn := 0; var _hold := 3.0; var auto := true; var lo := .5; var hi := 1.0

static func on() -> bool: return RenderingServer.get_current_rendering_method() == "gl_compatibility"

func setup(level):
	L = level; name = "Lite"; get_window().size_changed.connect(func(): quality(G.quality)); process_mode = Node.PROCESS_MODE_ALWAYS; _env(); _merge(); _rest(); _lights()

# ---------------------------------------------------------------- do not draw rooms nobody can see into
var zones: Array = []; var _z := 0.0
func _room(b: AABB) -> bool:   # wholly inside, so not a wall or roof that is also seen from the outside
	var a := b.position; var e := b.end
	return a.x > -17.6 and e.x < 17.6 and a.z > -21.6 and e.z < 7.6 and e.y < 4.1 or e.y < 5 and maxf(absf(a.x), absf(e.x)) < 5.2 and a.z > -69.2 and e.z < -58.8
func _zone(o: GeometryInstance3D, inn: bool): zones.append([o, inn, o.global_transform * o.get_aabb(), true])
func _rest():
	for o: GeometryInstance3D in L.world.find_children("*", "GeometryInstance3D", true, false):
		if o is MeshInstance3D and o.mesh == null: continue
		if o is Label3D: o.visibility_range_end = 42.0
		var q: Node = o; var post := false
		while q != L.world: post = post or q.has_meta("prop") and q.get_meta("prop") in ["lamppost", "pistol", "parrot"]; q = q.get_parent()
		if post: o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var b := o.global_transform * o.get_aabb(); _zone(o, _room(b))
func _see(c: Vector3, inn: bool, tower: bool):
	for z in zones:
		if not is_instance_valid(z[0]): continue
		var b: AABB = z[2]; var near := c.clamp(b.position, b.end).distance_to(c); var hall: bool = b.get_center().z > -50   # signals block, else lighthouse
		var v: bool = near < 16 if tower else near < 46 if inn else (not z[1] or c.clamp(Vector3(-18, 0, -22) if hall else Vector3(-6, 0, -70), Vector3(18, 4, 8) if hall else Vector3(6, 5, -58)).distance_to(c) < (20.0 if hall else 60.0))
		if v != z[3]: z[3] = v; RenderingServer.instance_set_visible(z[0].get_instance(), v)
	for g in G.guards: if is_instance_valid(g) and g.mesh: RenderingServer.instance_set_visible(g.mesh.get_instance(), inn == L.indoors(g.global_position) or g.global_position.distance_to(c) < 24)
## one skinned mesh for the shadow instead of one draw per material and light
static var _pc := {}
static func proxy(mi: MeshInstance3D, id: String):
	if not _pc.has(id) and baked() and _bk.get_meta("proxy").has(id): _pc[id] = _bk.get_meta("proxy")[id]
	if not _pc.has(id):
		var V := PackedVector3Array(); var B := PackedInt32Array(); var W := PackedFloat32Array(); var I := PackedInt32Array(); var wide := false
		for i in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(i); var b := V.size(); V.append_array(a[Mesh.ARRAY_VERTEX]); B.append_array(a[Mesh.ARRAY_BONES]); W.append_array(a[Mesh.ARRAY_WEIGHTS]); wide = a[Mesh.ARRAY_BONES].size() == a[Mesh.ARRAY_VERTEX].size() * 8
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; for q in ix.size(): ix[q] += b
			I.append_array(ix)
		var o := []; o.resize(Mesh.ARRAY_MAX); o[Mesh.ARRAY_VERTEX] = V; o[Mesh.ARRAY_BONES] = B; o[Mesh.ARRAY_WEIGHTS] = W; o[Mesh.ARRAY_INDEX] = I
		var fl := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if wide else 0; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o, [], {}, fl)
		if "--bake" in OS.get_cmdline_user_args():   # nobody counts the triangles of a shadow
			var st := SurfaceTool.new(); st.create_from(am, 0); st.deindex(); st.index(); var lod := st.generate_lod(1.0, 5000 * 3); var full := st.commit(null, fl); var ar := full.surface_get_arrays(0); print("proxy ", id, " ", ar[Mesh.ARRAY_INDEX].size() / 3, " -> ", lod.size() / 3)
			ar[Mesh.ARRAY_INDEX] = lod; am = ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar, [], {}, fl)
		_pc[id] = am
	var s := MeshInstance3D.new(); s.mesh = _pc[id]; s.skin = mi.skin; s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; mi.get_parent().add_child(s); s.skeleton = s.get_path_to(mi.get_node(mi.skeleton)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
# ---------------------------------------------------------------- one mesh per material and 14 m cell
func _static(n: Node) -> bool:
	var p := n
	while p != L.world:
		if p.has_meta("prop") and p.get_meta("prop") in SKIP: return false
		if p is MeshInstance3D == false: return false   # hung on a plain node: something that moves
		p = p.get_parent()
	return true
func _merge():
	var glass := {}; for l in G.lights: if l.get("glass") != null: glass[l.glass[0]] = true
	var bins := {}; var shade := {}; var size := {}; var todo := []
	for mi: MeshInstance3D in L.world.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.skin or not mi.visible or glass.has(mi) or not _static(mi): continue
		var ok := true
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i); if m == null or m is ShaderMaterial and m.shader.resource_path.contains("water"): ok = false
		if not ok: continue
		todo.append(mi)
	var bk: Resource = baked(); var saving := "--bake" in OS.get_cmdline_user_args()
	if bk and not saving and bk.get_meta("count") == todo.size():
		for b in bk.get_meta("bins"): _put(b[0], todo[b[1]].get_active_material(b[2]), b[3], false)
		for b in bk.get_meta("shade"): _put(b[0], _shade_mat(), b[1], true)
		for mi in todo: mi.mesh = null
		return
	if bk: push_warning("baked level does not match, merging now")
	for mi: MeshInstance3D in todo:
		for i in mi.mesh.get_surface_count(): var id := mi.get_active_material(i).get_instance_id(); size[id] = size.get(id, 0) + int(RenderingServer.mesh_get_surface(mi.mesh.get_rid(), i).get("index_count", 0)) / 3
	var at := -1; var outb := []; var outs := []
	for mi: MeshInstance3D in todo:
		at += 1; var X: Transform3D = mi.global_transform; var c: Vector3 = X * mi.mesh.get_aabb().get_center(); var cell := Vector3i(0, 1 if _room(X * mi.mesh.get_aabb()) else 0, 0)
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i); var big := CELL if size[m.get_instance_id()] > 6000 else 54.0; var key := [m.get_instance_id(), Vector3i(floori(c.x / big), cell.y, floori(c.z / big)), RenderingServer.mesh_get_surface(mi.mesh.get_rid(), i).format & 0xff]
			if not bins.has(key): var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); bins[key] = [st, m, at, i]
			bins[key][0].append_from(mi.mesh, i, X)
			if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or m is BaseMaterial3D and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
			var sc := Vector3i(floori(c.x / SCELL), cell.y, floori(c.z / SCELL)); if not shade.has(sc): shade[sc] = [PackedVector3Array(), PackedInt32Array()]
			var ar := mi.mesh.surface_get_arrays(i); var vs: PackedVector3Array = X * (ar[Mesh.ARRAY_VERTEX] as PackedVector3Array); var base: int = shade[sc][0].size(); var ix = ar[Mesh.ARRAY_INDEX]
			if ix == null: ix = PackedInt32Array(range(vs.size()))
			shade[sc][0].append_array(vs); var out := PackedInt32Array(); out.resize(ix.size())
			for q in ix.size(): out[q] = ix[q] + base
			shade[sc][1].append_array(out)
		merged += 1
	for k in bins: var b: Array = bins[k]; var me: ArrayMesh = b[0].commit(null, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES); outb.append([me, b[2], b[3], k[1].y == 1]); _put(me, b[1], k[1].y == 1, false)
	for k in shade:   # shadows need shapes only: one mesh per cell for every material together
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = shade[k][0]; a[Mesh.ARRAY_INDEX] = shade[k][1]; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); outs.append([am, k.y == 1]); _put(am, _shade_mat(), k.y == 1, true)
	for mi in todo: mi.mesh = null
	if saving: _bake.call_deferred(todo.size(), outb, outs)
var _sm: StandardMaterial3D
func _shade_mat() -> Material:
	if _sm == null: _sm = StandardMaterial3D.new(); _sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _sm
func _put(me: Mesh, m: Material, inn: bool, shadow: bool):
	var o := MeshInstance3D.new(); o.mesh = me; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; L.add_child(o); _zone(o, inn)
## tools/webbuild.py runs the game once with --bake: merging in the browser means reading every mesh back from the graphics card
static var _bk: Resource
static func baked() -> Resource:
	if _bk == null and ResourceLoader.exists("res://bake.res"): _bk = load("res://bake.res")
	return _bk
func _bake(count: int, bins: Array, shade: Array):
	await get_tree().create_timer(1).timeout
	var r := Resource.new(); r.set_meta("count", count); r.set_meta("bins", bins); r.set_meta("shade", shade); r.set_meta("proxy", _pc); print("BAKED ", count, " -> ", bins.size(), " + ", shade.size(), " proxies ", _pc.keys(), " err ", ResourceSaver.save(r, "res://bake.res", ResourceSaver.FLAG_COMPRESS)); get_tree().quit()
static func rain() -> MeshInstance3D:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array(); var r := RandomNumberGenerator.new(); r.seed = 7
	for i in 3600:
		var s := Vector3(r.randf(), r.randf(), r.randf()); for q in 4: v.append(s); uv.append(Vector2(q & 1, q >> 1))
		for q in [0, 1, 2, 1, 3, 2]: ix.append(i * 4 + q)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = ix; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mi := MeshInstance3D.new(); mi.mesh = am; var m := ShaderMaterial.new(); m.shader = load("res://shaders/rain.gdshader"); mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-500, -100, -500), Vector3(1000, 200, 1000)); return mi
var _pq: QuadMesh
func footprint(tex: Texture2D, p: Vector3, f: float, small: bool, a: float) -> MeshInstance3D:
	if _pq == null: _pq = QuadMesh.new(); _pq.size = Vector2.ONE; _pq.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new(); m.albedo_texture = tex; m.albedo_color = Color(1, 1, 1, a); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.roughness = .12; m.render_priority = -1
	var q := MeshInstance3D.new(); q.mesh = _pq; q.material_override = m; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.scale = Vector3(.12, 1, .16 if small else .30); q.rotation.y = f + PI; L.world.add_child(q)
	var h: Dictionary = L.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * .4, p + Vector3.DOWN * .4, 1)); q.position = (h.position if h else p) + Vector3.UP * .012; return q
# ---------------------------------------------------------------- haze and light
func _env():
	var e: Environment = L.env; e.ssr_enabled = false; e.sdfgi_enabled = false; e.volumetric_fog_enabled = false; e.ssao_enabled = false
	e.fog_enabled = true; e.fog_mode = Environment.FOG_MODE_EXPONENTIAL; e.fog_light_color = Color(.23, .315, .41); e.fog_light_energy = .34; e.fog_density = .0135; e.fog_sky_affect = .0; e.fog_sun_scatter = 0.0
	for c in L.get_children(): if c is DirectionalLight3D and c.shadow_enabled: moon = c
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; moon.directional_shadow_max_distance = 45; moon.shadow_normal_bias = 2.4; moon.shadow_bias = .12; moon.directional_shadow_split_1 = .28
func _lights():
	for n in L.world.find_children("*", "Light3D", true, false): _lamp(n, n.shadow_enabled)
	for l in G.lights:
		for d in lamps: if d.n == l.node or d.n == l.get("fill"): d.l = l
	for d in lamps: if d.l != null and d.n is SpotLight3D: haze(d.n, d.n.spot_angle, minf(d.n.spot_range, 9.0), (.15 if not d.inn else .04), true)
	for f in L.fixtures: haze(f, f.spot_angle * .8, 6.0, .12, false)
func _lamp(n: Light3D, sh: bool):
	n.shadow_enabled = false; n.shadow_bias = .22 if not L.indoors(n.global_position) else .6; n.shadow_normal_bias = 3.5; lamps.append({"n": n, "sh": sh, "inn": L.indoors(n.global_position), "l": null, "r": n.get("spot_range") if n is SpotLight3D else n.get("omni_range")})
## a light carried by somebody: same rules, moves about
func carried(n: SpotLight3D): n.shadow_bias = .5; n.shadow_normal_bias = 4.0; lamps.append({"n": n, "sh": n.shadow_enabled, "inn": null, "l": null, "own": true, "r": n.spot_range}); haze(n, n.spot_angle * .8, 6.0, .10, false)
static func haze(n: SpotLight3D, ang: float, len_: float, s: float, halo: bool):
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var r := len_ * tan(deg_to_rad(minf(ang, 62.0) * .72)); var N := 28
	for i in N + 1:
		var a := i * TAU / N; var d := Vector3(cos(a), sin(a), 0)
		for k in 7: var t := k / 6.0; st.set_uv(Vector2(float(i) / N, t)); st.set_normal((d * len_ + Vector3(0, 0, r)).normalized()); st.add_vertex(d * lerpf(.06, r, t) + Vector3(0, 0, -len_ * t))
	for i in N: for k in 6: var a := i * 7 + k; for q in [a, a + 1, a + 7, a + 1, a + 8, a + 7]: st.add_index(q)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); var m := ShaderMaterial.new(); m.shader = load("res://shaders/cone.gdshader"); m.set_shader_parameter("col", n.light_color); m.set_shader_parameter("strength", s); mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(mi)
	if not halo: return
	var h := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2.ONE * 3.2; h.mesh = qm; var hm := ShaderMaterial.new(); hm.shader = load("res://shaders/halo.gdshader"); hm.set_shader_parameter("col", n.light_color); hm.set_shader_parameter("strength", s * 3.4); h.material_override = hm; h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(h)

## ambient light for where the camera is: stands in for the bounced light the desktop version computes
func ambient(c: Vector3) -> float:
	var e: Environment = L.env
	if c.z < -57.5 and c.y < 5.2: e.ambient_light_color = Color(.55, .42, .30); e.fog_light_energy = .03; return .06
	if L.indoors(c): e.ambient_light_color = Color(.42, .50, .52); e.fog_light_energy = .22; return .27
	e.ambient_light_color = Color(.44, .56, .70); e.fog_light_energy = .40; return .46
func _process(dt):
	_t -= dt; _res(dt)
	if _t > 0 or not is_instance_valid(L): return
	_t = .15; var cam := get_viewport().get_camera_3d(); if cam == null: return
	var c := cam.global_position; var f := -cam.global_basis.z; var inn: bool = L.indoors(c); var tower: bool = c.z < -57.5 and c.y < 5.2; var cand := []
	moon.visible = not inn and not tower and (not is_instance_valid(G.weather) or G.weather.flash < .05)
	if is_instance_valid(G.weather): G.weather.sun.visible = G.weather.flash >= .05
	for i in range(lamps.size() - 1, -1, -1):
		var d: Dictionary = lamps[i]
		if not is_instance_valid(d.n): lamps.remove_at(i); continue
		var n: Light3D = d.n; var v := n.global_position - c; var dist := v.length(); var use := true
		if d.l != null: use = d.l.on and (G.power or not d.l.power)
		elif d.has("own"): use = n.visible
		if not d.has("own"):
			if d.inn != inn and dist > 15.0: use = false
			if tower != (n.global_position.z < -57.5 and n.global_position.y < 5.2) and dist > 9.0 and d.inn == false and tower: use = false
			if v.dot(f) < -d.r - 1.0 and dist > d.r + 3.0: use = false   # wholly behind the camera
			n.visible = use
		if use and d.sh and dist < 34: cand.append([dist - (6.0 if v.dot(f) > 0 else 0.0) + (4.0 if d.has("own") else 0.0), n])
		elif n.shadow_enabled: n.shadow_enabled = false
	_see(c, inn, tower)
	cand.sort_custom(func(a, b): return a[0] < b[0])
	for i in cand.size(): var s: bool = i < (max_shadows if inn or tower else mini(max_shadows, 2 if _q < 2 else 4)); if cand[i][1].shadow_enabled != s: cand[i][1].shadow_enabled = s

# ---------------------------------------------------------------- keep it smooth: 3D resolution follows the frame rate, text stays sharp
func _res(dt: float):
	_ft += dt; _fn += 1; _hold -= dt
	if _ft < 1.0: return
	var fps := _fn / _ft; _ft = 0; _fn = 0
	if not auto or _hold > 0 or get_tree().paused: return
	var old := scale
	if _try > 0:   # did the last step down buy anything? if not the processor is the limit: go back to a sharp picture
		if fps < _try * 1.07: scale = _from; _hold = 25.0
		_try = 0.0
	elif fps < 45 and scale > lo: _from = scale; _try = fps; scale = maxf(lo, scale * (.75 if fps < 32 else .87)); _hold = .6
	elif fps > 57 and scale < hi: scale = minf(hi, scale + .05); _hold = 5.0   # climb slowly so it never see-saws
	if scale != old: get_viewport().scaling_3d_scale = scale
var _try := 0.0; var _from := 1.0
var _q := 1
func quality(q: int):
	_q = q; max_shadows = [1, 3, 4][q]; var px := float(maxi(get_window().size.x, 1)); hi = clampf([1280.0, 1920.0, 2560.0][q] / px, .35, 1.0); hi = minf(hi, .7) if q == 0 else hi; lo = minf([.4, .5, .7][q], hi); scale = clampf(scale, lo, hi); var vp := get_viewport(); vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; vp.scaling_3d_scale = scale; vp.use_taa = false; vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]; L.env.glow_enabled = q > 0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q == 2 else DirectionalLight3D.SHADOW_ORTHOGONAL; moon.directional_shadow_max_distance = 45.0 if q == 2 else 34.0
	moon.shadow_enabled = q > 0; if is_instance_valid(G.weather): G.weather.sun.shadow_enabled = q > 0
