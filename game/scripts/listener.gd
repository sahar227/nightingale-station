extends Actor
## The Listener: blind, armoured, and it hears everything. Dart-proof. Fond of its own lullaby.
var agent: NavigationAgent3D; var state := "wander"; var st := 0.0; var route: Array = []; var ri := 0; var tgt := Vector3.ZERO; var hum_t := 4.0; var scan_t := 14.0; var lullaby = null; var eye: StandardMaterial3D; var lamp: OmniLight3D; var _n := 0; var ears := 0.0; var active := false; var fast := false
const GAIN := 1.45
func _ready():
	setup("tallow", 1.32, .55, 2.3); G.listener = self; eye = surface_mat("redlamp"); surface_mat("amber")
	if G.checkpoint == 3 and (G.feeds.size() > 0 or G.stats.get("cdeaths", 0) > 0): soft = G.d(8.0, 3.0); call_deferred("_start_far")
	agent = NavigationAgent3D.new(); agent.path_desired_distance = .7; agent.radius = .6; add_child(agent)
	lamp = OmniLight3D.new(); lamp.light_color = Color(1, .1, .04); lamp.omni_range = 4.5; lamp.light_energy = 1.2; add_child(lamp); lamp.position = Vector3(0, 2.3, .6)
## its rounds bend towards you: every other leg goes to the point nearest where you are
var _leg := 0; var _last_grab := -99.0
func _step():
	if soft > 0: goto(_far()); return
	if G.level.real_play() and G.feeds.size() >= 1 and 1 not in G.feeds: # one feed gone: it goes and stands by the next
		goto(POST if _post >= 0 else Vector3(8.5, 0, -47.5)); return
	_leg += 1; ri = (ri + 1) % route.size()
	if _leg % G.d(4, 2) == 0 and not G.is_indoors(G.player.global_position):
		var b := 0
		for i in route.size(): if route[i].distance_to(G.player.global_position) < route[b].distance_to(G.player.global_position): b = i
		if b != ri: ri = b
	goto(route[ri])
## it plants itself in front of the boat feed, close enough to touch, and has to be drawn off. Left alone it does stroll away in the end.
const POST := Vector3(15.8, 0, -53.0); var _post := 0.0
func _guarding() -> bool: return G.level.real_play() and G.feeds.size() >= 1 and G.feeds.size() < 3 and 1 not in G.feeds
func _far() -> Vector3:
	var b: Vector3 = route[0]; for q in route: if _clear_of(q) > _clear_of(b): b = q
	return b
func _clear_of(q: Vector3) -> float: var a: float = q.distance_to(G.player.global_position); return minf(a, q.distance_to(DOOR)) if G.feeds.size() == 3 else a
## The third feed opens the tower, and the groan of the door brings it running, to stand between you and the way in.
## Then Marlow says run. Running is certain to be heard. Holding still, or crouching, lets it lose interest.
const DOOR := Vector3(-.6, 0, -56.0)
var soft := 0.0; var sentry_ready := false; var _patience := 0.0; var _warn := 0.0; var _snag := 0.0; var _sure := 0.0
func sentry():
	if state in ["stun", "grab"]: return
	var a: Vector3 = G.player.global_position; a.y = 0; var L := a.distance_to(DOOR); var p := a.move_toward(DOOR, clampf(L * .55, 7.5, 11.0))
	state = "sentry"; st = 9.0; sentry_ready = false; _patience = 0; _warn = 0; G.hush(self); G.sfx("listener_roar", global_position, 3, .9, 70); goto(NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, p))
## it does not take sides: a rifle is the loudest thing in the yard
func shot(g):
	if not active or state in ["stun", "grab", "sentry"]: return
	var d := global_position.distance_to(g.global_position)
	if d < (30.0 if g.global_position.z < -20.0 else 9.0): prey = g; if state != "hunt": G.sfx("listener_roar", global_position, 2, 1.0, 70)
	if prey == g: state = "hunt"; st = 0.0; fast = true; goto(g.global_position)
