extends Actor
## Station guard. The visor bar shows its state of mind: pale = calm, amber = suspicious, red = hostile.
var state := "patrol"; var voice := 1; var zone := "yard"; var route: Array = []; var ri := 0; var wait_t := 0.0; var stage := 0
var agent: NavigationAgent3D; var home := Vector3.ZERO; var home_f := 0.0; var tgt := Vector3.ZERO; var run := false; var urgent := false
var sees := 0.0; var aware := 0.0; var st := 0.0; var chat_t := 0.0; var drink_cd := 12.0; var dazed := 0.0; var stashed := false; var fire_t := 0.0; var aim_w := 0.0
var visor: StandardMaterial3D; var rifle: Node3D; var torch: SpotLight3D; var rank := ""; var search_pts: Array = []; var vend = null; var wake_t := 0.0; var body = null; var look_dir = null
var _n := 0; var _los := false; var _stuck := 0.0; var _huh_cd := 0.0; var lines_seen := {}; var view_r := 8.0; var view_a := .9; var unseen := 0.0; var witness := 0.0; var why := ""; var cover_t := 0.0; var robbed := false; var call_t := 0.0; var flank := 0.0; var track_cd := 0.0; var kick := 0.0; var captor = null; var handler := false; var whistle_t := 9.0; var _heard_run := -99.0; var first_shot := true; var _cue := 0; var mark := ""; var mark_t := -9.0

func _ready():
	setup("guard"); idle_clip = "idle2" if voice % 2 == 0 else "idle"; var hs: float = [1.0, .985, 1.03, .965][(voice + int(absf(position.x))) % 4]; model.scale = Vector3.ONE * hs; visor = surface_mat("visor"); _n = randi() % 4; chat_t = randf_range(6, 16); home = global_position; home_f = facing; model.rotation.y = facing
	agent = NavigationAgent3D.new(); agent.path_desired_distance = .5; agent.target_desired_distance = .45; agent.radius = .4; add_child(agent)
	rifle = G.level.prop("rifle"); add_child(rifle)
	torch = SpotLight3D.new(); torch.spot_range = 15; torch.spot_angle = 23; torch.light_energy = 5; torch.light_color = Color(1, .93, .8); torch.light_volumetric_fog_energy = 1.6; torch.spot_attenuation = 1.1; torch.shadow_enabled = true; torch.distance_fade_enabled = true; torch.distance_fade_begin = 35; torch.distance_fade_shadow = 22; add_child(torch)
	if G.level.lite: G.level.lite.carried(torch)
	G.guards.append(self)
	if state == "sleep": rifle.hide(); torch.hide(); col.disabled = true; play("getup", 0, 0, 0.0); visor.emission_energy_multiplier = .15

func can_task() -> bool: return state in ["patrol", "curious", "search", "drink"]
func _v(s: String) -> String: return "%s%d_%s" % ["g", voice, s]
## turns his head to somebody for a while
func face_to(n, secs: float): eye = n; eye_t = G.time + secs
func bark(s: String, force := false):
	if state == "down": return
	if not force: for x in G.speaking: if x.node == self: return
	var id := _v(s)
	if id == "g1_clear" and rank == "pier": _rep += 1; id = ["g1_clear", "g1_clear2", "g1_clear3"][(_rep - 1) % 3]
	if rank == "thirst" and s in ["thirsty", "robbed"]: id = "n_got" if s == "thirsty" else "n_done"
	if rank == "serg" and s in ["thirsty", "robbed"]: id = "s_" + s
	elif rank == "serg" and s in ["clear", "come"]: id = "s_clear" if s == "clear" else "s_order1"
	var L := G.speak(id, self)
	if id == "g1_nothing" and not G.said.has("m_rats"): get_tree().create_timer(L + .5).timeout.connect(func(): G.radio("m_rats"))
	pose.jolt(Vector3(randf_range(.02, .06), randf_range(-.06, .06), 0))

const COURT := Vector3(-4, 0, -20.4)
var _rep := 0; var _pol := 0.0; var _oi := 0.0
func _polite(dt: float) -> bool:
	if rank != "serg" or stage != 0 or G.checkpoint != 1 or "pass" in G.tapes or G.player.bot and not G.level.real or route.is_empty() or route[ri].get("act", "") != "pass" or global_position.distance_to(G.player.global_position) > 24: _pol = 0.0; return false
	G.radio("m_barrier", true, false, .5); _pol += dt; return G.radio_busy() and _pol < 4.5
## how long until he is at the door and speaking
func _eta() -> float:
	if G.checkpoint > 1 or "pass" in G.tapes or route.is_empty() or stage > 0: return 99.0
	var s: float = wait_t; var at := global_position; var i := ri if wait_t <= 0 else (ri + 1) % route.size()
	for k in route.size():
		var r: Dictionary = route[i]; s += at.distance_to(r.p) / (2.0 if G.easy else 1.3); at = r.p
		if r.get("act", "") == "pass": return s
		s += r.get("w", 0.0); i = (i + 1) % route.size()
	return 99.0
## Voss shouts at the dog handlers on his way out: the best voice in the yard to steal
func _hold_air(secs: float): if G.checkpoint == 1 and global_position.distance_to(G.player.global_position) < 26: G.hush_radio(secs)
func _order_later(secs: float):
	await get_tree().create_timer(secs).timeout
	for i in 120:   # not under Marlow, but in the first pause he leaves
		if not is_inside_tree() or G.checkpoint != 1 or state == "down" or "pass" not in G.tapes or G.tape_audio.get("come", "") == "s_order1": return
		if state == "patrol" and not G._radio.playing and G.time > G._lesson and global_position.distance_to(G.player.global_position) < 24: _order(); return
		await get_tree().create_timer(.2).timeout
