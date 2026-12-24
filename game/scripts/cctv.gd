extends Node3D
## Sweeping camera with a visible cone. Dies with the power, or with a dart.
var base := 0.0; var sweep := .75; var tilt := .5; var aware := 0.0; var alive := true; var cone: SpotLight3D; var _n := 0; var model: Node3D; var beep := 0.0; var entry := {}
func _ready():
	add_to_group("cctv")
	model = G.level.prop("cctv"); add_child(model); cone = SpotLight3D.new(); cone.spot_range = G.d(9.6, 13); cone.spot_angle = 24; cone.light_energy = 3.5; cone.light_color = Color(.4, 1, .6); cone.light_volumetric_fog_energy = 5; cone.shadow_enabled = true; model.add_child(cone); cone.position = Vector3(0, 0, .35); cone.rotation.y = PI
	if G.level.lite: G.level.lite.carried(cone)
	entry = {"node": cone, "pos": global_position, "shoot": global_position, "range": 0.0, "energy": 0.0, "dir": Vector3.DOWN, "cos": 1.0, "on": true, "power": true, "cb": func(): alive = false; cone.hide(); G.toast.emit("Camera disabled")}; G.lights.append(entry)
func reach() -> float: return G.d(9.0, 13.0)
func _physics_process(dt):
	_n += 1; var live := alive and G.power; cone.visible = live
	if not live: aware = 0; return
	if global_position.z < -20.0: base = lerpf(base, -.25 if G.checkpoint == 2 and not G.pair_posted() else -.95, dt * .8)   # it turns to look at the fuss as well
	model.rotation = Vector3(tilt, base + sin(G.time * .55) * sweep, 0); var P = G.player; var c: Vector3 = P.global_position + Vector3.UP * (.6 if P.crouch else 1.1); var o := global_position; var v := c - o
	var s: bool = v.length() < reach() and G.grace <= 0 and P.hidden == null and not (P.disguised and P.moving < .2) and model.global_basis.z.angle_to(v) < deg_to_rad(23) and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o + v.normalized() * .4, c, 1)).is_empty()
	aware = clampf(aware + (dt * G.d(.4, .55) if s else -dt * .5), 0, 1); cone.light_color = Color(.4, 1, .6).lerp(Color(1, .1, .05), aware)
	if s and aware > .1: beep -= dt; if beep <= 0: beep = .32 - aware * .22; G.sfx("ui", o, 4, 1.5)
	if aware >= 1 and s: G.tattle(P.global_position, "A camera saw you"); aware = G.d(0.0, .6)
