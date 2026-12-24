class_name Actor extends CharacterBody3D
## Shared character plumbing: model, clips, footsteps. Models face +Z.
const SPEED := {"walk": 1.26, "walk2": 1.20, "run": 2.85, "run2": 2.73, "sneak": .89, "creep": 1.10, "creep2": 1.27, "stealth": .46, "limp": .63, "crawl": .95, "crouch": 1.8, "stride": 2.04, "drag": .80}
var model: Node3D; var skel: Skeleton3D; var ap: AnimationPlayer; var pose: PoseMod; var mesh: MeshInstance3D
var near_f := .95; var clip := ""; var facing := 0.0; var _acc := 0.0; var col: CollisionShape3D; var cap: CapsuleShape3D
static var _packed := {}

func setup(name_: String, sc := 1.0, rad := .32, h := 1.75):
	if not _packed.has(name_): _packed[name_] = load("res://assets/models/%s.glb" % name_)
	model = _packed[name_].instantiate(); add_child(model); model.scale = Vector3.ONE * sc; Mats.apply(model)
	ap = model.find_child("AnimationPlayer", true, false); skel = model.find_child("Skeleton3D", true, false); mesh = skel.find_children("*", "MeshInstance3D", true, false)[0]
	if Lite.on(): Lite.proxy(mesh, name_)
	mesh.extra_cull_margin = 2.0; mesh.set_instance_shader_parameter("rim_e", {"wren": .16, "guard": .19, "tallow": .08}.get(name_, .1)); near_f = 1.7 if name_ == "tallow" else .95; mesh.set_instance_shader_parameter("near_f", near_f)   # storm light catching the edges, so nobody is black on black
	for a in ap.get_animation_list():
		if a not in ["fall", "getup", "drink", "duck"]: ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	pose = PoseMod.new(); skel.add_child(pose); pose.body = self; pose.seed_ = randf() * 9
	cap = CapsuleShape3D.new(); cap.radius = rad; cap.height = h; col = CollisionShape3D.new(); col.shape = cap; col.position.y = h / 2; add_child(col)
	collision_layer = 4; collision_mask = 3; floor_max_angle = deg_to_rad(50); floor_snap_length = .3

const CYCLES := ["walk", "walk2", "run", "run2", "sneak", "creep", "creep2", "stealth", "limp", "crawl", "crouch", "stride", "drag"]
func play(c: String, spd := 1.0, blend := .28, from := -1.0):
	if clip != c:
		# gaits share a phase (left heel strike at 0), so switching never scrambles the legs
		var ph := -1.0
		if c in CYCLES and clip in CYCLES and ap.current_animation_length > 0: ph = fposmod(ap.current_animation_position / ap.current_animation_length, 1.0)
		clip = c; ap.play(c, blend)
		if from >= 0: ap.seek(from)
		elif ph >= 0: ap.seek(ph * ap.current_animation_length)
	ap.speed_scale = spd

var hurt_walk := false; var idle_clip := "idle"; var _ls := 0.0; var _ct := 0.0; var _lf := 0.0
func loco(speed: float, crouch := false, tense := false, crawl := false):
	var dt := get_physics_process_delta_time(); var acc := (speed - _ls) / maxf(dt, .001); _ls = speed; var tr := angle_difference(_lf, facing) / maxf(dt, .001); _lf = facing
	pose.speed = speed; pose.plant = not crawl and is_on_floor(); pose.lean = lerpf(pose.lean, clampf(acc * .022, -.16, .20) + (.05 if speed > 2.2 else 0.0), 1 - exp(-7 * dt)); pose.roll = lerpf(pose.roll, clampf(tr * speed * .012, -.14, .14), 1 - exp(-7 * dt))
	pose.breath = move_toward(pose.breath, 3.2 if speed > 3.0 else 1.0, dt * (.5 if speed > 3.0 else .22))
	_ct = 0.0 if not crawl else _ct + dt
	if crawl: play("crawl", maxf(speed / SPEED.crawl, .45 if _ct < .7 else 0.0), .30); ap.advance(dt * .6 if _ct < .5 and speed < .2 else 0.0); return
	if speed < .12: play("kneel" if crouch else idle_clip, 1.0, .35); return
	var c := "crouch" if crouch else ("run" if speed > 2.6 else ("creep" if tense else ("limp" if hurt_walk else ("stride" if speed > (1.45 if clip == "stride" else 1.6) else "walk"))))
	play(c, clampf(speed / SPEED[c], .4, 2.1), .25)

var rag: Ragdoll
func collapse(push := Vector3.ZERO):
	if rag == null: rag = Ragdoll.make(skel, ap, pose)
	rag.begin(push, velocity * .6); clip = ""

func surface_mat(n: String) -> StandardMaterial3D:
	for i in mesh.mesh.get_surface_count():
		if mesh.mesh.surface_get_material(i).resource_name == n:
			var m: StandardMaterial3D = Mats.get_mat(n).duplicate(); mesh.set_surface_override_material(i, m); return m
	return null

func turn_to(dir: Vector3, dt: float, rate := 8.0):
	if Vector2(dir.x, dir.z).length() < .01: return
	facing = lerp_angle(facing, atan2(dir.x, dir.z), 1.0 - exp(-rate * dt)); model.rotation.y = facing
func fwd() -> Vector3: return Vector3(sin(facing), 0, cos(facing))
func bone_pos(b: String) -> Vector3: return skel.global_transform * skel.get_bone_global_pose(skel.find_bone(b)).origin
func surface() -> String: return G.level.surface_at(global_position) if is_instance_valid(G.level) else "c"
func ray(a: Vector3, b: Vector3, mask := 1) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask))

## move_and_slide plus small step climbing
func slide(want: Vector3):
	var grounded := is_on_floor(); move_and_slide()
	if grounded and is_on_wall() and Vector2(want.x, want.z).length() > .2:
		var up := Vector3.UP * .36; var f := Vector3(want.x, 0, want.z).normalized() * .14
		if not test_move(global_transform, up) and not test_move(global_transform.translated(up), f):
			var keep := global_position; global_position += up + f; var c := move_and_collide(Vector3.DOWN * .40)
			if c == null or c.get_normal().y < .7: global_position = keep
			else: velocity.x = want.x; velocity.z = want.z
