extends "res://dev/pt/fresh5_play.gd"
## the whole guided route with real keys, new rooms included. MODE=hall|court|sprint|full
func m_hall():
	for k in ["m_intro1", "m_take", "m_give"]: G.said[k] = true
	var k: String = OS.get_environment("TAPE"); if k == "": k = "clear"
	G.checkpoint = 1; G.tapes = ["clear", "pass"]; G.tape_audio = {"clear": "g1_clear", "pass": "s_pass"}
	if k in ["come", "hum"]: G.tapes.append(k); G.tape_audio[k] = {"come": "s_order1", "hum": "listener_hum"}[k]
	M.begin(); mon(); await tp(Vector3(0, .1, 2)); await wait(1.5); await tap(KEY_C); await hall(k)
func hall(k: String):
	await go(G.level.BOARD + Vector3(0, 0, .4), .5, 25); L("AT", "board, prompt=" + P.prompt + " " + where()); await wait(3)
	for i in 6: if G.cur_tape() != k: await tap(KEY_Q); await wait(.25)
	L("ACT", "send " + G.cur_tape()); await tap(KEY_E); await wait(1); await until(func(): return not M._shot and not M._paging, 20); L("AT", "control back " + where())
	await pell(); await go(Vector3(-4, 0, -25), .8, 30); L("AT", "out. seen=%d alerts=%d" % [G.stats.seen, G.stats.alerts]); await wait(2)
func hall2(ks: Array):
	await go(G.level.BOARD + Vector3(0, 0, .4), .5, 25); await wait(6)
	for k in ks:
		for i in 6: if G.cur_tape() != k: await tap(KEY_Q); await wait(.25)
		L("ACT", "send " + G.cur_tape()); await tap(KEY_E); await wait(1); await until(func(): return not M._shot and not M._paging, 20)
	await wait(2); await pell(); await go(Vector3(-4, 0, -25), .8, 30); L("AT", "out. seen=%d alerts=%d" % [G.stats.seen, G.stats.alerts]); await wait(2)
## Pell in the way out: PELL=vend|wait|ignore
func pell():
	if not await until(func(): return G.thirsty_up(), 6): L("AT", "no Pell"); return
	var how := OS.get_environment("PELL"); if how == "": how = "vend"
	if how == "ignore": return
	await wait(7); L("AT", "Pell: " + where()); if how == "wait": await until(func(): return not G.thirsty_up(), 60); return
	await go(Vector3(-2.5, 0, -9), .8, 12); await tap(KEY_4); await until(func(): return not G.thirsty_up(), 40); await wait(4); if P.disguised: await tap(KEY_4); await wait(.8)
	if not P.crouch: await tap(KEY_C)
func m_court():
	G.checkpoint = 2; G.tapes = ["clear", "pass"]; G.tape_audio = {"clear": "g1_clear", "pass": "s_pass"}; G.paged = true; M.begin(); mon(); await tp(Vector3(-4, .1, -23)); await tap(KEY_C); await wait(1); await court()
func court():
	for n in 3:
		var f: Vector3 = G.level.next_feed(P.global_position)
		if n == 1 and await until(func(): return G.horn_wanted(), 8): await go(G.level.HORN + Vector3(0, 0, .8), .4, 15); L("AT", "horn, prompt=" + P.prompt); await wait(2.5); await tap(KEY_E); await wait(1.6)
		if n == 2: await go(Vector3(-13, 0, -42.6), .8, 45)
		await go(f + (Vector3(1.0, 0, 0) if n == 2 else Vector3(0, 0, 1.0)), .5, 30); await wait(.3); L("AT", "feed %d prompt=%s" % [n + 1, P.prompt])
		if n == 2: await until(func(): return G.weather.state == "thunder", 20)
		await tap(KEY_E); await until(func(): return G.feeds.size() > n, 7); L("CUT", str(G.feeds.size())); await wait(.6)
	await until(func(): return G.said.has("lie"), 14); await wait(7); await go(Vector3(0, 0, -57), .8, 25); await go(Vector3(0, 0, -60), .8, 6); await wait(1); L("AT", "cp=%d choir=%s grabs=%s" % [G.checkpoint, M.choir_t, G.stats.get("grabs", 0)])
func m_sprint():
	G.checkpoint = 1; G.tapes = ["clear"]; G.tape_audio = {"clear": "g1_clear"}; M.begin(); mon(); await tp(Vector3(3, .1, -1)); G.level.voice_door.locked = false; key(KEY_SHIFT, true); await go(Vector3(-4, 0, -21.4), .8, 12); await go(Vector3(-4, 0, -25), .8, 4); L("AT", "after a sprint: hp=%d dead=%s cp=%d phase=%s" % [P.hp, P.dead, G.checkpoint, G.phase]); key(KEY_SHIFT, false); await wait(4)
func m_full():
	await m_start(); await go(Vector3(0, 0, 3), .8, 20); if not P.crouch: await tap(KEY_C)
	await hall2(["clear", "pass"]); await court()