func _order(): _hold_air(3.2); bark("come", true); pose.jolt(Vector3(.06, .3, 0))
var ordered := false; var board := false; var post := false   # board: answering the switchboard; post: one of the two at the way out
func goto(p: Vector3, r := false):
	if G.easy and p.z < -21.6 and global_position.z > -22.0 and state != "patrol":
		p = COURT + Vector3(randf_range(-1.2, 1.2), 0, 0)
		if G.phase == "alert" and global_position.distance_to(COURT) < 5.0 and sees <= 0:
			G.phase_t = minf(G.phase_t, 1.2)
			if not G.said.has("nothere"): G.said["nothere"] = true; bark("nothere", true)
	tgt = p; run = r; agent.target_position = p; _stuck = 0
func at_goal(d := .7) -> bool: return Vector2(global_position.x - tgt.x, global_position.z - tgt.z).length() < d or _stuck > 2.5

func investigate(p: Vector3, urg := false):
	if not (can_task() or state == "sleep"): return
	if state == "sleep": wake()
	ordered = false
	if state != "curious": mark = "?"; mark_t = G.time
	state = "curious"; stage = 0; st = .25 if urg else .9; urgent = urg; goto(p, urg); look_dir = p - global_position; vend = null

func begin_search(p: Vector3):
	if state in ["down", "sleep"]: return
	if not is_inside_tree(): return
	state = "search"; stage = 0; aware = .4; search_pts = []
	for i in 4: var a := randf() * TAU; search_pts.append(NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, p + Vector3(cos(a), 0, sin(a)) * randf_range(2, 11)))
	goto(search_pts[0], true)

func stand_down():
	if state in ["search", "curious", "alert"]: state = "patrol"; stage = 0; aware = 0; wait_t = 0; _go_route()
func wake(): state = "patrol"; col.disabled = false; rifle.show(); torch.show(); dazed = 1.5; global_position = home + Vector3(0, 0, 0); play("getup", 2.0, .2, 2.0)

func _go_route():
	if route.size(): goto(route[ri].p)
	else: goto(home)

# ---------------------------------------------------------------- senses
func hear(p: Vector3, r: float, kind: String, src):
	if state in ["down"] or soothed > 0 and kind != "loud": return
	var d := global_position.distance_to(p); var rr := r * (.35 if state == "sleep" else 1.0)
	if G.is_indoors(p) != G.is_indoors(global_position): rr *= .4
	if kind != "loud" and d > 2.0 and not ray(global_position + Vector3.UP * 1.6, p + Vector3.UP * .5).is_empty(): rr *= .7   # walls and containers muffle
	if d > rr: return
	if src != null and src in G.guards: return
	if state == "alert": return
	if src == G.dog and is_instance_valid(G.dog) and G.dog.friend == false and kind == "bark": if not G.easy: G.alert(p, "Biscuit barked at you")
	if src != null and src == G.dog and kind == "bark": return
	if _huh_cd <= 0 and state != "search": bark("huh"); G.sfx("sting_huh", null, -12); _huh_cd = 5; pose.jolt(Vector3(-.08, 0, 0))
	# running past a guard twice is an invitation: he cuts you off instead of walking to where you were
	if src == G.player and kind == "step" and r > 8.0:
		if G.time - _heard_run < 7.0 and G.time - _heard_run > .8 and can_task():
			var v: Vector3 = G.player.velocity * 2.0; v.y = 0; aware = maxf(aware, .6); look_dir = p - global_position
			if state != "curious" or not urgent: investigate(p + v, true)
			else: goto(p + v, true)
			_heard_run = G.time; return
		if G.time - _heard_run > .8: _heard_run = G.time
	aware = maxf(aware, .4); investigate(p, state == "search")

## sent off by a voice from the switchboard: he goes at a trot, and he goes for good
func send(p: Vector3): board = true; ordered = true; urgent = true; state = "curious"; stage = 1; aware = 0; look_dir = null; goto(p, true)
func hear_tape(p: Vector3, kind: String, d: float):
	if state in ["down", "sleep"]: return
	match kind:
		"clear":
			if rank == "pier" and G.easy and G.checkpoint == 0: # he hears himself say it, and believes it
				state = "patrol"; stage = 0; aware = 0; call_t = 0; soothed = 22.0; if G.phase != "calm": G.calm_down()
				goto(global_position); wait_t = 22.0; look_dir = Vector3(.3, 0, 1); G.toast.emit("HE BELIEVES HIMSELF"); return
			if state == "alert" and call_t > 0: call_t = 0; G.toast.emit("CONTROL HEARD \"ALL CLEAR\""); begin_search(G.last_known); return
			if state in ["curious", "search"] or G.phase == "search": aware = 0; get_tree().create_timer(d).timeout.connect(func(): if G.phase == "search": G.calm_down() elif state in ["curious", "search"]: bark("nothing"); stand_down())
		"come", "snore", "chat":
			if state != "alert" and can_task():
				if kind == "come" and G.tape_audio.get("come", "") == "s_order1" and rank != "serg": urgent = true; state = "curious"; stage = 0; st = .3; aware = 0; goto(p, true); look_dir = p - global_position; ordered = true; bark("yessir", true); G.radio("m_order", true, false, 5); return
				mark = "?"; mark_t = G.time; state = "curious"; stage = 0; urgent = false; st = .6; aware = .1; goto(p); look_dir = p - global_position
		"hum": if can_task(): dazed = 2.0
		"whistle": if can_task(): look_dir = p - global_position; wait_t = maxf(wait_t, 1.5)

