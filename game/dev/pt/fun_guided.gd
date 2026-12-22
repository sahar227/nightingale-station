extends "res://dev/pt/fun_lib.gd"
## odd runs sprint, even runs crouch-walk the marked route
func play():
	fast(); open("x"); var spr: bool = int(G.get_meta("run")) % 2 == 1; tag = "guided_sprint" if spr else "guided_crouch"
	P.stance(not spr, false); P.bot_sprint = spr
	if G.checkpoint == 0: await walk(Vector3(0, 0, 44))
	if G.checkpoint <= 1: await intake(); P.stance(not spr, false)
	await lead_out(spr); done(M.choir_t); await again(4)
