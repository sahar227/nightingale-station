extends Node3D
## Storm rhythm: lightning exposes you, then thunder (2 s later) hides your noise.
var flash := 0.0
var masking := false
var state := "wait"   # wait -> flash -> count -> thunder
var t := 9.0
var sun: DirectionalLight3D
var warn := false; var rain: GeometryInstance3D
var splash: GPUParticles3D
var _out: AudioStreamPlayer
var _in: AudioStreamPlayer
var _wind: AudioStreamPlayer
const COUNT := 2.2
const MASK := 5.0
signal struck

func _ready():
	G.weather = self
	sun = DirectionalLight3D.new(); sun.light_color = Color(.75, .85, 1.0); sun.light_energy = 0; sun.shadow_enabled = true; sun.rotation_degrees = Vector3(-52, 40, 0); sun.directional_shadow_max_distance = 60; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; add_child(sun)
	if Lite.on(): rain = Lite.rain(); add_child(rain)
	else: _rain()
	_sound()
func _rain():
	rain = GPUParticles3D.new(); rain.amount = 9000; rain.lifetime = .9; rain.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40)); rain.preprocess = 1.0
	var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(15, .5, 15); pm.direction = Vector3(.14, -1, .05); pm.spread = 1.5; pm.initial_velocity_min = 16; pm.initial_velocity_max = 20; pm.gravity = Vector3(0, -6, 0); pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	rain.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(.006, .42)
	var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(.72, .82, 1, .20); m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL; m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; m.roughness = .3; m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = .7; m.distance_fade_max_distance = 2.4; m.emission_enabled = true; m.emission = Color(.35, .42, .55); m.emission_energy_multiplier = .10; m.cull_mode = BaseMaterial3D.CULL_DISABLED; q.material = m
	rain.draw_pass_1 = q; rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(rain)
func _sound():
	for a in [["rain", -9.0], ["rain_in", -60.0], ["wind", -15.0]]:
		var p := AudioStreamPlayer.new(); p.stream = G.stream(a[0], true); p.volume_db = a[1]; add_child(p); p.play()
		if a[0] == "rain": _out = p
		elif a[0] == "rain_in": _in = p
		else: _wind = p

func _process(dt):
	var cam := get_viewport().get_camera_3d()
	if cam:
		if rain is MeshInstance3D: rain.material_override.set_shader_parameter("eye", cam.global_position - cam.global_basis.z * 5); rain.material_override.set_shader_parameter("flash", flash)
		else: rain.global_position = cam.global_position + Vector3(0, 9, 0) - cam.global_basis.z * 6
		var inside := G.is_indoors(cam.global_position)
		rain.visible = not inside
		_out.volume_db = move_toward(_out.volume_db, -34.0 if inside else -9.0, dt * 50); _in.volume_db = move_toward(_in.volume_db, -10.0 if inside else -50.0, dt * 50); _wind.volume_db = move_toward(_wind.volume_db, -30.0 if inside else -15.0, dt * 30)
	t -= dt
	match state:
		"wait": warn = t < 1.6; if t <= 0: strike()
		"count":
			flash = move_toward(flash, 0, dt * 1.7) if t < COUNT - .32 else (1.0 if fmod(t, .14) > .05 else .35)
			if t <= 0:
				state = "thunder"; t = MASK; masking = true; G.sfx("thunder%d" % (randi() % 3), null, 2 if not (cam and G.is_indoors(cam.global_position)) else -7, randf_range(.9, 1.08))
		"thunder":
			flash = 0
			if t <= 0: state = "wait"; t = randf_range(10, 17); masking = false
	sun.light_energy = flash * 4.0 + .0001
	sun.visible = flash > .01 or not Lite.on()   # a second shadowed light costs the browser a whole extra pass

func strike(): warn = false; state = "count"; t = COUNT; flash = 1; struck.emit()