func _look(dt):
	_n += 1; var P = G.player; sees = 0.0
	soothed = maxf(0, soothed - dt)
	if state in ["down", "sleep"] or dazed > 0 or soothed > 0 or P.dead or G.ending or not G.started: aware = maxf(0, aware - dt); return
	var stoop: bool = clip == "search"; var eye := global_position + Vector3.UP * (.75 if stoop else 1.62) + fwd() * (.45 if stoop else .0); var c: Vector3 = P.global_position + Vector3.UP * (.34 if P.prone else .65 if P.crouch else 1.15); var v := c - eye; var d := v.length()
	if P.hidden != null or d > 34: _los = false
	elif _n % 4 == 0:
		_los = ray(eye, c).is_empty() or ray(eye, c + Vector3.UP * (.12 if P.prone else .3 if P.crouch else .5)).is_empty()
	var hard: bool = state == "alert" or G.phase == "alert"
	var ang := fwd().angle_to(Vector3(v.x, 0, v.z)); var fov: float = 1.75 if hard else G.d(.88, 1.02)
	var vis: float = P.exposure
	if not G.is_indoors(P.global_position): vis = maxf(vis, .16)
	# what the map draws: the real reach for how you stand and how lit you are, never less than the torch
	var sm: float = (.42 if P.prone else (.72 if P.crouch else 1.0)) * (.85 if P.moving < .1 else 1.0); var lo: float = G.d(3.8, 5.5); var hi: float = G.d(13.0, 27.0); var tk := (hi - lo) * .85 * sm
	view_r = maxf(lerpf(lo, hi, clampf(vis * sm, 0, 1)), (lo + tk) / (1.0 + tk / 15.0)) * (1.35 if hard else 1.0); view_a = fov
	if ang < .38 and d < 13 and torch.visible: vis = maxf(vis, .85 * (1 - d / 15.0))
	if P.prone: vis *= .42
	elif P.crouch: vis *= .72
	if P.moving < .1: vis *= .85
	if P.roofed and P.prone and d > 3.0 and (G.easy or state != "alert"): _los = false   # tucked away under something
	var rng: float = lerpf(G.d(3.8, 5.5), G.d(13.0, 27.0), clampf(vis, 0, 1)) * (1.35 if hard else 1.0)
	if ang < .62 and not P.prone: rng = maxf(rng, G.d(7.5, 9.0) * (.72 if P.crouch else 1.0))   # nobody misses a figure standing right in front of them
	if G.easy and not P.crouch and not P.prone and G.checkpoint > 0 and not post: rng = minf(rng * (1.15 + 1.1 * vis), 19.0)   # Easy forgives a crouch, not a stroll under the lamps
	view_r = maxf(view_r, rng * .95)
	if G.grace > 0 and state != "alert": aware = 0; return
	if _los and P.hidden == null and d < rng and (ang < fov or d < 1.1):
		if P.disguised and (P.seen_deploy <= 0 or rank in ["thirst", "fed"]):   # Pell will believe anything that glows
			if P.moving > .2 and not hard:
				if not lines_seen.has("moved"): lines_seen["moved"] = true; bark("moved", true); investigate(P.global_position + P.fwd() * 1.3); aware = .4
				sees = .15; aware = minf(.95, aware + dt * .25)
		else:
			sees = clampf((1.0 - d / rng) * 1.4 + .12, 0, 1) * (1.0 if ang < .6 else .6)
			var k := sees * (.55 + vis) * (1.6 if state in ["curious", "search"] else 1.0)
			if d < 3.0: k = maxf(k, G.d(1.3, 1.6))
			if G.easy and rank == "pier" and G.checkpoint == 0: k *= .45   # the first guard is a teacher
			elif rank == "pier" and G.checkpoint == 0: k *= .7
			elif rank in ["thirst", "fed"]: k *= G.d(.35, .6)   # half asleep
			var nook: bool = G.easy and G.checkpoint == 1 and "pass" not in G.tapes and P.global_position.distance_to(Vector3(6.3, 0, 12.1)) < 1.6 and G.phase == "calm"; if nook: k *= .3   # Easy: the listening place is a safe place
			aware = minf(1 if not nook and not (G.easy and rank == "pier" and G.checkpoint == 0 and not G.level.gate.open) else .7, aware + k * dt * G.d(.8 if P.moving > 4.0 and G.checkpoint > 0 else .5, 1.05))   # and never raises the alarm before you have your first tape
			if G.easy and rank == "pier" and G.checkpoint == 0 and aware >= .69 and aware < .72 and not G.level.gate.open and d < 6.0 and G.time > _oi and not G.radio_busy() and G.time - G.get_meta("pier_said", -99.0) > 4.0: # he has seen you, and he is too bored to report it
				_oi = G.time + 7.0; bark("oi", true); look_dir = P.global_position - global_position; if d < 3.2: P.velocity = v.normalized() * 6.0; P.lock = .35; P.pose.jolt(Vector3(-.25, 0, 0)); pose.jolt(Vector3(.2, 0, 0)); G.sfx("grab", P.global_position, -4); P.shake = .12
	if sees <= 0: aware = maxf(0, aware - dt * (G.d(.12, .05) if state in ["curious", "search"] else G.d(.32, .16)))
	if state == "alert":
		if sees > 0: G.last_known = P.global_position; G.phase_t = G.d(5.0, 9.0)
		return
	if aware >= 1.0 and sees > 0 and G.easy and G.time - _huh_at < 1.7 and G.phase == "calm" and G.level.real_play() or aware >= 1.0 and not G.easy and G.time - _huh_at < (1.7 if d > 5.0 else .9) and G.phase == "calm" and G.level.real_play(): aware = .97   # Easy: between "did you hear something" and "there!" there is always time to duck
	if aware >= 1.0 and sees > 0: why = "A guard saw you " + ("in the light" if P.exposure > .45 else ("up close" if d < 9 else "moving in the dark")); become_alert(true); return
	if aware > G.d(.5, .38) and sees > 0 and state in ["patrol", "drink"]:
		G.stats.seen += 1; bark("huh"); _huh_at = G.time; G.sfx("sting_huh", null, -10); _huh_cd = 5; investigate(P.global_position)
	elif aware > .38 and sees > 0 and state == "curious" and _n % 20 == 0: goto(P.global_position)
	if _n % 20 == 0 and not G.easy and track_cd <= 0 and state == "patrol" and zone == "inside": _tracks(eye)
	if _n % 15 == 0:
		for g in G.guards:
			if g != self and g.state == "held" and g.global_position.distance_to(global_position) < 14 and fwd().angle_to(g.global_position - global_position) < 1.0 and ray(eye, g.global_position + Vector3.UP * 1.3).is_empty():
				witness += .25; aware = maxf(aware, minf(witness, .95)); look_dir = g.global_position - global_position
				if witness >= 1.25: witness = 0; why = "A guard saw his friend held up"; become_alert(true); return
			if g != self and g.state == "down" and not g.stashed and g.global_position.distance_to(global_position) < 13 and fwd().angle_to(g.global_position - global_position) < 1.0 and ray(eye, g.global_position + Vector3.UP * .4).is_empty():
				if state != "wakebody" and not G.guards.any(func(o): return o.state == "wakebody"): bark("body", true); G.sfx("sting_huh", null, -6); state = "wakebody"; body = g; stage = 0; goto(g.global_position, true)

