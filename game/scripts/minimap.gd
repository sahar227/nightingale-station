extends Control
## Rotating minimap: walls, cover, crawl gaps, guards with their sight cones, the goal and the way to it.
const R := 118.0; const BOARDS := [Vector2(-4, -22.4), Vector2(-4, -25.5), Vector2(-5, -26.2), Vector2(-9.5, -28.8), Vector2(-11, -29.6), Vector2(-13.6, -34), Vector2(-14, -35.4), Vector2(-13.6, -41), Vector2(-12.8, -42.6), Vector2(-9.5, -47), Vector2(-8, -48.2), Vector2(-3.6, -51.8), Vector2(-2.4, -52.8), Vector2(-.6, -57)]
const AMB := Color(1, .62, .22); const INK := Color(.93, .92, .88); const RED := Color(1, .22, .14); const GO := Color(.35, .95, .75)
var shapes: Array = []; var pts := PackedVector2Array(); var _t := 0.0; var on := true; var P; var _x := Transform2D(); var span := 21.0
func _ready(): clip_contents = true; mouse_filter = 2; size = Vector2(R * 2, R * 2); P = G.player
## every solid box below head height becomes a footprint
func gather():
	shapes = []
	for cs in G.level.world.find_children("*", "CollisionShape3D", true, false):
		if not cs.shape is BoxShape3D: continue
		var b: Transform3D = cs.global_transform; var h: Vector3 = cs.shape.size / 2; var up := absf(b.basis.x.y) * h.x + absf(b.basis.y.y) * h.y + absf(b.basis.z.y) * h.z; var top := b.origin.y + up; var bot := b.origin.y - up
		if top < .45 or bot > 1.9: continue
		var q := PackedVector2Array()
		for s in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]: var w: Vector3 = b * (s * h); q.append(Vector2(w.x, w.z))
		if q[0].distance_to(q[1]) < .12 and q[1].distance_to(q[2]) < .12: continue
		shapes.append({"q": q, "c": Vector2(b.origin.x, b.origin.z), "r": q[0].distance_to(q[2]) / 2, "k": 3 if cs.get_parent().collision_layer == 2 else (2 if bot > .6 else (1 if top < 1.35 else 0))})
	shapes.sort_custom(func(a, b): return a.k > b.k)
func _process(dt):
	if not is_instance_valid(P) or not on: return
	if shapes.is_empty() and is_instance_valid(G.level) and G.started: gather()
	var tgt := 13.0 if G.is_indoors(P.global_position) else 21.0; span = lerpf(span, tgt, 1 - exp(-3 * dt)); _t -= dt
	if _t <= 0: _t = .4; _route()
	queue_redraw()
func _route():
	pts = PackedVector2Array(); var g = G.goal_pos(); var a: Vector3 = P.global_position
	if g == null: return
	if G.boxed(a) and G.checkpoint < 3: # storm drain: north along the channel, then east
		pts.append(Vector2(a.x, a.z)); if a.x < -26: pts.append(Vector2(-27.75, -1.75))
		pts.append(Vector2(g.x, g.z)); return
	if a.y > 4 or g.y > 4 or G.checkpoint == 1 and not G.level.grille.on and g.z < 7 and g.x > 10: # roof, or the open intake
		pts.append(Vector2(a.x, a.z)); if a.y <= 4 and a.z > 9.4: pts.clear(); for v in NavigationServer3D.map_get_path(P.get_world_3d().navigation_map, a, Vector3(14, 0, 9.4), true): pts.append(Vector2(v.x, v.z))
		pts.append(Vector2(g.x, g.z)); return
	if G.checkpoint == 3 and a.z > -22:
		for v in NavigationServer3D.map_get_path(P.get_world_3d().navigation_map, a, Vector3(-4, 0, -24.5), true): pts.append(Vector2(v.x, v.z))
		return
	if G.checkpoint == 3 and (G.feeds.size() == 3 or not G.level.real_play()) and _near(a) < 7.0:
		var p := Vector2(a.x, a.z); var bi := 0; for i in BOARDS.size(): if BOARDS[i].distance_to(p) < BOARDS[bi].distance_to(p): bi = i
		pts.append(p); for i in range(mini(bi + (1 if bi % 2 == 0 else 0), BOARDS.size() - 1), BOARDS.size()): pts.append(BOARDS[i])
		return
	if G.checkpoint == 1 and a.z > 24.0 and absf(a.x) < 14.0 and g.z < 20.0: # round the side of the sergeant's walk, not up the middle of it
		for v in NavigationServer3D.map_get_path(P.get_world_3d().navigation_map, a, SIDE, true): pts.append(Vector2(v.x, v.z))
		a = SIDE
	for v in NavigationServer3D.map_get_path(P.get_world_3d().navigation_map, a, g, true): pts.append(Vector2(v.x, v.z))
	pts.append(Vector2(g.x, g.z))
