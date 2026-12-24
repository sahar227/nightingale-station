class_name PoseMod extends SkeletonModifier3D
## Procedural layer over the mocap: planted feet, breathing, weight and momentum, flinches, coat sway, finger grips, arm IK, head look.
var r_target := Vector3.ZERO; var r_w := 0.0
var l_target := Vector3.ZERO; var l_w := 0.0
var look := Vector3.ZERO; var look_w := 0.0
var lean := 0.0; var twist := 0.0; var drop := 0.0; var roll := 0.0
var reel := 0.0; var kick := 0.0   # legs in the air, looking for the ground
var grip_r := .25; var grip_l := .25          # 0 open .. 1 fist
var breath := 1.0; var seed_ := 0.0           # breath rises after running
var plant := true; var speed := 0.0; var body: CollisionObject3D
var _i := {}; var _t := 0.0; var _jolt := Vector3.ZERO; var _jv := Vector3.ZERO; var _gr := .25; var _gl := .25; var _pel := 0.0; var _dr := 0.0
var _foot := [{"w": 0.0, "lock": Vector3.ZERO, "on": false, "off": 0.0}, {"w": 0.0, "lock": Vector3.ZERO, "on": false, "off": 0.0}]
var _coat := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]; var _cv := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]; var _lastp := Vector3.ZERO; var _vel := Vector3.ZERO
func _bone(n: String) -> int:
	if not _i.has(n): _i[n] = get_skeleton().find_bone(n)
	return _i[n]
## knock the torso: x pitch (+ forward), y yaw, z roll
func jolt(v: Vector3): _jv += v * 14.0
func _process_modification_with_delta(dt: float) -> void: _apply(minf(dt, .05))
func _apply(dt: float):
	var s := get_skeleton()
	if s == null: return
	_t += dt; var X := s.get_global_transform_interpolated(); var cam := get_viewport().get_camera_3d(); var near := cam != null and cam.global_position.distance_to(X.origin) < 24.0
	_jv += (-_jolt * 130.0 - _jv * 13.0) * dt; _jolt += _jv * dt
	_dr = lerpf(_dr, drop, 1 - exp(-9 * dt))
	if _dr > .004:   # deep crouch: hips sink, the feet stay where the clip put them
		var ft := [s.get_bone_global_pose(_bone("LeftFoot")).origin, s.get_bone_global_pose(_bone("RightFoot")).origin]
		s.set_bone_pose_position(0, s.get_bone_pose_position(0) + Vector3(0, -_dr, -_dr * .25)); _leg(s, "Left", ft[0]); _leg(s, "Right", ft[1])
	if plant and near: _feet(s, X, dt)
	if kick > .01:
		for q in [["Left", 0.0], ["Right", 2.4]]: var w := sin(_t * 8.5 + q[1]); _spin(s, _bone(q[0] + "UpLeg"), Quaternion(Vector3.RIGHT, (-.32 - w * .38) * kick)); _spin(s, _bone(q[0] + "Leg"), Quaternion(Vector3.RIGHT, (.62 + sin(_t * 8.5 + q[1] - .9) * .45) * kick))
	var br := sin(_t * (1.5 + breath * .8) + seed_) * .016 * breath; var idle := clampf(1.0 - speed * .8, 0, 1)
	var L := lean + _dr * .55 + _jolt.x + br; var T := twist + _jolt.y + sin(_t * .37 + seed_) * .035 * idle; var Z := roll + _jolt.z + sin(_t * .53 + seed_ * 2) * .012 * idle
	for b in ["Spine", "Chest"]: _spin(s, _bone(b), Quaternion(Vector3.UP, T * .5) * Quaternion(Vector3.RIGHT, L * .5) * Quaternion(Vector3.BACK, Z * .5))
	if near: for sd in ["Left", "Right"]: _spin(s, _bone(sd + "Shoulder"), Quaternion(Vector3.BACK, (1.0 if sd == "Left" else -1.0) * maxf(br, 0) * 1.6))
	_spin(s, _bone("Neck"), Quaternion(Vector3.RIGHT, -(_jolt.x + br) * .7 - _dr * .55))
	if look_w > .01:
		var h := _bone("Head"); var p := s.get_bone_global_pose(h); var d := (s.global_transform.affine_inverse() * look - p.origin).normalized(); var f := p.basis.z.normalized()
		var q := Quaternion(f, d); var ang := minf(q.get_angle(), 1.25)
		if ang > .01: _spin(s, _bone("Chest"), Quaternion(q.get_axis().normalized(), ang * look_w * .18)); _spin(s, _bone("Neck"), Quaternion(q.get_axis().normalized(), ang * look_w * .3)); _spin(s, h, Quaternion(q.get_axis().normalized(), ang * look_w * .52))
	if r_w > .01: _arm(s, "Right", r_target, r_w)
	if l_w > .01: _arm(s, "Left", l_target, l_w)
	if near: _fingers(s, dt); _cloth(s, X, dt)
	if reel != 0.0:
		s.set_bone_pose_rotation(_bone("Reel1"), Quaternion(Vector3.BACK, reel)); s.set_bone_pose_rotation(_bone("Reel2"), Quaternion(Vector3.BACK, reel * 1.2))

