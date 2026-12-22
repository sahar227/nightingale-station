class_name Mats
## Material library: maps the material names authored in Sculta to PBR materials.
static var cache := {}

static func tex(n: String, s: String) -> Texture2D:
	var p := "res://assets/tex/%s_%s.jpg" % [n, s]
	return load(p) if ResourceLoader.exists(p) else null

static func pbr(set_name: String, col := Color.WHITE, uv := 1.0, rough := 1.0, metal := 0.0, nscale := 1.0, use_color := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if use_color: m.albedo_texture = tex(set_name, "c")
	m.normal_enabled = true
	m.normal_texture = tex(set_name, "n")
	m.normal_scale = nscale
	m.roughness = rough
	m.roughness_texture = tex(set_name, "r")
	m.metallic = metal
	m.metallic_specular = 0.5
	m.uv1_scale = Vector3.ONE * uv
	return m

static func world(set_name: String, col := Color.WHITE, uv := 0.5, rough := 1.0, metal := 0.0, nscale := 1.0) -> StandardMaterial3D:
	var m := pbr(set_name, col, uv, rough, metal, nscale)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	return m

static var noise_tex: NoiseTexture2D
static func noise() -> NoiseTexture2D:
	if noise_tex == null:
		noise_tex = NoiseTexture2D.new(); noise_tex.width = 512; noise_tex.height = 512; noise_tex.seamless = true; noise_tex.generate_mipmaps = true; noise_tex.normalize = true
		var fn := FastNoiseLite.new(); fn.frequency = .012; fn.fractal_octaves = 5; noise_tex.noise = fn
	return noise_tex
static func shade(sh: String, set_name: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % sh)
	m.set_shader_parameter("alb", tex(set_name, "c")); m.set_shader_parameter("nrm", tex(set_name, "n")); m.set_shader_parameter("rgh", tex(set_name, "r")); m.set_shader_parameter("noise", noise())
	for k in params: m.set_shader_parameter(k, params[k])
	return m
static func paint(c: Color, amount := .4, gloss := .45, wet := 1.0, scale := .5) -> ShaderMaterial:
	return shade("painted", "PaintedMetal012", {"tint": c, "amount": amount, "gloss": gloss, "wet": wet, "scale": scale, "rust": tex("Rust009", "c")})

static func glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c * 0.4
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m

static func plain(c: Color, r: float, me := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = r; m.metallic = me
	return m

static func coat(m: StandardMaterial3D, a := 0.6, r := 0.25) -> StandardMaterial3D:
	m.clearcoat_enabled = true; m.clearcoat = a; m.clearcoat_roughness = r
	return m

static func get_mat(n: String) -> Material:
	if cache.has(n): return cache[n]
	var m: Material = _make(n)
	m.resource_name = n
	cache[n] = m
	return m

static func _make(n: String) -> Material:
	match n:
		# characters
		"slicker": return shade("char", "Fabric061", {"tint": Color(.135, .145, .105), "use_col": .35, "scale": 8.0, "rough": .82, "nscale": .8, "wear_col": Color(.30, .29, .21), "wear": .35, "grime": .85, "coat": .10, "sheen": .12, "wet": .7})
		"trouser": return shade("char", "Fabric061", {"tint": Color(.15, .155, .17), "scale": 9.0, "rough": 0.95, "grime": 0.8, "sheen": 0.12, "wet": 0.5})
		"suit": return shade("char", "Fabric061", {"tint": Color(.062, .068, .082), "use_col": 0.0, "scale": 14.0, "rough": 1.15, "nscale": 0.7, "wear_col": Color(.10, .11, .13), "wear": 0.25, "grime": 0.35, "sheen": 0.1, "wet": 0.3})
		"cloak": return shade("char", "Fabric061", {"tint": Color(.135, .155, .205), "scale": 10.0, "rough": 0.92, "wear_col": Color(.30, .32, .37), "wear": 0.35, "grime": 0.6, "sheen": 0.22, "wet": 0.55})
		"divesuit": return shade("char", "Fabric061", {"tint": Color(.34, .27, .18), "scale": 5.0, "rough": 0.9, "nscale": 1.3, "wear_col": Color(.50, .43, .32), "wear": 0.5, "grime": 0.95, "sheen": 0.1, "wet": 0.6})
		"porcelain": return shade("char", "Concrete034", {"tint": Color(.80, .775, .73), "use_col": 0.0, "scale": 1.2, "rough": 0.42, "nscale": 0.1, "grime_col": Color(.10, .075, .05), "grime": 0.55, "coat": 0.85, "wet": 0.35})
		"glove": return shade("char", "Leather026", {"tint": Color(.055, .052, .050), "use_col": 0.0, "scale": 4.0, "rough": 0.95, "wear_col": Color(.19, .16, .13), "wear": 0.6, "grime": 0.4, "wet": 0.5})
		"leather": return shade("char", "Leather026", {"tint": Color(.135, .080, .048), "use_col": 0.0, "scale": 4.0, "rough": 0.95, "wear_col": Color(.36, .24, .15), "wear": 0.75, "grime": 0.6, "wet": 0.4})
		"rubber": return shade("char", "Leather026", {"tint": Color(.032, .033, .035), "use_col": 0.0, "scale": 2.0, "rough": 0.85, "nscale": 0.35, "wear_col": Color(.10, .10, .10), "wear": 0.4, "grime": 0.9, "wet": 0.9, "coat": 0.1})
		"canvas": return shade("char", "Fabric061", {"tint": Color(.30, .27, .19), "scale": 9.0, "rough": 1.0, "wear_col": Color(.45, .41, .31), "wear": 0.5, "grime": 0.7, "wet": 0.3})
		"helmet": return shade("char", "PaintedMetal012", {"tint": Color(.16, .18, .14), "use_col": 0.0, "scale": 1.6, "rough": 0.62, "nscale": 0.4, "wear_col": Color(.52, .52, .50), "wear": 0.9, "wear_metal": 0.9, "grime": 0.6, "wet": 0.9, "coat": 0.3})
		"darkmetal": return shade("char", "Metal027", {"tint": Color(.40, .41, .44), "scale": 2.0, "rough": 0.62, "metal": 0.75, "wear_col": Color(.58, .58, .57), "wear": 0.9, "wear_metal": 1.0, "grime": 0.45, "wet": 0.5})
		"steel": return shade("char", "Metal063", {"tint": Color(.62, .63, .66), "scale": 1.5, "rough": 0.55, "metal": 0.9, "wear_col": Color(.8, .8, .8), "wear": 0.6, "wear_metal": 1.0, "grime": 0.5, "wet": 0.5})
		"brass": return shade("char", "Metal063", {"tint": Color(.86, .56, .24), "scale": 1.6, "rough": 0.8, "metal": 0.95, "wear_col": Color(1.0, .78, .42), "wear": 0.5, "wear_metal": 1.0, "grime_col": Color(.045, .075, .055), "grime": 1.0, "wet": 0.6})
		"lead": return shade("char", "Metal063", {"tint": Color(.27, .28, .30), "scale": 2.0, "rough": 0.9, "metal": 0.6, "grime": 0.6})
		"suit2": return shade("char", "Leather026", {"tint": Color(.030, .032, .038), "use_col": 0.0, "scale": 5.0, "rough": 0.8, "wear_col": Color(.12, .12, .13), "wear": 0.5, "grime": 0.3, "wet": 0.6})
		"gold": return plain(Color(1.0, .70, .28), .22, 1.0)
		"warmglow": return glow(Color(1.0, .66, .30), 1.1)
		"black": return plain(Color(0.018, 0.019, 0.021), 0.45)
		"lamp": return glow(Color(1.0, 0.93, 0.80), 6.0)
		"visor": return glow(Color(0.75, 0.90, 1.0), 4.0)
		"amber": return glow(Color(1.0, 0.52, 0.12), 2.5)
		"redlamp": return glow(Color(1.0, 0.06, 0.03), 5.0)
		"ledgreen": return glow(Color(0.1, 1.0, 0.35), 4.0)
		# props
		"vendred": return paint(Color(.50, .035, .030), .12, .22, .8)
		"vendglow": return glow(Color(0.86, 0.95, 1.0), 1.5)
		"vendsign": return glow(Color(1.0, 0.22, 0.12), 1.4)
		"vendbtn": return glow(Color(0.35, 0.75, 1.0), 2.0)
		"canred": return plain(Color(0.7, 0.05, 0.05), 0.25, 0.6)
		"canblue": return plain(Color(0.05, 0.2, 0.6), 0.25, 0.6)
		"cangold": return plain(Color(0.8, 0.55, 0.12), 0.25, 0.7)
		"cpaint": return paint(Color(.36, .075, .05), .52, .50)
		"dpaint": return paint(Color(.10, .22, .26), .62, .45)
		"gpaint": return paint(Color(.23, .27, .255), .30, .45, .3)
		"ypaint": return paint(Color(.62, .36, .035), .42, .45)
		"concrete": return shade("wet", "Concrete034", {"tint": Color(.42, .42, .40), "scale": .5, "puddle": 0.0})
		"wood": return shade("char", "Planks021", {"tint": Color(.33, .31, .28), "scale": .9, "rough": .85, "grime": .5, "nscale": 1.4, "wet": .6})
		"white": return paint(Color(.62, .62, .59), .32, .5)
		"whitewash": return paint(Color(.60, .60, .56), .36, .7, .8, .15)
		"beige": return plain(Color(0.55, 0.50, 0.40), 0.55)
		"screen": return glow(Color(0.25, 1.0, 0.55), 0.8)
		"dogpaint": return paint(Color(.66, .67, .65), .16, .35, .7, 1.2)
		"dogeye": return glow(Color(0.4, 0.85, 1.0), 5.0)
		"orange": return plain(Color(1.0, 0.32, 0.03), 0.5)
		"rubberorange": return shade("char", "Leather026", {"tint": Color(.075, .078, .082), "use_col": 0.0, "scale": 1.5, "rough": 0.6, "nscale": 0.4, "grime": 0.4, "wet": 1.0})
		"glass":
			var g := plain(Color(0.75, 0.9, 0.85, 0.35), 0.03, 0.2)
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.cull_mode = BaseMaterial3D.CULL_DISABLED
			return g
	push_warning("unknown material " + n)
	return plain(Color.MAGENTA, 0.8)

static func apply(root: Node) -> void:
	for c in root.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(i)
			if sm: mi.set_surface_override_material(i, get_mat(sm.resource_name))