func become_alert(shout := false):
	if state in ["down"]: return
	if state != "alert": saw_in = null
	if state == "sleep": wake()
	var first := state != "alert"; state = "alert"; aware = 1; fire_t = .75; first_shot = true; vend = null; flank = 0.0
	if first: pose.jolt(Vector3(-.16, .05, 0)); mark = "!"; mark_t = G.time
	if G.phase == "alert": fire_t = .5; return
	# he has to get the word out first: a chance to stop him
	if shout and call_t <= 0:
		bark("alert", true); call_t = 4.5 if G.easy and rank == "pier" else G.d(3.2, 1.7); unseen = 0.0; if why != "": G.cause = why
		G.last_known = G.player.global_position; G.sfx("spotted", null, 0); G.reflex(self, G.d(1.7, 1.0))

# ---------------------------------------------------------------- brain
func _physics_process(dt):
	if state == "down":
		_limp(dt); _nap(dt); return
	if state == "sleep":
		if G.speaking.all(func(s): return s.node != self): st -= dt; if st <= 0: st = 1.6; G.speak("snore", self, "snore", -4)
		return
	if state == "held": _held(dt); return
	if state == "seized":
		velocity = Vector3(0, velocity.y - 14 * dt, 0); move_and_slide(); pose.r_target = bone_pos("Neck") + fwd() * .16 - Vector3.UP * .05; pose.l_target = pose.r_target + Vector3.UP * .04; play("look", 1.7, .2); return
	track_cd -= dt; kick = move_toward(kick, 0, dt * 7)
	dazed = maxf(0, dazed - dt); _huh_cd -= dt; drink_cd -= dt; _look(dt)
	if G.phase == "alert" and state in ["patrol", "curious", "search", "drink", "wakebody"] and global_position.distance_to(G.last_known) < G.d(18, 45) and (G.is_indoors(G.last_known) == G.is_indoors(global_position) or global_position.distance_to(G.last_known) < 14): become_alert()
	var want := Vector3.ZERO; var face = null; var spd := 0.0; var aim := false
	if dazed > 0: pass
	else:
		match state:
			"patrol":
				if rank == "serg" and _n % 10 == 0 and G.checkpoint == 1: G.voss_eta = _eta(); G.voss_t = G.time
				if rank == "serg" and _n % 30 == 0 and G.checkpoint == 1 and "pass" not in G.tapes and _cue < 3 and ri > 1 and not G.radio_busy() and G.time > G._lesson and G.player.global_position.z < 25 and not G.is_indoors(G.player.global_position): _cue += 1; ri = 0; stage = 0; wait_t = 0; look_dir = null; _go_route()
				if wait_t > 0:
					wait_t -= dt; face = look_dir
					if wait_t <= 0 and route.size(): ri = (ri + 1) % route.size(); stage = 0; look_dir = null; _go_route()
				elif at_goal():
					if rank == "serg" and ri == 2 and G.checkpoint == 1 and "pass" in G.tapes and G.tape_audio.get("come", "") != "s_order1" and global_position.distance_to(G.player.global_position) < 18 and not G.radio_busy() and G.time > G._lesson: _order()
					if _polite(dt): pass   # he straightens up at the door and lets the radio finish
					elif route.size():
						var r: Dictionary = route[ri]; look_dir = Vector3(sin(r.f), 0, cos(r.f)) if r.has("f") else null; face = look_dir
						if r.get("act", "") == "pass" and stage == 0:
							stage = 1; wait_t = G.speak("s_pass", self) + .4; _hold_air(wait_t); _order_later(wait_t + 1.6); var dd := wait_t; get_tree().create_timer(dd).timeout.connect(func(): if is_inside_tree() and state == "patrol": G.level.voice_door_open())
						else: wait_t = r.get("w", .05)
					else: wait_t = 5; look_dir = Vector3(sin(home_f), 0, cos(home_f))
				else:
					spd = 1.3 if rank != "serg" or not G.easy else 2.0
					if rank == "serg" and G.checkpoint == 1 and "pass" not in G.tapes and route.size() and route[ri].get("act", "") == "pass" and global_position.distance_to(tgt) < 13.0 and global_position.distance_to(G.player.global_position) < 26: G.hush_radio(.5)   # the air is his now
					if rank == "serg" and route.size() and route[ri].get("act", "") == "pass" and global_position.distance_to(tgt) < 7.0 and global_position.distance_to(G.player.global_position) < 19: G.radio("m_barrier", true, false, .5)
				_idle_talk(dt); _thirst()
			"curious":
				if stage == 0:
					st -= dt; face = look_dir
					if st <= 0: stage = 1
				elif stage == 1:
					spd = 3.4 if urgent else 1.55
					if at_goal(1.1) or ordered and global_position.distance_to(tgt) < 2.6:
						stage = 2; st = G.d(3.0, 4.5)
						if board: st = G.d(34.0, 17.0)
						elif ordered: st = G.d(12.0, 8.0); bark("nosarge", true)
				else:
					st -= dt; play("duck" if board and G.paged_kind == "hum" else ("search" if st > 1.2 and fmod(st, 9.0) > 4.0 else "look"), 1.2, .5)
					if st <= 0:
						if not board: bark("nothing" if not ordered else "hatethat")
						ordered = false; board = false; stand_down()
			"search":
				spd = 2.7 if stage == 0 else 1.7
				if at_goal(1.2):
					st -= dt; spd = 0; play("search" if stage % 2 == 0 else "look", 1.3, .4)   # stoops to look under things
					if st <= 0: st = 2.6; stage += 1; goto(search_pts[stage % search_pts.size()])
			"alert":
				var P = G.player; var pp: Vector3 = P.global_position; var d := global_position.distance_to(pp)
				if call_t > 0:
					call_t -= dt; face = G.last_known - global_position; unseen = 0.0 if sees > 0 else unseen + dt
					if unseen > G.d(1.0, 1.5): call_t = 0; bark("lost", true); G.toast.emit("HE LOST YOU\nno call went out"); begin_search(G.last_known)
					elif call_t <= 0 and G.easy and rank == "pier" and not G.stats.has("static"): # Easy: the storm eats the very first call
						G.stats["static"] = true; G.sfx("tape_on", global_position, 4, .5); G.toast.emit("STORM STATIC\nhis call did not get through. Hide!"); bark("lost", true); begin_search(G.last_known); soothed = 7.0
					elif call_t <= 0: G.alert(G.last_known, why)
				elif saw_in != null and P.hidden != saw_in: saw_in = null
				elif saw_in != null and not P.dead: # he watched you climb in. He is not that stupid
					G.phase_t = maxf(G.phase_t, 2.0); spd = 4.1; if _n % 15 == 0: goto(saw_in.stand, true)
					if global_position.distance_to(saw_in.stand) < 1.7 or _stuck > 1.5 and global_position.distance_to(saw_in.stand) < 3.0:
						saw_in = null; G.sfx("lever", P.global_position, 4, 1.1); G.toast.emit("HE SAW YOU CLIMB IN\nlose them first, then hide"); bark("spot", true); P.target_i = {"k": "unhide"}; P.lock = 0; P.hidden = null; P.model.show(); P.col.disabled = false; P.hurt(G.d(18.0, 34.0), global_position); P.lock = .7; P.shake = .5; fire_t = G.d(1.8, 1.0); G.last_known = P.global_position
				elif G.phase != "alert": begin_search(G.last_known)
				elif sees > 0 and d < 22:
					face = pp - global_position; aim = true; fire_t -= dt
					var others := G.guards.filter(func(o): return o.state == "alert" and o != self); var lead: bool = others.all(func(o): return o.global_position.distance_to(pp) >= d - .01)
					if not lead and d > 5: # one pins you down, the rest work round the sides
						spd = 2.6
						if _n % 25 == 0 or flank == 0.0:
							if flank == 0.0: flank = 1.0 if (get_index() % 2) else -1.0
							var side := (pp - global_position).normalized().cross(Vector3.UP) * flank; goto(NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, pp + side * 6.0 - (pp - global_position).normalized() * 2.0))
					elif d > 11: spd = 1.6; if _n % 20 == 0: goto(pp)
					elif G.level.real_play(): # the one in front does not stand still for you either
						_side_t -= dt; if _side_t <= 0: _side_t = randf_range(1.4, 2.4); var away := (global_position - pp).normalized(); goto(NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, global_position + away.cross(Vector3.UP) * (1.8 if randf() < .5 else -1.8) + away * (1.4 if d < 4.5 else -.5)))
						if Vector2(global_position.x - tgt.x, global_position.z - tgt.z).length() > .4: spd = 1.7
					if fire_t <= 0: _fire(d)
				else:
					fire_t = maxf(fire_t, .5); spd = 4.1
					if _n % 20 == 0: goto(G.last_known, true)
					if at_goal(1.5): spd = 0; play("look", 1.6, .3)
			"wakebody":
				spd = 3.6
				if at_goal(1.2): 
					spd = 0; st = st + dt if stage == 1 else 0.0; stage = 1; play("search", 1.3, .3)
					if st > 2.5: if is_instance_valid(body) and body.state == "down": body.revive(); G.phase = "search"; G.phase_t = G.d(9, 22); G.music("mus_search"); G.phase_changed.emit("search"); begin_search(global_position)
			"fix":
				spd = 2.2
				if at_goal(1.2):
					spd = 0; st -= dt; play("search", 1, .3); face = G.level.breaker_pos - global_position
					if st <= 0: G.level.set_power(true); state = "patrol"; _go_route()
			"drink": 
				if not is_instance_valid(vend.node): stand_down()
				elif stage == 0:
					spd = 1.2
					if at_goal(.5): stage = 1; st = 8.0; G.sfx("vend", vend.pos, 0); 
				else:
					face = vend.pos - global_position; st -= dt; play("drink", 1.0, .4, 1.5)
					if vend.fake and G.player.disguised: G.player.guest = self
					if st <= 0:
						if vend.fake: G.coins += 1; G.stats.fed += 1; G.sfx("coin_get", null, -6); G.toast.emit("+1 COIN   (customer unsatisfied)"); bark("robbed", true)
						G.player.guest = null; vend = null; drink_cd = 50; state = "patrol"; if rank == "thirst": rank = "fed"; ri = 1; wait_t = 0; look_dir = null; G.toast.emit("BACK TO BED\nhe looks happy")
						_go_route()
	if spd > 0 and dazed <= 0:
		var nx := agent.get_next_path_position(); want = nx - global_position; want.y = 0
		if want.length() > .05: want = want.normalized() * spd; face = want if not aim else face
		if Vector2(velocity.x, velocity.z).length() < .25:
			_stuck += dt
			if tgt != Vector3.ZERO and _stuck > .8 and _stuck - dt <= .8: agent.target_position = tgt   # no progress: ask for a fresh path before giving up
		else: _stuck = maxf(0, _stuck - dt)
	velocity = Vector3(move_toward(velocity.x, want.x, dt * 14), velocity.y - 14 * dt, move_toward(velocity.z, want.z, dt * 14)); slide(want)
	var sp := Vector2(velocity.x, velocity.z).length()
	if face != null: turn_to(face, dt, 9.0 if state == "alert" else 4.5)
	var special: bool = clip in ["search", "look", "drink", "duck"] and sp < .15 and state in ["curious", "alert", "wakebody", "fix", "drink", "search"]
	if dazed > 0: play("look", .4, .5)
	elif not special: loco(sp, false, state in ["curious", "search"])
	_acc += sp * dt
	if _acc > (1.3 if sp > 2.5 else .78): _acc = 0; G.step_sfx(surface(), global_position, -7)
	aim_w = lerpf(aim_w, 1.0 if aim else 0.0, dt * 9); _colors()
	if handler and state == "patrol" and is_instance_valid(G.dog) and not G.dog.friend:
		whistle_t -= dt
		if whistle_t <= 0: whistle_t = 17; G.speak("whistle", self, "whistle", 2); G.dog.come_to(global_position)