var prey = null
## after a rewind in the courtyard it begins as far from you as it can
func _start_far(): if is_instance_valid(G.player) and route.size(): global_position = _far() + Vector3.UP * .1; reset_physics_interpolation()
func goto(p: Vector3): tgt = p; agent.target_position = p
func hear(p: Vector3, r: float, kind: String, src):
	if state in ["stun", "grab", "lull"] or not active: return
	if state == "sentry": return   # it is watching you with its ears; the sentry state decides
	if soft > 0 and r < 8.0: return
	var g := GAIN * (1.9 if state == "scan" else 1.0) * (1.2 if state == "hunt" else 1.0)
	if G.is_indoors(p): g *= .25
	if G.easy and src == G.player: g *= maxf(.55, 1.0 - .12 * G.stats.get("cdeaths", 0))   # Easy: a little more forgiving after each death out here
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
	G.hush_radio(4.2); G._radio.stop(); G.hud.subs = [null, null]; state = "grab"; st = 2.6; var q = G.player; q.stance(false, false); q.cover = null; q.dragging = null; if q.disguised: q.lock = 0; q.toggle_disguise()
	var to: Vector3 = global_position - q.global_position; q.facing = atan2(to.x, to.z); q.model.rotation.y = q.facing; q._tk_side(); q.stage(q._tk_yaw, 2.9, 50.0, .02, .30); q.play("idle", .5, .2); G.hush(self); _sure = 0; G.stats["grabs"] = G.stats.get("grabs", 0) + 1; G.player.lock = 3; G.sfx("listener_roar", global_position, 6, 1.1, 70); G.player.hurt_t = 0
func _throw_off(P):
	G.sfx("struggle", P.global_position, -2, .8); P.shake = .45; P.pose.r_w = 0; P.pose.l_w = 0; P.model.create_tween().tween_property(P.model, "position:y", 0.0, .22).set_ease(Tween.EASE_IN)
	if P.global_position.z < -51.0 and not P.dead: # at the tower door: back out into the open water, never over the threshold
		var to: Vector3 = NavigationServer3D.map_get_closest_point(P.get_world_3d().navigation_map, Vector3(clampf(P.global_position.x, -3.0, 3.0), P.global_position.y, -50.5)); create_tween().tween_property(P, "global_position", to + Vector3.UP * .1, .4).set_ease(Tween.EASE_OUT)
	P.stage_fall(); get_tree().create_timer(1.25).timeout.connect(func(): if is_instance_valid(P): P.unstage())
