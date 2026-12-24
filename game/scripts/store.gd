class_name Store
## Settings, progress and records, kept between visits (in the browser: its own storage).
const PATH := "user://nightingale.cfg"
const FEATS := [["ghost", "GHOST", "Finish without raising an alarm"], ["clean", "CLEAN HANDS", "Finish without taking anyone down"], ["voices", "FULL REEL", "Steal all 7 voices"], ["hale", "THE HALE TAPES", "Find all 3 of Dr. Hale's tapes"], ["biscuit", "GOOD BOY", "Bring Biscuit home"], ["swift", "BEFORE THE NEXT STORM", "Finish in under 4 minutes"], ["vend", "MAN OF THE PEOPLE", "Serve 3 thirsty guards"], ["ends", "BOTH SIDES OF THE TAPE", "See both endings"]]
const WAYS := {"voice": "The sergeant's voice", "dark": "In the blackout", "roof": "Through the skylight", "drain": "Up the storm drain", "intake": "Through the air intake"}
static var on := true
static func _cfg() -> ConfigFile: var c := ConfigFile.new(); c.load(PATH); return c
static func load_settings():
	if not on: return
	var c := _cfg()
	for k in ["easy", "quality", "sens", "invert", "vol", "vol_music", "shake_on"]: G.set(k, c.get_value("set", k, G.get(k)))
	Pad.keys = c.get_value("set", "keys", {})
	volumes()
static func save_settings():
	if not on: return
	var c := _cfg()
	for k in ["easy", "quality", "sens", "invert", "vol", "vol_music", "shake_on"]: c.set_value("set", k, G.get(k))
	c.set_value("set", "keys", Pad.keys)
	c.save(PATH)
static func volumes():
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(G.vol, .0001))); AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(G.vol_music, .0001)))
const RUN := ["checkpoint", "tapes", "tape_audio", "tape_i", "darts", "coins", "logs", "dog_friend", "feeds", "chatted", "paged", "stats", "said", "tips"]
static func save_run():
	if not on: return
	var c := _cfg(); var d := {}
	for k in RUN: d[k] = G.get(k)
	c.set_value("run", "d", d.duplicate(true)); c.save(PATH)
static func has_run() -> bool: return on and _cfg().get_value("run", "d", {}).get("checkpoint", 0) > 0
static func run_at() -> int: return _cfg().get_value("run", "d", {}).get("checkpoint", 0)
static func load_run():
	var d: Dictionary = _cfg().get_value("run", "d", {})
	for k in d: G.set(k, d[k])
static func drop_run():
	if not on: return
	var c := _cfg(); if c.has_section("run"): c.erase_section("run")
	c.save(PATH)
## Called once at the end. Returns what is new: {"feats": [ids], "best": bool, "way": bool, "all": {...}}
static func finish() -> Dictionary:
	var c := _cfg(); var s: Dictionary = G.stats; var got: Dictionary = c.get_value("rec", "feats", {}); var ways: Dictionary = c.get_value("rec", "ways", {}); var ends: Dictionary = c.get_value("rec", "ends", {}); var fresh := []
	ends[int(s.get("ending", 0))] = true; var ranks: Dictionary = c.get_value("rec", "ranks", {}); ranks[G.rank()] = true; c.set_value("rec", "ranks", ranks)
	var hit := {"ghost": s.alerts == 0, "clean": s.kos == 0, "voices": G.tapes.size() >= 7, "hale": G.logs.size() >= 3, "biscuit": G.dog_friend, "swift": s.time < 240, "vend": s.fed >= 3, "ends": ends.size() >= 2}
	for f in FEATS: if hit[f[0]] and not got.has(f[0]): got[f[0]] = true; fresh.append(f[0])
	var w: String = s.get("way", ""); var nw := w != "" and not ways.has(w)
	if w != "": ways[w] = true
	var bk := "best_easy" if G.easy else "best_normal"; var best: float = c.get_value("rec", bk, 0.0); var nb: bool = best <= 0 or s.time < best
	if nb: best = s.time
	c.set_value("rec", "feats", got); c.set_value("rec", "ways", ways); c.set_value("rec", "ends", ends); c.set_value("rec", bk, best); if c.has_section("run"): c.erase_section("run")
	if on: c.save(PATH)
	return {"ranks": ranks, "ends": ends, "feats": fresh, "got": got, "ways": ways, "way": nw, "new_best": nb, "best": best}
static func records() -> Dictionary: var c := _cfg(); return {"ranks": c.get_value("rec", "ranks", {}), "got": c.get_value("rec", "feats", {}), "ways": c.get_value("rec", "ways", {}), "best": c.get_value("rec", "best_easy" if G.easy else "best_normal", 0.0)}