func _feet(s: Skeleton3D, X: Transform3D, dt: float):
	var inv := X.affine_inverse(); var sc := X.basis.get_scale().y; var sp := get_world_3d().direct_space_state; var want := [Vector3.ZERO, Vector3.ZERO]; var low := 0.0
	for k in 2:
		var F: Dictionary = _foot[k]; var pose := s.get_bone_global_pose(_bone(["LeftFoot", "RightFoot"][k])); var A := X * pose.origin; var h := pose.origin.y
		var q := PhysicsRayQueryParameters3D.create(A + Vector3.UP * .45, A + Vector3.DOWN * .5, 1); if body: q.exclude = [body.get_rid()]
		var hit := sp.intersect_ray(q); var off: float = clampf(hit.position.y - X.origin.y, -.34, .34) if hit and hit.normal.y > .6 else 0.0
		F.off = lerpf(F.off, off, 1 - exp(-14 * dt)); var down := h < .135
		if down and not F.on: F.on = true; F.lock = A
		elif not down: F.on = false
		var slip := Vector2(F.lock.x - A.x, F.lock.z - A.z).length()
		if F.on and slip > .20 * sc: F.on = false; F.w = 0.0; F.lock = A
		F.w = move_toward(F.w, 1.0 if F.on else 0.0, dt * (14.0 if F.on else 8.0))
		want[k] = Vector3(lerpf(A.x, F.lock.x, F.w), A.y + F.off, lerpf(A.z, F.lock.z, F.w)); low = minf(low, F.off)
	_pel = lerpf(_pel, low, 1 - exp(-10 * dt))
	if absf(_pel) > .002: s.set_bone_pose_position(0, s.get_bone_pose_position(0) + Vector3(0, _pel / sc, 0))
	for k in 2: _leg(s, ["Left", "Right"][k], inv * want[k])
func _leg(s: Skeleton3D, side: String, T: Vector3):
	var a := _bone(side + "UpLeg"); var b := _bone(side + "Leg"); var f := _bone(side + "Foot"); var A := s.get_bone_global_pose(a).origin; var B := s.get_bone_global_pose(b).origin; var fp := s.get_bone_global_pose(f); var C := fp.origin
	if T.distance_squared_to(C) < 1e-6: return
	var la := (B - A).length(); var lb := (C - B).length(); var v := T - A; var d := clampf(v.length(), .15, la + lb - .003); var dir := v.normalized(); var pole := B - (A + C) * .5
	if pole.length() < .02: pole = s.get_bone_global_pose(a).basis.z
	pole = (pole - dir * pole.dot(dir)).normalized(); var ca := clampf((la * la + d * d - lb * lb) / (2 * la * d), -1, 1); var B2 := A + dir * la * ca + pole * la * sqrt(1 - ca * ca); var C2 := A + dir * d
	_spin(s, a, Quaternion((B - A).normalized(), (B2 - A).normalized())); B = s.get_bone_global_pose(b).origin; C = s.get_bone_global_pose(f).origin
	_spin(s, b, Quaternion((C - B).normalized(), (C2 - B).normalized())); fp.origin = s.get_bone_global_pose(f).origin; s.set_bone_global_pose(f, fp)

