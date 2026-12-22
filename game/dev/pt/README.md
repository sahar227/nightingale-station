# Playtest scripts
`dev/pt/<name>.gd` extends `res://dev/sim.gd` and defines `func play():` (async). Run headless, from `game/`:

    T=75 bash dev/pt.sh <name> easy      # leave out "easy" for NORMAL difficulty

Runs at 4x speed with accurate 1/60 s steps, so 75 s real is about 4-5 minutes of play. `print()` goes to the output.
`WHO`-style options go in as environment variables. Useful: `start()`, `P` (player), `M` (main), `G` (game state: phase calm/search/alert, checkpoint, stats, guards, darts, `goal_pos()`),
`await wait(sec)`, `await until(func(): return cond, sec)`, `await step_to(pos)`, `await walk(pos)` (navmesh), `path(a,b)`, `await tp(pos)` (teleport; not for honest runs),
`P.bot_dir` (Vector3 move direction), `P.bot_sprint`, `P.bot_aim`, `P.bot_rec`, `P.yaw`/`P.pitch` (camera), `P.stance(crouch, prone)`, `P._find_target(); P.prompt; P.interact()`, `P.tool`, `P.use_tool()`, `P.play_tape()`, `P.toggle_disguise()`.
Guards: `g.state, g.aware, g.sees, g.fwd(), g.global_position, g.route`. `P.hp`, `P.hidden`, `P.exposure`.
When the player dies the scene reloads after about 5 s and `play()` starts again from the rewind point; keep data across deaths with `G.set_meta()/G.get_meta()/G.has_meta()`. `G.stats.rewinds` counts deaths.