const SIDE := Vector3(-8.5, 0, 24.0)
func _near(a: Vector3) -> float:
	var b := 99.0
	for q in BOARDS: b = minf(b, q.distance_to(Vector2(a.x, a.z)))
	return b
## the next bend of the route, so indoors the marker points at the right door
func next_corner() -> Vector3:
	var me := Vector2(P.global_position.x, P.global_position.z)
	for i in range(1, pts.size()): if pts[i].distance_to(me) > 1.6: return Vector3(pts[i].x, 0, pts[i].y)
	var g = G.goal_pos(); return g if g != null else P.global_position
## sight cones stop at walls, like real sight
var fans := {}
func _physics_process(_dt):
	if not visible or not is_instance_valid(P) or Engine.get_physics_frames() % 6: return
	fans = {}; var sp: PhysicsDirectSpaceState3D = P.get_world_3d().direct_space_state
	for g in G.guards: if g.state not in ["down", "sleep", "held", "seized"] and g.global_position.distance_to(P.global_position) < span * 1.6: _fan(sp, g, g.global_position + Vector3.UP * 1.5, g.fwd(), g.view_a, g.view_r)
	for k in get_tree().get_nodes_in_group("cctv"): if k.alive and G.power: _fan(sp, k, k.global_position + Vector3.DOWN * 1.6, k.model.global_basis.z, .40, k.reach())
func _fan(sp, n, o: Vector3, f: Vector3, a: float, r: float):
	var L := []; f = Vector3(f.x, 0, f.z).normalized()
	for i in 13: var d := f.rotated(Vector3.UP, a - a * i / 6.0); var h: Dictionary = sp.intersect_ray(PhysicsRayQueryParameters3D.create(o + d * .3, o + d * r, 1)); L.append(h.position if h else o + d * r)
	fans[n] = L
func m(v: Vector3) -> Vector2: return _x * Vector2(v.x, v.z)
## a stretch of the way somebody is looking at right now: those dots turn amber
func _watched(w: Vector2) -> bool:
	for g in G.guards:
		if g.state in ["down", "sleep", "held"] or absf(g.global_position.y - P.global_position.y) > 2.5: continue
		var v := w - Vector2(g.global_position.x, g.global_position.z); if v.length() < 11.0 and (v.length() < 1.5 or Vector2(g.fwd().x, g.fwd().z).dot(v.normalized()) > .72): return true
	return false
