extends Node
## Global state: sound propagation, voices/recording, alert phase, checkpoints, stats.
signal phase_changed(p)
signal subtitle(who, text, dur)
signal toast(text)

const WHO := {"marlow": "MARLOW", "hq": "CONTROL", "pa": "STATION P.A.", "choir": "CHOIR", "wren": "WREN", "serg": "SGT. VOSS", "doc": "DR. HALE (TAPE)", "g1": "GUARD", "g2": "GUARD", "g3": "GUARD", "g4": "GUARD"}
const TAPE_NAMES := {"clear": "\"ALL CLEAR\"", "pass": "VOSS'S PASSPHRASE", "come": "\"COME HERE\"", "whistle": "BISCUIT'S WHISTLE", "chat": "GUARD GOSSIP", "snore": "SNORING", "hum": "THE LISTENER'S LULLABY"}
const TAPE_HELP := {"clear": "cancels searches, answers radio checks", "pass": "opens the voice-locked door", "come": "calls guards over, no suspicion", "whistle": "Biscuit obeys whoever plays it", "chat": "nobody likes to hear himself", "snore": "guards come to wake a colleague", "hum": "soothes the thing in the water"}

var player; var level; var hud; var weather; var listener; var dog
var guards: Array = []
var lights: Array = []        # {node, pos, range, energy, dir, cos, on, power}
var speaking: Array = []      # {id, kind, node, t0, end, stream}
var lines: Dictionary = {}
var phase := "calm"
var phase_t := 0.0
var last_known := Vector3.ZERO
var power := true
var radio_check = null        # {guard, t}
var started := false
var ending := false
# persistent through a rewind
var checkpoint := 0
var tapes: Array = []
var tape_audio := {}
var tape_i := 0
var easy := true          # EASY is the default; NORMAL keeps the original rules
var tips := {}; var safe_pos = null; var grab_grace := 0.0
var darts := 3
var cause := ""; var grace := 0.0      # why you were caught; seconds of peace after a rewind
func serg_up() -> bool: return guards.any(func(g): return g.rank == "serg" and g.state != "down")
## Easy: a camera or the dog sends one man to look. Normal: full alarm.
func tattle(at: Vector3, why: String):
	if grace > 0: return
	if not easy or phase != "calm": alert(at, why); return
	cause = why; var l := guards.filter(func(g): return g.can_task() and is_indoors(g.global_position) == is_indoors(at)); if l.is_empty(): return
	l.sort_custom(func(a, b): return a.global_position.distance_to(at) < b.global_position.distance_to(at)); toast.emit(why + "\na guard is coming to look: move"); sfx("sting_huh", null, -4); l[0].bark("huh", true); l[0].investigate(at, true)
## nobody awake near the voice lock
func door_clear() -> bool: return guards.all(func(g): return g.state in ["down", "sleep", "held"] or g.zone == "inside" or Vector2(g.global_position.x, g.global_position.z - 9).length() > 13)
func boxed(p: Vector3) -> bool: return p.y < -.6 and p.z > -21
func d(e, h): return e if easy else h
func goal_pos():
	if not is_instance_valid(level): return null
	var p: Vector3 = player.global_position
	if checkpoint in [1, 2] and boxed(p): return Vector3(-15.6, 0, -1.75)     # in the drain: the way up into the stores
	if checkpoint in [1, 2] and p.y > 4 and absf(p.x) < 18.5 and p.z < 8.5: return Vector3(-10, 4.3, -13)   # on the roof: the skylight
	match checkpoint:
		0:
			if level.gate.open or player.bot: return Vector3(0, 0, 44)
			if tapes.any(func(k): return k in ["clear", "come", "pass", "chat"]): return Vector3(0, 0, 47.6)
			for g in guards: if g.rank == "pier" and g.state != "down": return g.global_position
			return Vector3(-20, 0, 47)
		1:
			if not power or not level.voice_door.locked: return Vector3(0, 0, 6)
			if not level.grille.on: return Vector3(14, 0, 6)
			if "pass" not in tapes and not serg_up(): return Vector3(14, 0, 9)   # nobody left to record: use the intake
			return Vector3(0, 0, 9.8) if "pass" in tapes and door_clear() else Vector3(6.3, 0, 12.1)
		2: return level.BOARD + Vector3(0, 0, .5) if level.real_play() and pair_posted() and tapes.size() else Vector3(-4, 0, -23.5)
		3:
			if horn_wanted(): return level.HORN + Vector3(0, 0, .6)
			var f = level.next_feed(p)
			return f if f != null else Vector3(-.6, 0, -57)
		4: return Vector3(0, 0, -63)
	return null
