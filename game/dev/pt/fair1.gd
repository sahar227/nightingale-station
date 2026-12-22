extends "res://dev/sim.gd"
## time from first visible to: meter shows / "huh" / shout / alarm / first hit
const GP := Vector3(.8, .1, 12)
var g
func reset():
	P.hp = 100; P.dead = false; G.phase = "calm"; G.phase_t = 0; G.speaking.clear(); g.state = "patrol"; g.aware = 0; g.sees = 0; g.call_t = 0; g._los = false; g.dazed = 0; g.wait_t = 0; g.stage = 0; g.search_pts = []; g.vend = null; g.drink_cd = 999; g.fire_t = 0; g._huh_cd = 0; g.velocity = Vector3.ZERO; g.global_position = GP; g.home = GP; g.home_f = 0.0; g.facing = 0.0; g.goto(GP); g.look_dir = null
func play():
	start(); solo([1]); G._radio_q.clear(); g = G.guards[0]; g.route = []; G.checkpoint = 2; G.weather.state = "wait"; G.weather.t = 99999; var real: Array = G.lights.duplicate()
	var fake := {"node": null, "pos": Vector3.ZERO, "shoot": Vector3(0, -99, 0), "range": 20.0, "energy": 1.0, "dir": Vector3.DOWN, "cos": -2.0, "on": true, "power": false, "glass": null}
	P.global_position = Vector3(.8, .1, 60); await wait(3)
	for lit in [true, false]:
		for ang in [0.0, .7]:
			for d in [5.0, 10.0, 15.0]:
				for s in ["stand", "crouch", "crawl"]:
					if ang > 0 and s == "crawl": continue
					G.lights = [fake] if lit else []
					P.global_position = Vector3(.8, .1, 60); reset(); P.stance(s == "crouch", s == "crawl"); await wait(.2)
					reset(); g.home_f = ang; g.facing = ang; P.global_position = GP + Vector3(0, 0, d); fake.pos = P.global_position + Vector3(0, 5, 0)
					var t0: float = G.time; var T := {}; var ex := 0.0
					for k in 60 * 16:
						await get_tree().physics_frame
						var t: float = snappedf(G.time - t0, .1)
						if k == 40: ex = P.exposure
						if g.aware > .05 and not T.has("meter"): T.meter = t
						if g.state == "curious" and not T.has("huh"): T.huh = t
						if g.state == "alert" and not T.has("shout"): T.shout = t
						if G.phase == "alert" and not T.has("alarm"): T.alarm = t
						if P.hp < 100: T.hit = t; break
					print("%s ang%.1f d%d %-6s exp %.2f  meter %s huh %s shout %s alarm %s hit %s  maxaware %.2f" % ["LIT " if lit else "DARK", ang, d, s, ex, T.get("meter", "-"), T.get("huh", "-"), T.get("shout", "-"), T.get("alarm", "-"), T.get("hit", "-"), g.aware])
