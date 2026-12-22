extends "res://dev/sim.gd"
## simplest honest run: crouch-walk the shown route, no tools
func play():
	if not G.has_meta("t0"): G.set_meta("t0", 0)
	start(); P.stance(true, false); print("run from cp ", G.checkpoint, " at ", P.global_position.snapped(Vector3.ONE * .1), " deaths ", G.stats.rewinds)
	for k in 40:
		var g = G.goal_pos(); var a: int = G.checkpoint; if g == null: break
		await walk(g, .6)
		if G.checkpoint == 1 and G.level.grille.on: P.facing = PI; await step_to(Vector3(14, 0, 8.9), .2, 3); P._find_target(); P.interact(); await wait(1.4)
		if G.checkpoint == 1 and not G.level.grille.on: P.stance(false, true); await wait(.4); await step_to(Vector3(14, 0, 6.0), .3, 8); P.stance(true, false)
		print("t=", snappedf(G.stats.time, .1), " cp=", G.checkpoint, " hp=", int(P.hp), " phase=", G.phase, " alerts=", G.stats.alerts, " deaths=", G.stats.rewinds)
		if M.choir_t: print("REACHED THE END"); break
		if G.checkpoint == 4: P.bot_dir = Vector3(0, 0, -1); await wait(2)