## Wet prints on a dry floor lead straight to you
func _tracks(eye: Vector3):
	var pr: Array = G.level.prints; var best := -1   # prints are stored in the order they were made
	for i in pr.size():
		var q: Dictionary = pr[i]; var v: Vector3 = q.pos - global_position
		if v.length() < 5.5 and fwd().angle_to(Vector3(v.x, 0, v.z)) < 1.0 and ray(eye, q.pos + Vector3.UP * .1).is_empty(): best = i
	if best < 0: return
	while best + 1 < pr.size() and pr[best + 1].pos.distance_to(pr[best].pos) < 2.5: best += 1   # follow the freshest chain to its end
	var end: Vector3 = pr[best].pos
	track_cd = 30; bark("prints", true); G.stats.seen += 1; aware = .35; look_dir = end - global_position; investigate(end); state = "curious"

# ---------------------------------------------------------------- held up
func freeze(by):
	state = "held"; captor = by; cover_t = 2.6; call_t = 0; vend = null; aware = 0; G.hush(self); bark("held", true); torch.hide(); rifle.hide(); G.sfx("step_m2", global_position, 0, .7); G.noise(global_position, 4.0, "coin", self); pose.jolt(Vector3(-.12, 0, 0)); G.toast.emit("HELD UP\nkeep him covered, then get close"); G.stats["held"] = G.stats.get("held", 0) + 1
