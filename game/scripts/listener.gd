extends Actor
## The Listener: blind, armoured, and it hears everything. Dart-proof. Fond of its own lullaby.
var agent: NavigationAgent3D; var state := "wander"; var st := 0.0; var route: Array = []; var ri := 0; var tgt := Vector3.ZERO; var hum_t := 4.0; var scan_t := 14.0; var lullaby = null; var eye: StandardMaterial3D; var lamp: OmniLight3D; var _n := 0; var ears := 0.0; var active := false; var fast := false
const GAIN := 1.45
func _ready():
	setup("tallow", 1.32, .55, 2.3); G.listener = self; eye = surface_mat("redlamp"); surface_mat("amber")
	agent = NavigationAgent3D.new(); agent.path_desired_distance = .7; agent.radius = .6; add_child(agent)
	lamp = OmniLight3D.new(); lamp.light_color = Color(1, .1, .04); lamp.omni_range = 4.5; lamp.light_energy = 1.2; add_child(lamp); lamp.position = Vector3(0, 2.3, .6)
func goto(p: Vector3): tgt = p; agent.target_position = p
func hear(p: Vector3, r: float, kind: String, src):
	if state in ["stun", "grab", "lull"] or not active: return
	var g := GAIN * (1.9 if state == "scan" else 1.0) * (1.2 if state == "hunt" else 1.0)
	if G.is_indoors(p): g *= .25
	var d := global_position.distance_to(p)
	if d > r * g: return
	if src == G.player and d < 1.9: grab(); return
	if state != "hunt": G.sfx("listener_roar", global_position, 2, 1.0, 70); st = 1.0
	else: st = 0.0
	fast = r >= 8.0 or kind == "loud"; state = "hunt"; goto(p)
func hear_tape(p: Vector3, kind: String, d: float, node):
	if not active or state in ["stun", "grab"]: return
	if kind == "hum" and global_position.distance_to(p) < 26:
		state = "lull"; st = maxf(G.d(24.0, 16.0), d + 7); lullaby = node; G.toast.emit("It thinks it has company"); return
	hear(p, 22, "tape", null)
func dart(at): G.sfx("coin", at, 0, .5); G.toast.emit("Brass and canvas. Darts won't do it."); hear(at, 20, "ping", null)
func stun(): if state != "stun": state = "stun"; st = 40; G.sfx("listener_roar", global_position, 4, .6, 70); play("fall", 1.0, .5, 4.2); pose.plant = false; G.stats.kos += 1; G.toast.emit("THE LISTENER IS DOWN")
func grab():
	if G.player.dead or state == "grab" or G.ending or G.grab_grace > 0: return
	state = "grab"; st = 2.0; G.player.lock = 3; G.sfx("listener_roar", global_position, 6, 1.1, 70); G.player.hurt_t = 0
func _physics_process(dt):
	G.grab_grace = maxf(0, G.grab_grace - dt); _n += 1; var P = G.player; var spd := 0.0; var face = null; ears = lerpf(ears, 0.0, dt * 3); var d := global_position.distance_to(P.global_position); st -= dt
	active = G.started and not G.ending
	match state:
		"wander":
			spd = .85; hum_t -= dt; scan_t -= dt
			if Vector2(global_position.x - tgt.x, global_position.z - tgt.z).length() < 1.0 or tgt == Vector3.ZERO: ri = (ri + 1) % route.size(); goto(route[ri])
			if hum_t <= 0: hum_t = 19; G.speak("listener_hum", self, "hum", 3)
			if scan_t <= 0 and d < 34 and (G.checkpoint < 3 or G.is_indoors(P.global_position)): scan_t = 6
			elif scan_t <= 0 and d < 34: scan_t = 21; state = "scan"; st = 3.4; G.hush(self); G.sfx("listener_scan", global_position, 3, 1, 60); G.toast.emit("It is listening. Hold still.")
		"scan":
			ears = 1.0
			if st <= 0: state = "wander"
		"hunt":
			if st <= 0:
				spd = 4.5 if fast else 2.9   # running brings it running
				if Vector2(global_position.x - tgt.x, global_position.z - tgt.z).length() < 1.3 or st < -9: state = "scan"; st = 3.6; G.sfx("listener_scan", global_position, 3, 1.1, 60)
			else: face = tgt - global_position
		"lull":
			ears = -.4
			if is_instance_valid(lullaby):
				if global_position.distance_to(lullaby.global_position) > 2.6: spd = .9; if _n % 20 == 0: goto(lullaby.global_position)
				else: face = lullaby.global_position - global_position
			if st <= 0: state = "wander"; hum_t = 6
		"grab":
			face = P.global_position - global_position; pose.r_target = P.global_position + Vector3.UP * 1.3; pose.l_target = pose.r_target; pose.r_w = lerpf(pose.r_w, 1, dt * 6); pose.l_w = pose.r_w
			if st <= 1.0 and not P.dead:
				if P.hp > G.d(55, 70): # it lets go once: a fright, not a death
					state = "wander"; hum_t = 6; scan_t = 14; G.grab_grace = 7; pose.r_w = 0; pose.l_w = 0; P.lock = .3; P.hurt(G.d(55, 70), global_position); P.velocity = (P.global_position - global_position).normalized() * 9 + Vector3.UP * 3; G.cause = "The Listener heard you"; G.toast.emit("IT DROPPED YOU\nmove away, slowly")
				else: G.cause = "The Listener heard you"; P.hurt(500, global_position)
		"stun":
			velocity = Vector3.ZERO; lamp.light_energy = randf() * .3; eye.emission_energy_multiplier = randf()
			if st <= 0: state = "scan"; st = 3; clip = ""; pose.plant = true
			return
	if active and state in ["wander", "scan", "hunt"] and not P.disguised and d < 1.15 and P.hidden == null: grab()
	var want := Vector3.ZERO
	if spd > 0:
		want = agent.get_next_path_position() - global_position; want.y = 0; want = want.normalized() * spd if want.length() > .05 else Vector3.ZERO; face = want if want != Vector3.ZERO else face
	velocity = Vector3(move_toward(velocity.x, want.x, dt * 8), velocity.y - 14 * dt, move_toward(velocity.z, want.z, dt * 8)); slide(want)
	var sp := Vector2(velocity.x, velocity.z).length()
	if face != null: turn_to(face, dt, 5 if state == "hunt" else 2.5)
	if sp > .15: play("run" if sp > 2.0 else "walk", clampf(sp / (2.85 if sp > 2 else 1.26) / 1.32, .35, 1.4), .4)
	else: play("idle", .5, .5)
	_acc += sp * dt
	if _acc > (1.7 if sp > 2 else 1.0): _acc = 0; G.sfx("listener_step", global_position, 3 if sp > 2 else -3, randf_range(.92, 1.05), 45); P.shake = maxf(P.shake, clampf(.22 - d * .015, 0, .2))
	pose.twist = sin(G.time * (2.6 if state == "scan" else .5)) * (.75 if state == "scan" else .22); pose.lean = .22 if state == "scan" else (sin(G.time * 1.4) * .10 if state == "lull" else 0.0)
	var e := 7.0 if state == "hunt" else (3.0 + 3 * absf(sin(G.time * 9)) if state == "scan" else (.4 if state == "lull" else 2.0)); eye.emission_energy_multiplier = e; lamp.light_energy = e * .35; lamp.position = Vector3(sin(facing) * .7, 2.25, cos(facing) * .7)
