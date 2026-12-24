# NIGHTINGALE STATION
A short third-person stealth game about stealing voices. You carry a tape recorder: record a guard, then play his own words back to gates, doors and colleagues.

**[Play it in your browser](https://sahar227.github.io/nightingale-station/)** (desktop browser; keyboard and mouse, or a gamepad)

![Title, the yard gate, the Listener's courtyard and a takedown](screenshots/overview.jpg)

On Windows, double-click **Play Nightingale Station.bat** for the desktop version.
The launcher expects Godot 4.8 at `D:\Programs\Godot`. To edit the game, open the `game` folder in Godot.

## Controls
| Key | Action |
|---|---|
| WASD / mouse | Move / look |
| Shift / Alt | Run (loud) / walk quietly |
| C | Crouch / stand |
| X | Crawl on hands and knees |
| Push into a wall | Take cover; slide along it and lean past corners |
| Space | Climb or jump |
| E | Interact, take down, drag, hide, shake down a held-up guard |
| Right mouse + left mouse | Aim + use tool |
| 1-4 or wheel | Dart pistol, coin, Parrot, vending machine |
| Hold R | Record a nearby voice |
| V / Q | Play tape / next tape (hold Q to choose from all of them) |
| G | Call Parrot back |
| F | Whistle (knock on the wall when in cover) |
| B | Send Biscuit (once he is yours) |
| Tab | Swap shoulder |
| M | Minimap on / off |
| H / Esc | Key list / pause |

A gamepad works too; the prompts switch to its buttons. Difficulty, graphics, look speed, volumes and camera shake are in the menus. Progress, settings and records are kept between visits.

## When you are spotted
Time slows for a moment. Dart him, or get out of sight before he finishes calling it in.

## Hiding bodies
Press E on a knocked-out guard: Wren steps round to his head and drags him by the shoulders. While you carry him the screen marks the nearest free locker and the nearest edge. Press E at a **locker** to shove him in, or at the **water** (the dock, the pier, the east side of the yard) to throw him over. Either way nobody will find or wake him. The splash is loud enough to bring nearby guards, unless thunder covers it. A locker with a body in it can't hide you.

## Difficulty
**Easy** is the default: fewer guards, slower eyes, a dotted route and goal marker, and a rewind to your last quiet moment instead of the start of the area. Cameras and the dog send one guard to look rather than raising the alarm. **Normal** keeps full patrols, footprints, radio checks and sharper senses.

The minimap turns with you. Cones show how far each guard can really see you right now: they shrink when you crouch, crawl or stay in the dark. Blue squares are lockers, teal outlines are gaps to crawl under, amber rings are Dr. Hale's tapes, the red dot is the Listener.

## How guards behave
- Lower is harder to see: crouching hides you behind barriers and partitions, crawling fits where guards cannot follow.
- **Hold-ups**: aim the pistol at an unaware guard's back from close range. Keep him covered, step in, and press E to shake him down; press E again to put him to sleep. Look away too long and he fights back.
- A **dart** only puts a guard to sleep for about a minute. Hide him in a locker or the water and he stays gone; a takedown from behind lasts all night.
- A guard who spots you must **call it in** first. Dart him or take him down before the countdown ends, or break his line of sight, and nobody else hears about it.
- On Normal, wet boots leave **prints** on dry floors, and guards follow them. Wipe your boots on a mat.
- Walls muffle sound. In a fight one guard pins you while the others flank. Below 40 health you limp.

## Spoilers: ways through
- **The yard gate**: play it any guard's voice. The pier guard's key opens it as well, and so does going round: the cut in the fence or the drain.
- **The server hall**: two men stand in front of the way out. The switchboard sends a stolen voice into the room beside them, and whose voice it is matters: the sergeant's order moves both (his password moves nobody), the lullaby makes them run, their own chatter turns them to the wall, anyone else's draws one, and a second, different voice then draws the other for a while. When they have gone, Pell wakes up thirsty and stands in the way out: be his drinks machine, lure him, knock him out, or wait until he gives up. The same tape twice brings one of them to you. A coin, a dart or the sergeant's order through Parrot also works. An alarm seals the door.
- **The yard speakers** by the generator call the Listener to the far side of the courtyard: for a moment with most voices, for a long while with its own lullaby. Repeat a voice, and it comes for the box you played it from.
- **The tower** is sealed until you cut three power feeds in the courtyard. Each cut is loud: the one by the generator is covered by its noise, the others need thunder or a decoy. Then do not do what you are told.
- **Crawl spaces**: a cut in the dock fence (west side), three containers raised on timber, the air intake by the barracks window, a floor duct from the stores past the server hall patrol, and one from the barracks to the comms room.
- **Front door**: record the sergeant's passphrase at the door, then play it to the voice lock.
- **Blackout**: pull the fuse on the east side of the block. Locks, lights and cameras die for up to 75 seconds, less if a guard gets to the fuse box.
- **Storm drain**: slip through the fence gap at the west end of the dock and follow the water.
- **Roof**: climb the vending machines by the front door, then the container, then the roof, and drop through the skylight.
- **The Listener**: walk the boards, run only during thunder, play it its own lullaby, or drop the cargo on it. It lets you go once; a second time soon after, it does not.

## Credits
Textures: ambientCG (CC0). Motion: CMU Graphics Lab Motion Capture Database (mocap.cs.cmu.edu). Voices: Piper TTS with the LibriTTS-R voice (CC BY 4.0). Models were sculpted with Sculta; sound effects and music are synthesised by `tools/sfx.py`, `tools/sfx2.py` and `tools/music.py`. Lettering: Barlow Condensed by Jeremy Tribby (SIL Open Font License).

`tools/` rebuilds the assets, `game/dev/` holds the test scripts (`bash dev/sims.sh nav detect tools easy ...`) and `bash dev/film.sh 2 walk:side drag:side` films animation strips, and `game/dev/pt/` holds the scripted playtest bots.

## Browser version

Double-click `Play in Browser.bat`. It serves `build/web` on this PC only and opens it in your default browser. Click to start, Esc to pause, click to resume; full screen is in the settings.

`build/web` is a plain folder of static files (about 43 MB). Any static web host can serve it: no special headers or server code are needed.

Rebuild it after changing the game:

    tools\.venv\Scripts\python tools\webbuild.py

This copies the project to `build/web_src`, slims the characters (`tools/web/slim.mjs`), shrinks the textures, merges the level (`--bake`) and exports. It needs the Godot 4.8 web export templates and `npm install` in `tools/web`.

- The scripts are the same as on the desktop. `game/scripts/lite.gd` holds everything that differs in the browser: merged level, shadow budget, fog and lamp haze, footprints, rain, and 3D resolution that follows the frame rate.
- `tools/web/shell.html` is the page. It prepares the shaders in parallel while the game loads. The list of shaders is `build/shaders.json.gz`: keep that file. If you add materials, run `tools/web/try.sh` (with `tools/web/serve.py` running) to record the new ones, then rebuild. A missing shader only causes a short hitch.
- `node tools/web/play.cjs` plays the start of the page automatically in Edge.

The public page is the `gh-pages` branch, which holds only the contents of `build/web`. After rebuilding, `bash tools/web/publish.sh` updates it.