func _held(dt):
	velocity = Vector3(0, velocity.y - 14 * dt, 0); move_and_slide(); loco(0); cover_t -= dt; _colors()
	var up := global_position + Vector3.UP * (1.86 * model.scale.y); var sd := fwd().cross(Vector3.UP); pose.r_target = up + sd * .30 + fwd() * .12; pose.l_target = up - sd * .30 + fwd() * .12; pose.grip_r = .05; pose.grip_l = .05
	if captor.global_position.distance_to(global_position) < 2.2: cover_t = maxf(cover_t, .8)
	if cover_t <= 0 or G.phase == "alert": rifle.show(); torch.show(); state = "patrol"; why = "The man you held up turned on you"; become_alert(true)
func shake_down():
	robbed = true; cover_t = 7; G.speak(_v("give"), self); var n := randi_range(1, 3); G.darts += n; G.coins += 2; G.sfx("coin_get", null, -6); G.toast.emit("+%d DARTS   +2 COINS\nrecord him while he talks" % n); pose.jolt(Vector3(.08, .1, 0))
func seize(_by): state = "seized"; G.hush(self); call_t = 0; aware = 0; sees = 0; torch.hide(); rifle.hide(); pose.jolt(Vector3(-.25, 0, 0))

func _idle_talk(dt):
	chat_t -= dt
	if rank == "pier" and G.checkpoint == 0 and "clear" not in G.tapes:   # your first voice: he reports in, again and again, until you have it
		if chat_t > 5.0: chat_t = 5.0
		if chat_t <= 0 and global_position.distance_to(G.player.global_position) < 17 and not G.radio_busy(): chat_t = 5.0; bark("clear"); G.set_meta("pier_said", G.time)
		return
	if chat_t <= 0:
		chat_t = randf_range(13, 24)
		if global_position.distance_to(G.player.global_position) < 26 and not G.radio_busy() and G.speaking.is_empty(): bark(["clear", "chat", "come"][randi() % 3] if rank != "serg" else ["clear", "come"][randi() % 2])

func _thirst():
	if rank == "thirst": # there is only one thing he wants
		if _n % 20 == 0: for v in G.level.vendors():
			if v.fake and global_position.distance_to(v.pos) < 17.0 and ray(global_position + Vector3.UP * 1.5, v.pos + v.front * .6 + Vector3.UP * 1.2).is_empty(): state = "drink"; vend = v; stage = 0; wait_t = 0; bark("thirsty", true); goto(v.pos + v.front * 1.0); return
		return
	if drink_cd > 0 or rank == "serg" and not (G.player.disguised and G.checkpoint == 1 and "pass" in G.tapes) or _n % 60 != 0: return
	for v in G.level.vendors():
		var d := global_position.distance_to(v.pos)
		if d < (14.0 if v.fake else 9.0) and randf() < (.75 if v.fake else .3) and ray(global_position + Vector3.UP * 1.5, v.pos + v.front * .6 + Vector3.UP * 1.2).is_empty():
			state = "drink"; vend = v; stage = 0; bark("thirsty"); goto(v.pos + v.front * 1.0); return