## the two men in front of the way out, still at their post
## somebody half asleep is standing in the way out, waiting for a drinks machine
func thirsty_up() -> bool: return checkpoint == 2 and guards.any(func(g): return g.rank == "thirst" and g.state in ["patrol", "curious", "drink"])
func pair_posted() -> bool: return not paged and time > quiet_t and guards.any(func(g): return g.post and g.state in ["patrol", "curious", "search"] and Vector2(g.global_position.x + 4, g.global_position.z + 19.3).length() < 4.0)
## the Listener is standing on the boat feed, and you have something to play to it
func horn_wanted() -> bool: return level.real_play() and tapes.size() > 0 and feeds.size() > 0 and 1 not in feeds and feeds.size() < 3 and is_instance_valid(listener) and listener.state not in ["lull", "stun", "sentry"] and listener._post >= 0 and level.next_feed(player.global_position) == level.FEEDS[1]
var coins := 6
var logs: Array = []
var said := {}
var dog_friend := false; var feeds: Array = []; var chatted := false; var paged := false; var paged_kind := ""; var quiet_t := -1.0   # power feeds already cut; the pair in the server hall have had their talk
var stats := {"time": 0.0, "alerts": 0, "kos": 0, "vending": 0.0, "fed": 0, "rewinds": 0, "coins": 0, "seen": 0}
var sens := 0.0025
var quality := 1; var invert := false; var vol := 1.0; var vol_music := .8; var shake_on := true

var _radio_q: Array = []
var _radio: AudioStreamPlayer
var _music := {}
var _mus_now := ""
var _streams := {}
var time := 0.0

func _ready():
	if "--dev" in OS.get_cmdline_user_args(): easy = "easy" in OS.get_cmdline_user_args()
	process_mode = Node.PROCESS_MODE_ALWAYS
	Store.on = "--dev" not in OS.get_cmdline_user_args() and "--bake" not in OS.get_cmdline_user_args(); Store.load_settings()
	lines = JSON.parse_string(FileAccess.get_file_as_string("res://audio/vo/lines.json"))
	_radio = AudioStreamPlayer.new(); _radio.bus = "Voice"; add_child(_radio)
	for m in ["mus_title", "mus_calm", "mus_in", "mus_court", "mus_search", "mus_alert", "choir_low", "choir_full"]:
		var p := AudioStreamPlayer.new(); p.bus = "Music"; p.stream = stream(m, true); p.volume_db = -60; add_child(p); _music[m] = p

func new_game():
	checkpoint = 0; tapes = []; tape_audio = {}; tape_i = 0; darts = 3; coins = 6; tips = {}; safe_pos = null; logs = []; said = {}; dog_friend = false; feeds = []; chatted = false; paged = false; quiet_t = -1.0; set_meta("pier_said", -99.0)
	stats = {"time": 0.0, "alerts": 0, "kos": 0, "vending": 0.0, "fed": 0, "rewinds": 0, "coins": 0, "seen": 0}

func reset_world():
	guards = []; lights = []; speaking = []; phase = "calm"; phase_t = 0; power = true; radio_check = null; listener = null; dog = null
	_radio_q = []; hold_music = false
	if _radio: _radio.stop()
	ending = false; reflex_t = 0; _slowed = false; _stop_end = 0; _clock(); _k = 1.0; Engine.time_scale = 1.0; _reflex_cd = 0

func stream(n: String, loop := false) -> AudioStream:
	if not _streams.has(n):
		var p := "res://audio/%s/%s.ogg" % ["vo" if lines.has(n) else "sfx", n]
		if not ResourceLoader.exists(p): push_warning("no sound " + n); return null
		_streams[n] = load(p)
	var s: AudioStreamOggVorbis = _streams[n]
	if loop: s.loop = true
	return s

func sfx(n: String, pos = null, vol := 0.0, pitch := 1.0, dist := 40.0) -> Node:
	var s := stream(n)
	if s == null: return null
	var p
	if pos == null: p = AudioStreamPlayer.new()
	else:
		p = AudioStreamPlayer3D.new(); p.max_distance = dist; p.unit_size = 5.0; p.bus = "World"
	p.stream = s; p.volume_db = vol; p.pitch_scale = pitch
	(level if is_instance_valid(level) else self).add_child(p)
	if pos != null: p.global_position = pos
	p.play(); p.finished.connect(p.queue_free)
	return p

