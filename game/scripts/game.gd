extends Node
## Global state: sound propagation, voices/recording, alert phase, checkpoints, stats.
signal phase_changed(p)
signal subtitle(who, text, dur)
signal toast(text)

const WHO := {"marlow": "MARLOW", "hq": "CONTROL", "pa": "STATION P.A.", "choir": "CHOIR", "serg": "SGT. VOSS", "doc": "DR. HALE (TAPE)", "g1": "GUARD", "g2": "GUARD", "g3": "GUARD", "g4": "GUARD"}
const TAPE_NAMES := {"clear": "\"ALL CLEAR\"", "pass": "VOSS'S PASSPHRASE", "come": "\"COME HERE\"", "whistle": "BISCUIT'S WHISTLE", "chat": "GUARD GOSSIP", "snore": "SNORING", "hum": "THE LISTENER'S LULLABY"}
const TAPE_HELP := {"clear": "cancels searches, answers radio checks", "pass": "opens the voice-locked door", "come": "calls guards over, no suspicion", "whistle": "Biscuit obeys whoever plays it", "chat": "mild distraction", "snore": "guards come to wake a colleague", "hum": "soothes the thing in the water"}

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
var darts := 8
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
		0: return Vector3(0, 0, 44)
		1:
			if not power or not level.voice_door.locked: return Vector3(0, 0, 6)
			if not level.grille.on: return Vector3(14, 0, 6)
			if "pass" not in tapes and not serg_up(): return Vector3(14, 0, 9)   # nobody left to record: use the intake
			return Vector3(0, 0, 9.8) if "pass" in tapes and door_clear() else Vector3(8.6, 0, 11.4)
		2: return Vector3(-4, 0, -23.5)
		3: return Vector3(-.6, 0, -57)
		4: return Vector3(0, 0, -63)
	return null
var coins := 6
var logs: Array = []
var said := {}
var dog_friend := false
var stats := {"time": 0.0, "alerts": 0, "kos": 0, "vending": 0.0, "fed": 0, "rewinds": 0, "coins": 0, "seen": 0}
var sens := 0.0025
var quality := 1

var _radio_q: Array = []
var _radio: AudioStreamPlayer
var _music := {}
var _mus_now := ""
var _streams := {}
var time := 0.0

func _ready():
	if "--dev" in OS.get_cmdline_user_args(): easy = "easy" in OS.get_cmdline_user_args()
	process_mode = Node.PROCESS_MODE_ALWAYS
	lines = JSON.parse_string(FileAccess.get_file_as_string("res://audio/vo/lines.json"))
	_radio = AudioStreamPlayer.new(); _radio.bus = "Voice"; add_child(_radio)
	for m in ["mus_calm", "mus_search", "mus_alert", "choir_low", "choir_full"]:
		var p := AudioStreamPlayer.new(); p.bus = "Music"; p.stream = stream(m, true); p.volume_db = -60; add_child(p); _music[m] = p

func new_game():
	checkpoint = 0; tapes = []; tape_audio = {}; tape_i = 0; darts = 8; coins = 6; tips = {}; safe_pos = null; logs = []; said = {}; dog_friend = false
	stats = {"time": 0.0, "alerts": 0, "kos": 0, "vending": 0.0, "fed": 0, "rewinds": 0, "coins": 0, "seen": 0}

func reset_world():
	guards = []; lights = []; speaking = []; phase = "calm"; phase_t = 0; power = true; radio_check = null; listener = null; dog = null
	_radio_q = []
	if _radio: _radio.stop()
	ending = false; Engine.time_scale = 1.0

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
	node.add_child(p); p.position.y = 1.6; p.play(); p.finished.connect(p.queue_free)
	var kind: String = kind_override; var d := s.get_length()
	if lines.has(id):
		if kind == "": kind = lines[id].k
		if is_instance_valid(player) and node.global_position.distance_to(player.global_position) < 24: subtitle.emit(WHO.get(lines[id].s, ""), lines[id].t, d)
	speaking.append({"id": id, "kind": kind, "node": node, "t0": time, "end": time + d, "player": p})
	return d

func hush(node: Node):
	for s in speaking.duplicate():
		if s.node == node:
			if is_instance_valid(s.player): s.player.queue_free()
			speaking.erase(s)

func radio(id: String, once := true, urgent := false):
	if once and said.has(id): return
	said[id] = true
	if urgent: _radio_q.clear(); _radio.stop()
	_radio_q.append(id)

func radio_busy() -> bool: return _radio.playing or not _radio_q.is_empty()

func music(n: String):
	_mus_now = n
	if n != "" and not _music[n].playing: _music[n].play()