func _fingers(s: Skeleton3D, dt: float):
	if _bone("LeftF1") < 0: return
	_gr = lerpf(_gr, grip_r, 1 - exp(-12 * dt)); _gl = lerpf(_gl, grip_l, 1 - exp(-12 * dt))
	for sd in [["Left", _gl, -1.0], ["Right", _gr, 1.0]]:
		var g: float = sd[1] + sin(_t * .9 + seed_ + sd[2]) * .02
		s.set_bone_pose_rotation(_bone(sd[0] + "F1"), Quaternion(Vector3.BACK, sd[2] * g * 1.25)); s.set_bone_pose_rotation(_bone(sd[0] + "F2"), Quaternion(Vector3.BACK, sd[2] * g * 1.45)); s.set_bone_pose_rotation(_bone(sd[0] + "Thumb"), Quaternion(Vector3.BACK, sd[2] * g * .55) * Quaternion(Vector3.RIGHT, g * .35))

## Coat skirts: pushed by the thighs, hang under gravity, lag behind the body
func _cloth(s: Skeleton3D, X: Transform3D, dt: float):
	if _bone("CoatFL") < 0 or dt <= 0: return
	var v := (X.origin - _lastp) / dt; _lastp = X.origin
	if v.length() > 12: v = Vector3.ZERO
	var acc := X.basis.inverse() * (v - _vel); _vel = _vel.lerp(v, 1 - exp(-10 * dt)); var hips := s.get_bone_global_pose(0).basis.get_rotation_quaternion(); var down := hips.inverse() * Vector3.DOWN
	var th := []
	for sd in ["Left", "Right"]: var d := s.get_bone_pose_rotation(_bone(sd + "UpLeg")) * Vector3.DOWN; th.append(Vector2(atan2(d.z, -d.y), atan2(d.x, -d.y)))
	var hang := Vector2(atan2(down.z, -down.y), atan2(down.x, -down.y)) * .8; var wind := Vector2(sin(_t * 2.3 + seed_), cos(_t * 1.7 + seed_)) * .025
	for k in 4:
		var front := k < 2; var me: Vector2 = th[k % 2]; var ot: Vector2 = th[(k + 1) % 2]; var t := hang + wind - Vector2(acc.z, acc.x) * .05
		var push := maxf(me.x * .92, ot.x * .55) if front else minf(me.x * .85, ot.x * .5)
		t.x = maxf(t.x, push) if front else minf(t.x, push); t.y += me.y * .4
		_cv[k] += ((t - _coat[k]) * 150.0 - _cv[k] * 13.0) * dt; _coat[k] += _cv[k] * dt; _coat[k] = _coat[k].clamp(Vector2(-1.3, -.6), Vector2(1.5, .6))
		if front: _coat[k].x = maxf(_coat[k].x, push - .06)
		else: _coat[k].x = minf(_coat[k].x, push + .06)
		s.set_bone_pose_rotation(_bone(["CoatFL", "CoatFR", "CoatBL", "CoatBR"][k]), Quaternion(Vector3.RIGHT, -_coat[k].x) * Quaternion(Vector3.BACK, _coat[k].y))

func _spin(s: Skeleton3D, b: int, q: Quaternion):
	var p := s.get_bone_global_pose(b)
	if not q.is_finite() or absf(q.length_squared() - 1.0) > .01 or absf(p.basis.determinant()) < 1e-6: return
	p.basis = Basis(q) * p.basis; s.set_bone_global_pose(b, p)
func _arm(s: Skeleton3D, side: String, tgt: Vector3, w: float):
	var a := _bone(side + "Arm"); var b := _bone(side + "ForeArm"); var h := _bone(side + "Hand")
	var A := s.get_bone_global_pose(a).origin; var B := s.get_bone_global_pose(b).origin; var C := s.get_bone_global_pose(h).origin
	var T := s.global_transform.affine_inverse() * tgt; var la := (B - A).length(); var lb := (C - B).length()
	var v := T - A; var d := clampf(v.length(), .12, la + lb - .004); var dir := v.normalized()
	if v.length() < .02 or not v.is_finite(): return
	var pole := Vector3(-.55 if side == "Right" else .55, -1, -.25); pole = (pole - dir * pole.dot(dir)).normalized()
	var ca := clampf((la * la + d * d - lb * lb) / (2 * la * d), -1, 1)
	var B2 := A + dir * la * ca + pole * la * sqrt(1 - ca * ca); var C2 := A + dir * d
	_spin(s, a, Quaternion.IDENTITY.slerp(Quaternion((B - A).normalized(), (B2 - A).normalized()), w))
	B = s.get_bone_global_pose(b).origin; C = s.get_bone_global_pose(h).origin
	_spin(s, b, Quaternion.IDENTITY.slerp(Quaternion((C - B).normalized(), (C2 - B).normalized()), w))