func _draw():
	if not is_instance_valid(P): return
	var C := Vector2(R, R); var sc := R / span; var me := Vector2(P.global_position.x, P.global_position.z); _x = Transform2D(P.yaw, Vector2(sc, sc), 0, C) * Transform2D(0, -me)
	draw_rect(Rect2(Vector2.ZERO, size), Color(.02, .035, .045, .72))
	for s in shapes:
		if s.c.distance_to(me) > span * 1.45 + s.r: continue
		var q: PackedVector2Array = _x * s.q
		match s.k:
			0: draw_colored_polygon(q, Color(.42, .48, .52, .85))
			1: draw_colored_polygon(q, Color(.30, .36, .40, .55))
			2: draw_colored_polygon(q, Color(.2, .55, .5, .22)); q.append(q[0]); draw_polyline(q, Color(.35, .85, .75, .8), 1.5)
			3: draw_line((q[0] + q[3]) / 2, (q[1] + q[2]) / 2, Color(.6, .65, .7, .55), 1.5)
	if G.easy and pts.size() > 1:   # the way there
		var acc := 0.0
		for i in pts.size() - 1:
			var a := pts[i]; var L := a.distance_to(pts[i + 1])
			while acc < L: var w := a.lerp(pts[i + 1], acc / L); var hot := _watched(w); draw_circle(_x * w, 3.0 if hot else 2.0, Color(AMB, .95) if hot else Color(GO, .75)); acc += span * .062
			acc -= L
	for l in G.level.lockers: if l.pos.distance_to(P.global_position) < span * 1.4: draw_rect(Rect2(m(l.pos) - Vector2(3.5, 3.5), Vector2(7, 7)), Color(.45, .7, 1, .9), false, 1.5)
	for i in G.level.logs_at: if "log%d" % i not in G.logs and G.level.logs_at[i].distance_to(P.global_position) < span * 1.4: var q := m(G.level.logs_at[i]); draw_circle(q, 4.5, AMB, false, 2); draw_circle(q, 1.5, AMB)   # Dr. Hale's tapes
	for g in G.guards:
		var d: float = g.global_position.distance_to(P.global_position)
		if d > span * 1.4 or not G.easy and d > 15 and g.aware < .1 or absf(g.global_position.y - P.global_position.y) > 3.2 and not G.easy: continue
		var p := m(g.global_position)
		if g.state == "down": if not g.stashed: draw_line(p + Vector2(-4, -4), p + Vector2(4, 4), Color(INK, .5), 2); draw_line(p + Vector2(4, -4), p + Vector2(-4, 4), Color(INK, .5), 2)
		if g.state == "down": continue
		var col := RED if g.state == "alert" else (AMB if g.state in ["curious", "search", "wakebody"] else INK)
		if g.state not in ["sleep", "held", "seized"] and (G.easy or d < 9.0 or g.state != "patrol" or g._los): _cone(g, col)   # Normal: you see where he looks only when you see him
		draw_circle(p, 5, Color(.45, .5, .55) if g.state in ["sleep", "held"] else col)
	if is_instance_valid(G.dog): draw_circle(m(G.dog.global_position), 3.5, GO if G.dog.friend else AMB)
	for k in get_tree().get_nodes_in_group("cctv"): if k.alive and G.power: _cone(k, Color(.4, 1, .6))
	if is_instance_valid(G.listener) and G.listener.global_position.distance_to(P.global_position) < span * 1.4: var p := m(G.listener.global_position); draw_circle(p, 7, RED); draw_arc(p, 11 + fmod(G.time * 9, 9), 0, TAU, 24, Color(RED, .5), 1.5, true)
	var gp = G.goal_pos()
	if gp != null:
		var p := m(gp); var e := (p - C); var lim := R - 12; if maxf(absf(e.x), absf(e.y)) > lim: e *= lim / maxf(absf(e.x), absf(e.y))
		p = C + e; draw_colored_polygon(PackedVector2Array([p + Vector2(0, -7), p + Vector2(7, 0), p + Vector2(0, 7), p + Vector2(-7, 0)]), GO)
	var f := Vector2(P.fwd().x, P.fwd().z).rotated(P.yaw); var s := f.orthogonal(); draw_colored_polygon(PackedVector2Array([C + f * 10, C - f * 6 + s * 6, C - f * 3, C - f * 6 - s * 6]), Color.WHITE)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, .22) if G.phase == "calm" else (Color(RED, .9) if G.phase == "alert" else Color(AMB, .8)), false, 3)
func _cone(n, col: Color):
	if not fans.has(n): return
	var q := PackedVector2Array([m(n.global_position)]); for v in fans[n]: q.append(m(v))
	for i in range(1, q.size() - 1): draw_primitive(PackedVector2Array([q[0], q[i], q[i + 1]]), PackedColorArray([Color(col, .34), Color(col, .16), Color(col, .16)]), PackedVector2Array())
