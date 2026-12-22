class_name Ragdoll extends PhysicalBoneSimulator3D
## Built on demand from the character skeleton. Settles, then is baked back into a still pose so it costs nothing.
const B := {"Hips": ["Spine", .13, ""], "Spine": ["Chest", .125, "cone"], "Chest": ["Neck", .145, "cone"], "Head": ["", .115, "neck"], "LeftArm": ["LeftForeArm", .05, "ball"], "LeftForeArm": ["LeftHand", .042, "elbow"], "RightArm": ["RightForeArm", .05, "ball"], "RightForeArm": ["RightHand", .042, "elbow"], "LeftUpLeg": ["LeftLeg", .075, "hip"], "LeftLeg": ["LeftFoot", .055, "knee"], "RightUpLeg": ["RightLeg", .075, "hip"], "RightLeg": ["RightFoot", .055, "knee"]}
const MASS := {"Hips": 14.0, "Spine": 12.0, "Chest": 18.0, "Head": 6.0, "LeftUpLeg": 9.0, "RightUpLeg": 9.0, "LeftLeg": 5.0, "RightLeg": 5.0}
var bones := {}; var on := false; var still := 0.0; var age := 0.0; var ap: AnimationPlayer; var pose: PoseMod; var sk: Skeleton3D
static func make(skel: Skeleton3D, ap_: AnimationPlayer, pose_: PoseMod) -> Ragdoll:
	var r := Ragdoll.new(); r.name = "Ragdoll"; r.ap = ap_; r.pose = pose_; r.sk = skel; skel.add_child(r)
	for n in B:
		var pb := PhysicalBone3D.new(); pb.name = "P" + n; r.add_child(pb); pb.bone_name = n; pb.mass = MASS.get(n, 2.5); pb.collision_layer = 8; pb.collision_mask = 1; pb.friction = .95; pb.bounce = 0.0; pb.linear_damp = .25; pb.angular_damp = 2.2
		var a := skel.get_bone_global_rest(skel.find_bone(n)).origin; var e := skel.get_bone_global_rest(skel.find_bone(B[n][0])).origin if B[n][0] != "" else a + Vector3(0, .16, .02)
		var c := CollisionShape3D.new(); var sh := CapsuleShape3D.new(); sh.radius = B[n][1]; sh.height = maxf((e - a).length() + B[n][1], B[n][1] * 2.05); c.shape = sh; var d := (e - a).normalized(); c.position = (e - a) * .5; c.basis = Basis(Quaternion(Vector3.UP, d)) if absf(d.y) < .999 else Basis.IDENTITY
		if n == "Hips": sh.height = .34; c.basis = Basis(Vector3.BACK, PI / 2); c.position = Vector3(0, .0, 0)
		pb.add_child(c)
		match B[n][2]:
			"cone", "neck", "ball", "hip":
				pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE; pb.set("joint_constraints/swing_span", {"cone": 22.0, "neck": 38.0, "ball": 75.0, "hip": 58.0}[B[n][2]]); pb.set("joint_constraints/twist_span", {"cone": 14.0, "neck": 30.0, "ball": 40.0, "hip": 18.0}[B[n][2]])
			"elbow", "knee":
				pb.joint_type = PhysicalBone3D.JOINT_TYPE_HINGE; pb.joint_rotation = Vector3(0, PI / 2, 0); pb.set("joint_constraints/angular_limit_enabled", true)
				var knee: bool = B[n][2] == "knee"; pb.set("joint_constraints/angular_limit_lower", -130.0 if not knee else -4.0); pb.set("joint_constraints/angular_limit_upper", 4.0 if not knee else 130.0)
		r.bones[n] = pb
	return r
func begin(push := Vector3.ZERO, vel := Vector3.ZERO):
	ap.active = false; pose.active = false; active = true; physical_bones_start_simulation(); on = true; still = 0; age = 0
	for n in bones: bones[n].linear_velocity = vel; if push != Vector3.ZERO: bones[n].angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))
	if push != Vector3.ZERO: for n in ["LeftLeg", "RightLeg"]: bones[n].apply_central_impulse(-push.normalized() * randf_range(3, 11))
	if push != Vector3.ZERO: bones["Chest"].apply_central_impulse(push * 18.0); bones["Head"].apply_central_impulse(push * 5.0)
func at(n := "Hips") -> Vector3: return bones[n].global_position if on else sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n)).origin
func pull(p: Vector3): var b: PhysicalBone3D = bones["Chest"]; b.linear_velocity = ((p - b.global_position) * 9.0).limit_length(3.2); still = 0; age = 0
## call every physics frame; true once it has come to rest and been baked
func settle(dt: float) -> bool:
	if not on: return true
	age += dt; still = still + dt if bones["Chest"].linear_velocity.length() < .12 and bones["Hips"].linear_velocity.length() < .12 else 0.0
	return still > .5 or age > 6.0
func bake(root: Node3D, model: Node3D):
	if not on: return
	var W := {}
	for n in bones: W[n] = bones[n].global_transform
	physical_bones_stop_simulation(); active = false; on = false
	root.global_position = Vector3(W["Hips"].origin.x, root.global_position.y, W["Hips"].origin.z); root.reset_physics_interpolation(); model.force_update_transform(); var inv := sk.global_transform.affine_inverse()
	for n in B: var t: Transform3D = inv * W[n]; sk.set_bone_global_pose(sk.find_bone(n), Transform3D(t.basis.orthonormalized(), t.origin))
func end(): 
	if on: physical_bones_stop_simulation(); on = false
	active = false; ap.active = true; pose.active = true; sk.reset_bone_poses()
