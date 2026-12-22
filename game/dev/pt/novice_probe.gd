extends "res://dev/sim.gd"
## light level along the shown route, and whether the yard connects to the courtyard outside
func play():
	start(false); G.weather.t = 999; await wait(.3)
	for q in [Vector3(0,0,46), Vector3(0,0,43), Vector3(2,0,43), Vector3(3,0,41), Vector3(5,0,38), Vector3(8,0,34), Vector3(14,0,20), Vector3(14,0,12), Vector3(14,0,9), Vector3(-1,0,-12)]:
		await tp(q + Vector3.UP * .1); await wait(.6); print(q, " light ", snappedf(P.exposure, .01))
	print("route yard->court end: ", path(Vector3(20,0,20), Vector3(0,0,-50))); print("map route at intake, grille open: ", path(Vector3(14,0,9), Vector3(14,0,6)))
	await tp(Vector3(-4, .1, -21.5)); await wait(.5); print("cp ", G.checkpoint); await tp(Vector3(10, .1, -12)); await wait(1.2); print("court map dots from inside hall: ", M.hud.map.pts)
