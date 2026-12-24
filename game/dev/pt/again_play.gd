extends "res://dev/pt/fresh5_play.gd"
## real death in the last stand-off, real reload, then the same moment again (keys only). THEN=still|run
func play():
	if not G.has_meta("p2"):
		G.set_meta("p2", true); start(); await wait(.3); P.bot = false; G.easy = true; for q in range(G.guards.size() - 1, -1, -1): pass
		G.checkpoint = 3; G.feeds = [0, 1]; G.tapes = ["clear", "pass"]; G.tape_audio = {"clear": "g1_clear", "pass": "s_pass"}; G.stats["crank"] = .97; M.begin(); mon(); await tp(Vector3(-17, .1, -44)); await tap(KEY_C); G.level.cut_feed(2)
		await until(func(): return G.said.has("lie"), 25); await wait(4); P.hp = 20; await tap(KEY_C); key(KEY_SHIFT, true); await go(Vector3(0, 0, -57), .8, 8); key(KEY_SHIFT, false); await wait(20); L("AT", "still here"); return
	M = get_tree().current_scene; P = G.player; P.bot = false; await wait(.5); L("AT", "reloaded at %s feeds=%s said lie=%s" % [P.global_position, G.feeds, G.said.has("lie")]); G.set_meta("x", 1); M.begin(); mon(); await tap(KEY_C)
	L("AT", "lie comes: %s, listener %s" % [await until(func(): return G.said.has("lie"), 20), G.listener.state]); L("AT", "refused: %s hp=%d" % [await until(func(): return G.stats.get("refused", false), 25), P.hp]); await go(Vector3(0, 0, -57), .8, 30); await go(Vector3(0, 0, -60), .8, 6); await wait(1); L("AT", "cp=%d dead=%s" % [G.checkpoint, P.dead])
	get_tree().quit()