func step_sfx(surface: String, pos: Vector3, vol: float, pitch := 1.0):
	sfx("step_%s%d" % [surface, randi() % 4], pos, vol, pitch * randf_range(.94, 1.06), 28.0)

func loop3d(n: String, parent: Node3D, vol := 0.0, dist := 25.0, unit := 4.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new(); p.stream = stream(n, true); p.volume_db = vol; p.max_distance = dist; p.unit_size = unit; p.bus = "World"; p.autoplay = true
	parent.add_child(p); return p

## positional speech. The Parrot can record anything with a kind.
func speak(id: String, node: Node3D, kind_override := "", vol := 3.0) -> float:
	var s := stream(id)
	if s == null: return 0.0
	var p := AudioStreamPlayer3D.new(); p.stream = s; p.bus = "World"; p.unit_size = 7.0; p.max_distance = 38.0; p.volume_db = vol
	var far: bool = checkpoint >= 2 and id in ["s_pass", "door_ok", "door_no"]; if far: p.volume_db = vol - 12.0   # the front door is behind you: its small talk stays outside
	node.add_child(p); p.position.y = 1.6; p.play(); p.finished.connect(p.queue_free)
	var kind: String = kind_override; var d := s.get_length()
	if lines.has(id):
		if kind == "": kind = lines[id].k
		if is_instance_valid(player) and node.global_position.distance_to(player.global_position) < 24 and not far: subtitle.emit(WHO.get(lines[id].s, ""), lines[id].t, d)
	speaking.append({"id": id, "kind": kind, "node": node, "t0": time, "end": time + d, "player": p})
	return d

func hush(node: Node):
	for s in speaking.duplicate():
		if s.node == node:
			if is_instance_valid(s.player): s.player.queue_free()
			speaking.erase(s)

## a line whose moment has passed is dropped, and may come back later: it only counts as said once it plays
func radio(id: String, once := true, urgent := false, ttl := 9.0):
	if once and (said.has(id) or _radio_q.any(func(q): return q[0] == id)): return
	if urgent:
		if _radio.playing and _radio.stream != null and _radio.get_playback_position() < _radio.stream.get_length() * .5: said.erase(_cur)   # cut off early: he may say it again later
		_radio_q.clear(); _radio.stop()
	var e := [id, time + (ttl if once else 60.0)]
	if id in ["m_send", "m_barrier"]: _radio_q.push_front(e)   # these cannot wait their turn
	else: _radio_q.append(e)

var _cur := ""
## Radio silence. hush_radio() keeps Marlow quiet while something more important is being said; the storm lesson reserves the air for itself.
var voss_eta := 99.0; var voss_t := -9.0; var _air := 0.0; var _lesson := 0.0
func hush_radio(secs: float): _air = maxf(_air, time + secs)
## a line whose moment has gone leaves the queue, so that nobody waits for it
func stale(id: String) -> bool:
	if id == "m_yard" and ("pass" in tapes or not serg_up()): return true
	if id == "m_board" and is_instance_valid(level) and (stats.has("board") or not pair_posted() or paged or not chatted): return true   # nobody left to play it to
	if id == "m_crawl" and is_instance_valid(player) and not player.hint_low: return true
	return false
func may_air(id: String) -> bool:
	if id == "m_barrier": return checkpoint == 1 and "pass" not in tapes
	if id == "m_yard" and (checkpoint > 1 or is_instance_valid(player) and player.global_position.z < 29): return false
	if id == "m_dog" and checkpoint == 1 and not said.has("m_boom") and is_instance_valid(player) and player.global_position.z > 29: return false   # the storm lesson and the yard come first
	if id.begins_with("log") or id == "lie": return true   # you asked for these
	if phase == "alert" or guards.any(func(g): return g.state == "alert"): return id in ["m_order", "m_vend"]   # nobody chats while you are being shot at
	if phase == "search" and id in ["m_dog", "m_yard", "m_inside", "m_horn", "m_board", "m_prints"]: return false
	if id == "m_pell" and player.disguised: return false
	if id == "m_pell2" and not (thirsty_up() and not player.disguised): return false
	if time < _lesson: return id in ["m_flash", "m_boom"]
	return time >= _air and not (checkpoint == 1 and time - voss_t < .6 and voss_eta < 8.0)   # and the last seconds before he speaks are kept clear
func radio_idle(id: String) -> bool: return not (_radio.playing and _cur == id) and not _radio_q.any(func(q): return q[0] == id)
func radio_busy() -> bool: return _radio.playing or not _radio_q.is_empty()

const MIX := {"mus_title": -8.0, "mus_calm": -9.0, "mus_in": -10.0, "mus_court": -8.0, "mus_search": -8.0, "mus_alert": -7.0, "choir_low": -9.0, "choir_full": -3.0}
var _duck := 0.0; var sting_t := 0.0; var hold_music := false
func place_music() -> String:
	if checkpoint >= 4: return "choir_low"
	if checkpoint == 3: return "mus_court"
	return "mus_in" if is_indoors(player.global_position) and player.global_position.y > -.4 else "mus_calm"
func music(n: String):
	_mus_now = n
	if n != "" and not _music[n].playing: _music[n].play()

# ---------------------------------------------------------------- the held breath: time slows when you are spotted
# One owner of time: reflex, tape wheel and hit-stop only raise a flag, _clock() turns the flags into a speed.
var reflex_t := 0.0; var reflex_len := 1.0; var reflex_g = null; var _reflex_cd := 0.0; var _slowed := false; var _stop_end := 0; var _k := 1.0; var _base := 1.0; var _soft := false; var _tick := 0; var rdt := .016   # rdt: real seconds this frame, hitches cut short
func _clock():
	var k := 1.0; var soft := reflex_t > 0 or _slowed
	if reflex_t > 0: k = .24
	if _slowed: k = .15
	if Time.get_ticks_msec() < _stop_end: k = .05
	if k != _k:
		if _k == 1.0: _base = Engine.time_scale
		_k = k; Engine.time_scale = _base * k
	if soft != _soft: _soft = soft; _muffle(soft)
func reflex(g, secs: float):
	if reflex_t > 0 or _reflex_cd > 0 or player.bot or player.dead or phase != "calm": return
	reflex_t = secs; reflex_len = secs; reflex_g = g; _reflex_cd = 14.0; sfx("reflex", null, 0); Pad.rumble(.3, .8, .25); _clock()
func end_reflex(): reflex_t = 0; _clock()
func slow(on: bool): _slowed = on; _clock()
## a few frozen frames when something lands
func stop(secs: float):
	if player.bot or reflex_t > 0 or _slowed: return
	_stop_end = Time.get_ticks_msec() + int(secs * 1000); _clock()
## a takedown under thunder
func thunderstruck():
	stats["thunder"] = stats.get("thunder", 0) + 1; weather.flash = .9; sfx("thunder%d" % (randi() % 3), null, 0, 1.1); toast.emit("THUNDERSTRUCK\nnobody heard a thing"); player.shake = .3
func _muffle(on: bool):
	for b in ["Music", "World"]:
		var i := AudioServer.get_bus_index(b); var k := AudioServer.get_bus_effect_count(i) - 1
		if on:
			var f := AudioEffectLowPassFilter.new(); f.cutoff_hz = 620; AudioServer.add_bus_effect(i, f)
		elif k >= 0 and AudioServer.get_bus_effect(i, k) is AudioEffectLowPassFilter: AudioServer.remove_bus_effect(i, k)

func _process(dt):
	var now := Time.get_ticks_msec(); rdt = clampf((now - _tick) / 1000.0, .001, .08); _tick = now
	if not get_tree().paused:
		_reflex_cd = maxf(0, _reflex_cd - (rdt if _k < 1.0 else dt))
		if reflex_t > 0:
			reflex_t -= rdt
			if reflex_t <= 0 or not is_instance_valid(reflex_g) or reflex_g.state == "down" or not is_instance_valid(player) or player.dead: reflex_t = 0
		_clock()
	time += dt; grace = maxf(0, grace - dt)
	if started and not ending and phase == "calm" and is_instance_valid(player) and not hold_music: music(place_music())
	_duck = move_toward(_duck, 1.0 if _radio.playing or time < sting_t else 0.0, dt * (5.0 if _radio.playing or time < sting_t else 1.2))   # music steps back when somebody talks
	for m in _music:
		var p: AudioStreamPlayer = _music[m]; var base: float = MIX[m] - _duck * (10.0 if m.begins_with("choir") else 6.0)
		p.volume_db = move_toward(p.volume_db, base if m == _mus_now else -60.0, dt * (34.0 if m == _mus_now else 16.0))
		if p.playing and p.volume_db <= -59 and m != _mus_now: p.stop()
	if get_tree().paused: return
	while not _radio_q.is_empty() and time > _radio_q[0][1]: _radio_q.pop_front()
	_radio_q = _radio_q.filter(func(q): return time <= q[1] and not stale(q[0]))
	var nx := -1
	if not _radio.playing: for i in _radio_q.size(): if may_air(_radio_q[i][0]): nx = i; break
	if nx >= 0:
		var id: String = _radio_q.pop_at(nx)[0]; said[id] = true; _cur = id; _radio.stream = stream(id); _radio.play(); subtitle.emit(WHO.get(lines[id].s, ""), lines[id].t, lines[id].d + .3)
	for s in speaking.duplicate():
		if time > s.end or not is_instance_valid(s.node): speaking.erase(s)
	if not started or ending or not is_instance_valid(player): return
	stats.time += dt
	if player.disguised: stats.vending += dt
	_phase(dt); _radio_check(dt)

# ---------------------------------------------------------------- alert phase
func alert(at: Vector3, why := ""):
	if grace > 0 and phase == "calm": return
	if why != "": cause = why
	last_known = at
	if phase != "alert":
		phase = "alert"; stats.alerts += 1; sfx("sting_alert", null, -3); radio("hq_alert", false, true); radio("m_alert"); music("mus_alert"); phase_changed.emit(phase)
	phase_t = d(5.0, 9.0)

func _phase(dt):
	if phase == "alert":
		phase_t -= dt
		if phase_t <= 0:
			phase = "search"; phase_t = d(9.0, 24.0); music("mus_search"); phase_changed.emit(phase)
			var said_it := false
			for g in guards:
				if g.state == "alert":
					if not said_it: g.bark("lost"); said_it = true
					g.begin_search(last_known)
	elif phase == "search":
		phase_t -= dt
		if phase_t <= 0: calm_down()

func calm_down():
	if phase == "calm": return
	phase = "calm"; radio("hq_calm", false); radio("m_calm"); phase_changed.emit(phase)
	for g in guards: g.stand_down()

# ---------------------------------------------------------------- noise
func thunder_masking() -> bool: return is_instance_valid(weather) and weather.masking

func noise(pos: Vector3, radius: float, kind := "step", src: Node = null):
	if ending: return
	var r: float = radius * ((d(.6, 1.0) if radius < 4.6 else d(.88, 1.0)) if src != null and src == player and kind not in ["coin", "crank"] and radius < 8.0 else 1.0)
	if kind != "loud":
		if thunder_masking() and not is_indoors(pos): r *= .12
		elif is_instance_valid(level) and power and pos.distance_to(level.generator_pos) < 7.5: r *= .12
	if is_instance_valid(player) and src == player: player.last_noise = maxf(player.last_noise, r)
	if src != null and src == player and kind in ["coin", "glass", "splash"] and is_instance_valid(level): level.ring(pos, r)   # sounds you make on purpose are drawn
	for g in guards: if is_instance_valid(g) and g != src: g.hear(pos, r, kind, src)
	if is_instance_valid(listener) and src != listener: listener.hear(pos, r, kind, src)
	if is_instance_valid(dog) and src != dog: dog.hear(pos, r, kind, src)

func is_indoors(p: Vector3) -> bool: return is_instance_valid(level) and level.indoors(p)

# ---------------------------------------------------------------- tapes
func add_tape(kind: String, id: String):
	if kind == "come" and tape_audio.get("come", "") == "s_order1": toast.emit("You already have the sergeant's order"); return
	tape_audio[kind] = id
	if kind in tapes: toast.emit("Re-recorded  " + tape_name(kind)); return
	tapes.append(kind); sfx("stolen", null, 0)
	if not (id == "s_order1" and checkpoint == 1 and "pass" in tapes): tape_i = tapes.size() - 1   # the passphrase stays in the machine until the door has heard it
	toast.emit("NEW TAPE:  %s\n%s" % [tape_name(kind), TAPE_HELP[kind] if id != "s_order1" else "his men come running, wherever you play it"])

func tape_name(kind: String) -> String: return "THE SERGEANT'S ORDER" if kind == "come" and tape_audio.get("come", "") == "s_order1" else TAPE_NAMES[kind]
func cur_tape() -> String: return tapes[tape_i % tapes.size()] if tapes.size() else ""

## Plays a stolen sound at a point in the world.
func play_tape(kind: String, node: Node3D, src: Node):
	var id: String = tape_audio[kind]; sfx("tape_on", node.global_position, 2)
	var p := AudioStreamPlayer3D.new(); p.stream = stream(id); p.bus = "World"; p.unit_size = 8; p.max_distance = 45; p.volume_db = 4; node.add_child(p); p.play(); p.finished.connect(p.queue_free)
	if src == player: var pl: Dictionary = stats.get("played", {}); pl[kind] = pl.get(kind, 0) + 1; stats["played"] = pl
	var pos := node.global_position; level.ring(pos, 20.0, Color(.38, .95, .76), 1.4)
	if lines.has(id): subtitle.emit("PARROT" if src != null else "SPEAKER", lines[id].t, lines[id].d)
	var d: float = p.stream.get_length()
	if kind == "clear" and radio_check != null: _radio_answered()
	if is_instance_valid(listener): listener.hear_tape(pos, kind, d, node)
	if is_instance_valid(dog): dog.hear_tape(pos, kind, src)
	for g in guards: if g.global_position.distance_to(pos) < 20.0 and not g.board: g.hear_tape(pos, kind, d)
	if is_instance_valid(level):
		if kind == "pass": level.voice_door_hear(pos, d)
		else: level.door_wrong(pos, kind, d)
		if kind in ["clear", "come", "pass", "chat"]: level.gate_hear(pos, d)

# ---------------------------------------------------------------- the radio check-in
func guard_down(g):
	stats.kos += 1
	if g.rank == "pier" and is_instance_valid(level) and not level.gate.open: level.gate_open(); toast.emit("HIS KEY OPENS THE GATE")
	if radio_check == null and phase == "calm" and g.rank != "pier" and (not easy or not said.has("m_radio")): radio_check = {"guard": g, "t": d(9.0, 20.0), "asked": false}   # Easy: once, so you get to use the tape

func _radio_check(dt):
	if radio_check == null: return
	if phase != "calm" or not is_instance_valid(radio_check.guard) or radio_check.guard.state != "down": radio_check = null; return
	radio_check.t -= dt
	if radio_check.t <= 0 and not radio_check.asked:
		radio_check.asked = true; radio_check.t = d(30.0, 15.0); radio("hq_check", false, true); if "clear" in tapes: radio("m_radio")
	elif radio_check.asked and radio_check.t <= 0:
		radio("hq_bad", false, true); var p: Vector3 = radio_check.guard.global_position; radio_check = null
		var l := guards.filter(func(g): return g.can_task() and g.zone != "inside" or g.can_task() and is_indoors(p)); l.sort_custom(func(a, b): return a.global_position.distance_to(p) < b.global_position.distance_to(p))
		for i in mini(d(1, 2), l.size()): l[i].investigate(p, true)

func _radio_answered():
	if not radio_check.asked: return
	radio_check = null; radio("hq_ok", false, true); radio("m_radio_ok"); toast.emit("Control bought it.")

# ---------------------------------------------------------------- light
func light_at(p: Vector3, space: PhysicsDirectSpaceState3D) -> float:
	var v := .08
	if is_instance_valid(weather): v += weather.flash * d(.45, .75) * (0.15 if is_indoors(p) else 1.0)
	for l in lights:
		if not l.on or (l.power and not power): continue
		var d: Vector3 = p - l.pos; var dist := d.length()
		if dist > l.range: continue
		if l.cos > -1 and d.normalized().dot(l.dir) < l.cos: continue
		var a: float = pow(1.0 - dist / l.range, 1.2) * l.energy
		if a < .03: continue
		var q := PhysicsRayQueryParameters3D.create(l.pos, p, 1)
		if space.intersect_ray(q).is_empty(): v += a
	return clampf(v, 0, 1)

func rank() -> String:
	if stats.vending > 90: return "VENDING MACHINE"
	if stats.alerts == 0 and stats.kos == 0 and stats.rewinds == 0 and stats.get("grabs", 0) == 0 and tapes.size() >= 3: return "NIGHTINGALE"
	if stats.alerts == 0 and stats.rewinds == 0 and stats.get("played", {}).size() >= 2: return "LYREBIRD"
	if tapes.size() >= 7: return "MOCKINGBIRD"
	if stats.kos >= 6: return "SHRIKE"
	if stats.time < 300 and stats.rewinds == 0: return "SWIFT"
	if stats.alerts >= 5: return "FOGHORN"
	return "STARLING"