func _physics_process(dt):
	G.grab_grace = maxf(0, G.grab_grace - dt); _n += 1; var P = G.player; var spd := 0.0; var face = null; ears = lerpf(ears, 0.0, dt * 3); var d := global_position.distance_to(P.global_position); st -= dt; soft = maxf(0, soft - dt)
	active = G.started and not G.ending
	match state:
		"wander":
			spd = .85; hum_t -= dt; scan_t -= dt
			if _guarding() and soft <= 0:
				if _post >= 0 and tgt != POST or _post < 0 and tgt == POST: _step()
				if global_position.distance_to(POST) < 1.3 or _post < 0: _post += dt
				if _post >= 0 and global_position.distance_to(POST) > 1.6: spd = 1.9
				if _post > G.d(38.0, 70.0): _post = -15.0; soft = 0; G.speak("listener_hum", self, "hum", 3); G.radio("m_bored", true, false, 3)
				if _post >= 0 and Vector2(global_position.x - POST.x, global_position.z - POST.z).length() < .8: spd = 0.0; face = Vector3(sin(G.time * .5) * .8, 0, 1)
			if Vector2(global_position.x - tgt.x, global_position.z - tgt.z).length() < 1.0 and spd > 0 or tgt == Vector3.ZERO: _step()
			if hum_t <= 0: hum_t = 19 if not (G.feeds.size() >= 1 and 1 not in G.feeds) else 11; G.speak("listener_hum", self, "hum", 3)
			if scan_t <= 0 and d < 34 and (G.checkpoint < 3 or G.is_indoors(P.global_position)): scan_t = 6
			elif scan_t <= 0 and d < 34: scan_t = 21; state = "scan"; st = 3.4; G.hush(self); G.sfx("listener_scan", global_position, 3, 1, 60); G.toast.emit("It is listening. Hold still.")
		"sentry":
			if Vector2(global_position.x - tgt.x, global_position.z - tgt.z).length() > .9 and not sentry_ready and st > 0: spd = 5.0
			else:
				if not sentry_ready: sentry_ready = true; G.sfx("listener_scan", global_position, 3, .9, 70); P.glance(self, 1.5)
				ears = 1.0; face = P.global_position - global_position
				var told: bool = G.said.has("lie") and G.radio_idle("lie")
				if P.moving > 4.0 and (told or _patience <= 0 and G.said.has("lie") or not G.said.has("lie")): # running, whoever told you to
					_sure = 7.0; state = "hunt"; st = 0.0; fast = true; G.sfx("listener_roar", global_position, 6, 1.1, 80); if G.said.has("lie"): G.stats["obeyed"] = true
				elif told and P.moving > 2.4: # walking gets one warning
					_patience = 0; _warn += dt
					if _warn < dt * 1.5: G.sfx("listener_roar", global_position, 1, 1.25, 70); P.shake = .15; G.toast.emit("IT HEARS YOUR STEPS\nstop, or crouch"); velocity = face.normalized() * 1.5
					if _warn > 1.7: state = "hunt"; st = 0.0; fast = false; goto(P.global_position)
				elif told:
					_patience += dt
					if _patience > 3.6: state = "wander"; soft = 16.0; scan_t = 30; hum_t = 3; goto(_far()); G.stats["refused"] = true; G.radio("m_cold", true, false, 6)
		"scan":
			ears = 1.0
			if st <= 0: state = "wander"
		"hunt":
			_sure -= dt
			if _sure > 0 and not P.dead and _n % 6 == 0: goto(P.global_position)
			if is_instance_valid(prey):
				if prey.state == "down" or not active: prey = null
				else:
					if _n % 10 == 0: goto(prey.global_position)
					if d > 1.6 and global_position.distance_to(prey.global_position) < 1.7:
						G.sfx("listener_roar", global_position, 6, 1.1, 70); prey.taken(self); G.stats.kos -= 1; G.stats["sides"] = G.stats.get("sides", 0) + 1; prey = null; state = "scan"; st = 4.0; G.toast.emit("IT DOES NOT TAKE SIDES"); if G.phase == "alert": G.phase_t = minf(G.phase_t, .5)
			if state == "hunt" and st <= 0:
				spd = 7.6 if _sure > 0 else (4.5 if fast else 2.9)   # running brings it running
				if Vector2(global_position.x - tgt.x, global_position.z - tgt.z).length() < 1.3 and _sure <= 0 and not is_instance_valid(prey) or st < -9: prey = null; state = "scan"; st = 3.6; G.sfx("listener_scan", global_position, 3, 1.1, 60)
			elif state == "hunt": face = tgt - global_position
		"lull":
			ears = -.4
			if is_instance_valid(lullaby):
				if global_position.distance_to(lullaby.global_position) > 2.6: spd = .9; if _n % 20 == 0: goto(lullaby.global_position)
				else: face = lullaby.global_position - global_position
			if st <= 0: state = "wander"; hum_t = 6
		"grab":
			# it lifts her off her feet, looks her over, and decides
			face = P.global_position - global_position; face.y = 0; var hold: Vector3 = global_position + face.normalized() * 1.05; P.global_position = P.global_position.lerp(Vector3(hold.x, P.global_position.y, hold.z), 1 - exp(-9 * dt)); P.model.position.y = lerpf(P.model.position.y, .52, 1 - exp(-5 * dt)); P.lock = maxf(P.lock, .3)
			P.facing = atan2(-face.x, -face.z); P.model.rotation.y = P.facing; var sd: Vector3 = face.normalized().cross(Vector3.UP); var nk: Vector3 = P.bone_pos("Chest"); pose.r_target = nk + sd * .20; pose.l_target = nk - sd * .20; pose.r_w = lerpf(pose.r_w, 1, dt * 8); pose.l_w = pose.r_w
			P.pose.r_target = bone_pos("LeftHand"); P.pose.l_target = bone_pos("RightHand"); P.pose.r_w = minf(1, P.pose.r_w + dt * 5); P.pose.l_w = P.pose.r_w; P.pose.grip_r = .9; P.pose.grip_l = .9; P.shake = maxf(P.shake, .10)
			if _n % 22 == 0: P.pose.jolt(Vector3(randf_range(-.14, .14), randf_range(-.2, .2), randf_range(-.16, .16))); Pad.rumble(.5, .3, .15)
			if st <= 1.0 and not P.dead:
				if P.hp > G.d(55, 70) and G.time - _last_grab > G.d(20.0, 45.0): # it lets go once: a fright, not a death
					_last_grab = G.time; state = "wander"; var post := _guarding(); var kind: bool = G.feeds.is_empty() or G.stats.get("cdeaths", 0) > 0; soft = maxf(soft, 3.5 if post and not kind else (G.d(12.0, 5.0) if kind else 5.0)); goto(POST if post and not kind else _far()); hum_t = 6; scan_t = 14; G.grab_grace = 3.5 if post and not kind else 7.0; pose.r_w = 0; pose.l_w = 0; _throw_off(P); P.hurt(G.d(55, 70), global_position); P.velocity = ((P.global_position - global_position).normalized() if P.global_position.z > -52 else Vector3(signf(P.global_position.x + .6) * .35, 0, 1).normalized()) * 9 + Vector3.UP * 3; if G.stats.get("obeyed", false): G.radio("m_ran", true, false, 7)
					P.lock = 1.3; P.play("getup", 1.7, .12, .1); G.cause = "The Listener heard you"; G.toast.emit("IT DROPPED YOU\nmove away, slowly")
				else: _throw_off(P); G.cause = "The Listener heard you"; P.hurt(500, global_position)
		"stun":
			velocity = Vector3.ZERO; lamp.light_energy = randf() * .3; eye.emission_energy_multiplier = randf()
			if st <= 0: state = "scan"; st = 3; clip = ""; pose.plant = true
			return
	if active and (state in ["wander", "scan", "hunt"] or state == "sentry" and sentry_ready) and soft < 10.0 and not P.disguised and d < 1.15 and P.hidden == null: grab()
	var want := Vector3.ZERO
	if spd > 0:
		want = agent.get_next_path_position() - global_position; want.y = 0; want = want.normalized() * spd if want.length() > .05 else Vector3.ZERO; face = want if want != Vector3.ZERO else face
	velocity = Vector3(move_toward(velocity.x, want.x, dt * 8), velocity.y - 14 * dt, move_toward(velocity.z, want.z, dt * 8)); slide(want)
	var sp := Vector2(velocity.x, velocity.z).length()
	_snag = _snag + dt if spd > 1.5 and sp < .5 else 0.0
	if _snag > .3: # caught on an edge: step up and over, along the walkable ground
		_snag = 0.0; var on := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, global_position + want.normalized() * .8); if on.distance_to(global_position) < 1.6: global_position = on + Vector3.UP * .08
	if face != null: turn_to(face, dt, 5 if state == "hunt" else 2.5)
	if sp > .15: play("run" if sp > 2.0 else "walk", clampf(sp / (2.85 if sp > 2 else 1.26) / 1.32, .35, 1.4), .4)
	else: play("idle", .5, .5)
	_acc += sp * dt
	if _acc > (1.7 if sp > 2 else 1.0): _acc = 0; G.sfx("listener_step", global_position, 3 if sp > 2 else -3, randf_range(.92, 1.05), 45); P.shake = maxf(P.shake, clampf(.22 - d * .015, 0, .2))
	pose.twist = sin(G.time * (2.6 if state == "scan" else .5)) * (.75 if state == "scan" else .22); pose.lean = .22 if state == "scan" else (sin(G.time * 1.4) * .10 if state == "lull" else 0.0)
	var e := 7.0 if state == "hunt" else (3.0 + 3 * absf(sin(G.time * 9)) if state == "scan" else (.4 if state == "lull" else 2.0)); eye.emission_energy_multiplier = e; lamp.light_energy = e * .35; lamp.position = Vector3(sin(facing) * .7, 2.25, cos(facing) * .7)
