class_name Pad
## Gamepad reading and button names. Keyboard and pad work at the same time; prompts follow whichever was used last.
static var using := false
const NAMES := {"E": "X", "X": "HOLD B", "C": "B", "SPACE": "A", "V": "Y", "Q": "LB", "R": "RB", "F": "D-PAD UP", "G": "D-PAD DOWN", "B": "D-PAD DOWN", "ESC": "START", "H": "BACK", "M": "BACK", "ENTER": "A", "4": "D-PAD", "2": "D-PAD", "1": "D-PAD", "TAB": "R STICK CLICK", "RMB": "LT", "LMB": "RT", "SHIFT": "L STICK CLICK", "WASD": "L STICK"}
## keys the player may move: [default key, what it does]
const BINDS := [[KEY_W, "Forward"], [KEY_S, "Back"], [KEY_A, "Left"], [KEY_D, "Right"], [KEY_SHIFT, "Run"], [KEY_ALT, "Walk quietly"], [KEY_C, "Crouch"], [KEY_X, "Crawl"], [KEY_SPACE, "Climb, jump"], [KEY_E, "Interact"], [KEY_R, "Record"], [KEY_V, "Play tape"], [KEY_Q, "Next tape / wheel"], [KEY_F, "Whistle"], [KEY_G, "Call Parrot"], [KEY_B, "Send Biscuit"], [KEY_TAB, "Swap shoulder"]]
static var keys := {}   # default key -> the key it was moved to
static func held(k: int) -> bool: return Input.is_physical_key_pressed(keys.get(k, k))
## which action a pressed key stands for, given as that action's default key
static func act(code: int) -> int:
	for k in keys: if keys[k] == code: return k
	return 0 if keys.has(code) else code
static func bind(k: int, to: int) -> bool:
	if to in [KEY_ESCAPE, KEY_1, KEY_2, KEY_3, KEY_4, KEY_H, KEY_M, KEY_ENTER]: return false
	var was: int = keys.get(k, k)
	for b in BINDS: if b[0] != k and keys.get(b[0], b[0]) == to: keys[b[0]] = was   # taken: the two swap
	keys[k] = to
	for b in BINDS: if keys.get(b[0], 0) == b[0]: keys.erase(b[0])
	return true
static func kname(k: int) -> String: return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(k) if DisplayServer.get_name() != "headless" and not OS.has_feature("web") else k).to_upper()
static func stick(a: int, b: int, dead := .18) -> Vector2:
	var v := Vector2(Input.get_joy_axis(0, a), Input.get_joy_axis(0, b)); var l := v.length()
	return Vector2.ZERO if l < dead else v / l * minf((l - dead) / (.95 - dead), 1.0)
static func down(b: int) -> bool: return Input.is_joy_button_pressed(0, b)
static func trig(a: int) -> bool: return Input.get_joy_axis(0, a) > .4
static func watch(e: InputEvent):
	if e is InputEventJoypadButton or e is InputEventJoypadMotion and absf(e.axis_value) > .4: using = true
	elif e is InputEventKey or e is InputEventMouseButton or e is InputEventMouseMotion and e.relative.length() > 3: using = false
## "[E]  Hide" -> "[X]  Hide" on a pad, or the key it was moved to. One pass, one lookup per bracket; "[~X]" is already a pad name.
static func text(s: String) -> String:
	if s.find("[") < 0: return s
	var o := ""; var i := 0
	while i < s.length():
		var a := s.find("[", i); var b := s.find("]", a) if a >= 0 else -1
		if b < 0: o += s.substr(i); break
		var t := s.substr(a + 1, b - a - 1); var h := t.to_upper().begins_with("HOLD ") and t.length() > 5; var n := t.substr(5) if h else t
		if t.begins_with("~"): n = t.substr(1)
		elif using: n = NAMES.get(n, n)
		elif not keys.is_empty(): for q in BINDS: if keys.has(q[0]) and OS.get_keycode_string(q[0]).to_upper() == n: n = kname(keys[q[0]]); break
		o += s.substr(i, a - i) + "[" + ("HOLD " if h and not n.begins_with("HOLD") else "") + n + "]"; i = b + 1
	return o
static func rumble(a: float, b: float, t: float): if using: Input.start_joy_vibration(0, a, b, t)