func _fire(d: float):
	kick = 1.0; pose.jolt(Vector3(-.09, randf_range(-.03, .03), 0)); fire_t = (randf_range(.32, .6) if randf() < .7 else 1.1) * G.d(1.3, 1.0); var P = G.player; var a := rifle.global_transform * Vector3(0, .04, .6); G.sfx("rifle", a, 0, randf_range(.95, 1.05), 90); if is_instance_valid(G.listener): G.listener.shot(self)
	var fl := OmniLight3D.new(); fl.light_color = Color(1, .7, .35); fl.light_energy = 6; fl.omni_range = 7; G.level.add_child(fl); fl.global_position = a; get_tree().create_timer(.05).timeout.connect(fl.queue_free)
	var c: float = clampf(1.05 - d / 24.0, .15, .85) * G.d(.7, 1.0) * (.55 if P.moving > 3.5 else 1.0) * (.6 if P.prone else .8 if P.crouch else 1.0)
	var hit: bool = randf() < c and not (G.stats.get("shots", 0) == 0 or first_shot); first_shot = false; G.stats["shots"] = 1; var e: Vector3 = P.global_position + Vector3.UP * (.3 if P.prone else .8); if not hit: e += Vector3(randf_range(-.9, .9), randf_range(-.2, .7), randf_range(-.9, .9))
	G.level.tracer(a, e, hit); if hit: P.hurt(G.d(11, 14), global_position)

func _colors():
	var c := Color(.72, .88, 1.0); var e := 3.0
	if state == "alert": c = Color(1, .05, .02); e = 7
	elif state in ["curious", "search", "wakebody"]: c = Color(1, .6, .05); e = 5
	elif aware > .05: c = c.lerp(Color(1, .6, .05), aware * 2)
	if dazed > 0: e *= .3 + .7 * absf(sin(G.time * 14))
	visor.emission = visor.emission.lerp(c, .15); visor.emission_energy_multiplier = lerpf(visor.emission_energy_multiplier, e, .15)

# ---------------------------------------------------------------- knock-outs
func dart(at: Vector3):
	if state == "down": return
	if state in ["sleep", "held"]: _doze(); return
	if at.y - global_position.y > 1.5: _doze(); return
	if dazed > 0 and _darted: _doze(); return   # the second one puts him under
	# a body hit only stuns him: his call waits, and he is yours if you are quick
	dazed = G.d(3.0, 2.2); _darted = true; pose.jolt(Vector3(.22, .25, .1)); bark("huh", true); G.toast.emit("STUNNED\ntake him down [E], or dart him again"); await get_tree().create_timer(dazed + .05).timeout
	if not is_inside_tree() or state in ["down", "seized"]: return
	_darted = false
	if can_task(): aware = maxf(aware, .5); investigate(G.player.global_position, true)
var _darted := false; var _side_t := 0.8; var _huh_at := -99.0; var nap := 0.0; var eye = null; var eye_t := 0.0; var saw_in = null; var soothed := 0.0

## a dart is a nap, not a solution: hide him, or he gets up again. A quiet arm round the neck lasts all night
func _doze(): nap = G.d(75.0, 50.0); taken(G.player); G.toast.emit("ASLEEP\nhide him, or he will wake in a minute")
func _nap(dt: float):
	if nap <= 0 or stashed or not carry.is_empty() or rag == null or G.ending: return
	nap -= dt
	if nap > 0 or rag.on: return
	nap = 0.0; _darted = false; revive(); wait_t = 0; investigate(global_position + fwd() * 1.5, false); if global_position.distance_to(G.player.global_position) < 40: G.toast.emit("THE DART WORE OFF\nhe is up again")
func taken(by):
	if state == "down": return
	if call_t > 0: G.toast.emit("RADIO CALL CUT OFF")
	call_t = 0; state = "down"; G.hush(self); aware = 0; sees = 0; pose.r_w = 0; pose.l_w = 0; torch.hide(); col.disabled = true; collision_layer = 0; rifle.hide(); visor.emission_energy_multiplier = 0
	if rag == null or not rag.on: collapse(Vector3(randf_range(-.4, .4), 0, randf_range(-.4, .4)) + (-fwd() * .5 if by == G.player else Vector3.ZERO))
	G.guard_down(self); await get_tree().create_timer(.55).timeout
	if is_inside_tree() and state == "down": G.sfx("bodyfall", rag.at("Hips"), 2, randf_range(.94, 1.06))

## the root follows the limp body until it settles, then it is baked to a still pose
func _limp(dt):
	velocity = Vector3.ZERO
	if not carry.is_empty() and G.player.dragging != self: drop_body()
	if rag == null or stashed and not sunk or not rag.on: return
	var hb: Basis = rag.bones["Hips"].global_basis.orthonormalized().inverse()
	for k in 4: var sd: String = ["Left", "Right"][k % 2]; _skirt(k, hb * (rag.at(sd + "Leg") - rag.at(sd + "UpLeg")), .9)
	var done: bool = rag.settle(dt); var h := rag.at("Hips"); global_position = Vector3(h.x, h.y - .15, h.z)
	if tossed and h.y < -.8 and not sunk: for b in rag.bones.values(): b.collision_mask = 0   # clear of the quay: nothing to snag on
	if h.y < -2.1 and not sunk:
		sunk = true; stashed = tossed; G.level.splash(Vector3(h.x, -2.2, h.z)); G.sfx("splash", Vector3(h.x, -1.5, h.z), 4); G.noise(Vector3(h.x, 0, h.z), 9.0, "splash", G.player); for b in rag.bones.values(): b.linear_velocity *= .35; b.linear_damp = 3.5; b.gravity_scale = .32
		if tossed: G.toast.emit("GONE\nthe sea keeps him")
	if h.y < -4: rag.end(); stashed = true; model.hide(); return
	if done and G.player.dragging != self: rag.bake(self, model)