func _process(dt):
	time += dt; grace = maxf(0, grace - dt)
	for m in _music:
		var p: AudioStreamPlayer = _music[m]; var base: float = {"mus_calm": -11.0, "mus_search": -9.0, "mus_alert": -7.0, "choir_low": -6.0, "choir_full": -1.0}[m]
		p.volume_db = move_toward(p.volume_db, base if m == _mus_now else -60.0, dt * (34.0 if m == _mus_now else 16.0))
		if p.playing and p.volume_db <= -59 and m != _mus_now: p.stop()
	if get_tree().paused: return
	if not _radio.playing and not _radio_q.is_empty():
		var id: String = _radio_q.pop_front(); _radio.stream = stream(id); _radio.play(); subtitle.emit(WHO.get(lines[id].s, ""), lines[id].t, lines[id].d + .3)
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
	phase = "calm"; music("mus_calm"); radio("hq_calm", false); radio("m_calm"); phase_changed.emit(phase)
	for g in guards: g.stand_down()

# ---------------------------------------------------------------- noise
func thunder_masking() -> bool: return is_instance_valid(weather) and weather.masking

func noise(pos: Vector3, radius: float, kind := "step", src: Node = null):
	if ending: return
	var r: float = radius * (d(.6, 1.0) if src != null and src == player and kind != "coin" and radius < 8.0 else 1.0)
	if kind != "loud":
		if thunder_masking() and not is_indoors(pos): r *= .12
		elif is_instance_valid(level) and power and pos.distance_to(level.generator_pos) < 7.5: r *= .12
	if is_instance_valid(player) and src == player: player.last_noise = maxf(player.last_noise, r)
	for g in guards: if is_instance_valid(g) and g != src: g.hear(pos, r, kind, src)
	if is_instance_valid(listener) and src != listener: listener.hear(pos, r, kind, src)
	if is_instance_valid(dog) and src != dog: dog.hear(pos, r, kind, src)

func is_indoors(p: Vector3) -> bool: return is_instance_valid(level) and level.indoors(p)

# ---------------------------------------------------------------- tapes
func add_tape(kind: String, id: String):
	tape_audio[kind] = id
	if kind in tapes: toast.emit("Re-recorded  " + TAPE_NAMES[kind]); return
	tapes.append(kind); tape_i = tapes.size() - 1; sfx("ui_ok", null, -4)
	toast.emit("NEW TAPE:  %s\n%s" % [TAPE_NAMES[kind], TAPE_HELP[kind]])

func cur_tape() -> String: return tapes[tape_i % tapes.size()] if tapes.size() else ""

## Plays a stolen sound at a point in the world.
func play_tape(kind: String, node: Node3D, src: Node):
	var id: String = tape_audio[kind]; sfx("tape_on", node.global_position, 2)
	var p := AudioStreamPlayer3D.new(); p.stream = stream(id); p.bus = "World"; p.unit_size = 8; p.max_distance = 45; p.volume_db = 4; node.add_child(p); p.play(); p.finished.connect(p.queue_free)
	var pos := node.global_position
	if lines.has(id): subtitle.emit("PARROT", lines[id].t, lines[id].d)
	var d: float = p.stream.get_length()
	if kind == "clear" and radio_check != null: _radio_answered()
	if is_instance_valid(listener): listener.hear_tape(pos, kind, d, node)
	if is_instance_valid(dog): dog.hear_tape(pos, kind, src)
	for g in guards: if g.global_position.distance_to(pos) < 20.0: g.hear_tape(pos, kind, d)
	if kind == "pass" and is_instance_valid(level): level.voice_door_hear(pos, d)

# ---------------------------------------------------------------- the radio check-in
func guard_down(g):
	stats.kos += 1
	if not easy and radio_check == null and phase == "calm": radio_check = {"guard": g, "t": 20.0, "asked": false}

func _radio_check(dt):
	if radio_check == null: return
	if phase != "calm" or not is_instance_valid(radio_check.guard) or radio_check.guard.state != "down": radio_check = null; return
	radio_check.t -= dt
	if radio_check.t <= 0 and not radio_check.asked:
		radio_check.asked = true; radio_check.t = 15.0; radio("hq_check", false, true); radio("m_radio")
	elif radio_check.asked and radio_check.t <= 0:
		radio("hq_bad", false, true); var p: Vector3 = radio_check.guard.global_position; radio_check = null
		var l := guards.filter(func(g): return g.can_task() and g.zone != "inside" or g.can_task() and is_indoors(p)); l.sort_custom(func(a, b): return a.global_position.distance_to(p) < b.global_position.distance_to(p))
		for i in mini(2, l.size()): l[i].investigate(p, true)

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
	if stats.alerts == 0 and stats.kos == 0: return "NIGHTINGALE"
	if stats.alerts == 0: return "LYREBIRD"
	if tapes.size() >= 7: return "MOCKINGBIRD"
	if stats.kos >= 6: return "SHRIKE"
	if stats.time < 420: return "SWIFT"
	if stats.alerts >= 5: return "FOGHORN"
	return "STARLING"