## swing one coat panel along a thigh direction given in hip space
func _skirt(k: int, th: Vector3, w: float): skel.set_bone_pose_rotation(skel.find_bone(["CoatFL", "CoatFR", "CoatBL", "CoatBR"][k]), Quaternion(Vector3.RIGHT, -clampf(atan2(th.z, -th.y), -.6, 1.5) * w))
var tossed := false; var sunk := false
func toss(out: Vector3):
	tossed = true; drop_body(); for n in rag.bones: rag.bones[n].linear_velocity = out * 2.9 + Vector3.UP * (2.3 if n in ["Chest", "Head", "Spine", "Hips"] else 1.7); rag.bones[n].angular_velocity = Vector3.UP.cross(out) * 1.2
## While carried the body is posed, not simulated: he lies back against the hands with his heels trailing. Physics takes over again when he is let go.
var carry := {}
func grab_body():
	if rag == null: return
	if rag.on: rag.bake(self, model)
	var rot := []; for b in skel.get_bone_count(): rot.append(skel.get_bone_pose_rotation(b))
	carry = {"t": 0.0, "rot": rot, "hip": skel.global_transform * skel.get_bone_global_pose(0)}
	pose.active = false; ap.active = true; ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL; ap.play("dragged", 0); ap.speed_scale = 1; clip = "dragged"
func _uncarry(): carry = {}; ap.stop(true); ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE; clip = ""
func drop_body():
	if carry.is_empty(): return
	_uncarry(); rag.begin()
## grip: point on the ground under his shoulders. heading: way his feet point. w: 0 lying where he fell .. 1 in the hands
func haul(grip: Vector3, heading: float, phase: float, w: float):
	if carry.is_empty(): return
	facing = heading; model.rotation.y = heading; global_position = grip + fwd() * .29; ap.seek(phase * ap.current_animation_length, true)
	for k in 4:   # skirts lie along the thighs, front over, back under
		_skirt(k, skel.get_bone_pose_rotation(skel.find_bone(["LeftUpLeg", "RightUpLeg"][k % 2])) * Vector3.DOWN, .95 if k < 2 else .80)
	if w >= 1.0: return
	w = smoothstep(0.0, 1.0, w)
	var h0: Transform3D = skel.global_transform.affine_inverse() * carry.hip; var q := h0.basis.get_rotation_quaternion().slerp(skel.get_bone_pose_rotation(0), w); var p := h0.origin.lerp(skel.get_bone_pose_position(0), w)
	for b in range(1, skel.get_bone_count()): skel.set_bone_pose_rotation(b, carry.rot[b].slerp(skel.get_bone_pose_rotation(b), w))
	skel.set_bone_pose_position(0, p); skel.set_bone_pose_rotation(0, q)
func stash(_p: Vector3):
	stashed = true; if not carry.is_empty(): _uncarry()
	if rag != null: rag.end(); ap.active = false; pose.active = false
	model.hide(); collision_layer = 0; col.disabled = true
func revive():
	if stashed: return
	if not carry.is_empty(): _uncarry()
	var h: Vector3 = rag.at("Hips"); rag.end(); global_position = Vector3(h.x, h.y - .1, h.z); col.disabled = false; state = "patrol"; collision_layer = 4; rifle.show(); torch.show(); dazed = 2.5; robbed = false; play("getup", 1.8, .0, 1.0)

func _process(dt):
	if state in ["down", "sleep"]: return
	if state in ["held", "seized"]: pose.r_w = lerpf(pose.r_w, 1.0, dt * 9); pose.l_w = pose.r_w; pose.look_w = lerpf(pose.look_w, 0, dt * 5); return
	pose.grip_r = .75; pose.grip_l = .7
	var ch := model.global_transform.affine_inverse() * bone_pos("Chest"); var low := Transform3D(Basis.looking_at(-Vector3(.62, -.62, .42).normalized()), Vector3(-.10, ch.y + .02, .30 + ch.z)); var hi := Transform3D(Basis.looking_at(-Vector3(0, 0, 1)), Vector3(-.11, ch.y + .20, .24 + ch.z))
	var drinking := state == "drink" and stage == 1
	rifle.transform = Transform3D(Basis(Vector3.UP, model.rotation.y)) * low.interpolate_with(hi, aim_w).translated(Vector3(0, .02, -.055) * kick)
	rifle.visible = not drinking
	var gt := rifle.global_transform; pose.r_target = gt * Vector3(0, -.06, -.02); pose.l_target = gt * Vector3(0, -.01, .27); var w := 0.0 if drinking else 1.0; if call_t > 0: pose.l_target = bone_pos("Chest") + fwd() * .22 + Vector3.UP * .16 + fwd().cross(Vector3.UP) * .10; pose.lean = -.03
	pose.r_w = lerpf(pose.r_w, w, dt * 7); pose.l_w = pose.r_w
	var b := Basis(Vector3.UP, model.rotation.y); torch.transform = Transform3D(b * Basis.looking_at(Vector3(sin(G.time * .7 + voice) * .12, -.17, 1)), b * Vector3(.1, 1.36, .26))
	if sees > 0 or state == "alert": pose.look = G.player.global_position + Vector3.UP * 1.2; pose.look_w = lerpf(pose.look_w, .8, dt * 6)
	elif G.time < eye_t and is_instance_valid(eye) and state in ["curious", "patrol"]: pose.look = eye.bone_pos("Head"); pose.look_w = lerpf(pose.look_w, 1.0, dt * 11)
	elif look_dir != null and state in ["curious", "patrol"]: pose.look = global_position + look_dir.normalized() * 6 + Vector3.UP * 1.4; pose.look_w = lerpf(pose.look_w, .7, dt * 4)
	elif state == "patrol" and velocity.length() > .3: pose.look = global_position + Vector3.UP * 1.5 + fwd().rotated(Vector3.UP, sin(G.time * .55 + voice * 2.1) * .75) * 6; pose.look_w = lerpf(pose.look_w, .6, dt * 2)   # scans as he walks
	else: pose.look_w = lerpf(pose.look_w, 0, dt * 4)
