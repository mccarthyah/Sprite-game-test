# Riftwatch

Open project.godot in Godot 4.7.2 and press F5. At the start of a run, use 1–4 or Up / Down to choose laser, machine gun, rocket launcher, or grenades; Left / Right selects a renderer and Enter starts. Touch players can tap the weapon cards and Play. V switches live between sprites and animated 3D models. Both sets of assets are included. No generator installation is required to play.

Right-stick AUTO starts enabled, but the soldier never auto-targets or fires while idle. Tilt the right stick to aim and fire; returning it to center stops automatic fire. Hold the left mouse button, RT, or FIRE for an explicit shot, or tap the playfield for a quick shot. Press F or click the right stick to toggle AUTO / MANUAL; in MANUAL the right stick aims without firing. Space dashes in the movement direction or toward the pointer while standing still. Escape pauses. R ends the current run and opens the upgrade screen.

## Five-minute survival

Survive for five minutes of active play to get rescued from anywhere. Pause, inspection and the dungeon map freeze the timer. Each stage generates 16 sectors in one continuous dungeon. Three-tile-wide carved corridors connect the sectors; walking through a doorway never reloads the level or teleports the player. The camera follows the player at 1.25× zoom. Fog of war is removed: the full dungeon, walls, aliens, and loot are visible without line-of-sight hiding. Press M or LB to toggle the detailed full-dungeon map. Crosses restore up to 30 HP once. Gold magnet pickups increase XP attraction by 180 pixels for the rest of the run, and shield pickups block damage for exactly 30 seconds of active play. Each sector keeps its remaining aliens and uncollected XP when you leave.

Laser is a precise hitscan, machine gun fires rapidly with slight spread, rocket launcher fires an impact projectile with blast damage, and grenades use a timed area blast. Drones rush, spitters fire projectiles and brutes soak up damage. Swarms arrive more frequently as rescue approaches. Every fifth reinforcement wave is larger. Rescue opens the upgrade screen. Deploy to continue at full health in a new, harder dungeon with the chosen weapon. Death or ending the run sends the next deployment back to stage 1 and the weapon choice screen.

Gold XP drops pull toward you within 135 pixels, plus the permanent XP-magnet upgrade and any run-long magnet pickup. Drones drop 2 XP, spitters 3 and brutes 5. Only collected XP carries over. Use Up/Down and Enter or D-pad and A after rescue, defeat or retiring to buy permanent ranks or deploy. Each skill has five ranks costing 40, 80, 120, 160 and 200 XP. Vitality adds 20 HP per rank, laser power adds 20% damage, rapid fire adds 15% fire rate, thrusters add 7% speed and XP magnet adds 48 pixels of reach.

Collected XP and purchases save locally in user://career.cfg. Active runs reset on exit. On Windows the default profile location is %APPDATA%\Godot\app_userdata\Riftwatch\career.cfg.

## Controller and Moonlight

Run PlayFullscreen.cmd on the host, either from the streamed desktop or as a host launcher. It uses the local Godot 4.7.2 binary in the sibling character creator checkout, falling back to godot.exe on PATH. Set GODOT_EXE to override the binary. The game accepts controllers connected before launch or during a session.

| Xbox layout | Action |
| --- | --- |
| D-pad left/right | Select renderer at the start of a run |
| Left stick | Move and face the direction of travel |
| Right stick | Aim and fire in AUTO or aim in MANUAL |
| Right stick click (R3) | Toggle AUTO / MANUAL |
| RT or RB | Hold to fire manually |
| A | Start, dash, or confirm a purchase or deployment |
| D-pad up/down | Choose a weapon at the start; tilt the 3D camera or select a skill in play |
| LB | Toggle the full-dungeon map |
| X | Switch between sprites and 3D in place |
| Y | Toggle inspection |
| D-pad left/right and A in inspector | Rotate and cycle actions |
| Start or B | Pause/resume or close inspection |
| Back / View | End the run and spend XP |

In 3D, use D-pad up/down or the keyboard up/down arrows in gameplay or inspection to tilt between 30°, 40°, 49° (default), 60°, 70°, 80° and 90° overhead. The chosen pitch lasts for the session. The floor grid remains fixed for comparisons.

3D mode renders the generated rigs, their animation tracks, a hand-mounted rifle and 3D walls with an orthographic camera. Both modes share the same top-down movement, collision, continuous corridors, effects and HUD, with the same follow camera and 1.25× zoom. Controller disconnection pauses active combat.

## Inspection

Tab freezes the dungeon. Left and right cycle through 16 directions and Space cycles through idle, movement and attack. The gold ring tracks the hand or head socket and the dot shows the ground anchor. Tab returns to the dungeon.

The soldier walks in the movement direction while the torso aims independently. The stride follows distance traveled, including backward movement. Monster travel clips also advance with actual pursuit distance, so walking monsters visibly animate in both renderers instead of sliding in a static pose. In combat the rifle fires from the hand without interrupting the walk. The inspector still shows the original jab attack. The original 128 px cells are enlarged in the inspector.

## Replace the sprites and models

Edit roster.json, retaining the four IDs and their actor kinds. Keep all three actions and 16 directions in options.json. Run the following in PowerShell from this project with a graphics driver available.

```powershell
./Bake.ps1 -Godot 'C:/path/to/Godot_v4.7.2-stable_win64_console.exe'
```

The default generator is the sibling Godot-3d-mech-generator checkout. Override it with -Generator if needed. Run Bake.ps1 with PowerShell 7. It exports the soldier with separate upper and lower layers and the aliens as whole sprites. The script replaces the four ZIPs after generation. Use -SoldierOnly to refresh just the soldier ZIP. It then runs export_models.gd inside the generator to save the four animated scenes in models/. Restart the game to reload. The ZIP reader and atlas helpers come from addons/character_forge in that checkout. For packaged builds include sprites/*.zip in the export preset's non-resource file filter.

## Web export and touch controls

The **Web** preset in `export_presets.cfg` uses Godot 4.7.2 and the matching
`web_nothreads_release` template. The no-threads build runs on ordinary
GitHub Pages static hosting without COOP/COEP headers. The preset explicitly
includes `sprites/*.zip`, which the runtime ZIP reader needs, as well as the
dynamically loaded 3D scenes.

Install the 4.7.2 editor and copy the Drive web-template archive to
`~/.local/share/godot/export_templates/4.7.2.stable/web_nothreads_release.zip`.
Then run:

```bash
GODOT_EXE=/path/to/Godot_v4.7.2-stable_linux.x86_64 ./tools/export_web.sh
```

The script writes `build/web/`, refreshes `docs/` for GitHub Pages, and adds
`.nojekyll`. Serve the export over HTTP(S), rather than opening `index.html` as
a file. Local Godot/Drive downloads and `build/` are ignored by Git; `docs/` is
the checked-in Pages artifact. The workflow in `.github/workflows/pages.yml`
deploys it on pushes to `arena/50eff634-sprite-game-test`.

On a touchscreen the controls appear automatically; the first touch also
enables them in browsers that do not report a touchscreen at startup.

| Touch control | Action |
| --- | --- |
| Left stick | Move |
| Right stick | Aim and fire in AUTO; aim only in MANUAL |
| FIRE, or tap the playfield | Hold to fire / quick shot toward the tap |
| DASH | Dash in the movement or facing direction |
| AUTO / MANUAL | Toggle right-stick automatic fire |
| 2D / 3D | Switch renderers |
| CAM + / CAM - (3D) | Tilt the camera |
| INSPECT | Open the model inspector |
| MAP | Toggle the dungeon map |
| II | Pause or resume through the touch menu |

Touch menus support weapon-card and renderer selection, Play, skill purchases
and Deploy, Resume and End run, map close, and inspector
rotation/animation/return.
Keyboard, mouse and controller input remain available.

## Smoke test

Run `godot --headless --path . --script test.gd`,
`godot --headless --path . --script touch_test.gd`,
`godot --headless --path . --script gameplay_test.gd`, and
`godot --headless --path . --script weapon_pickup_test.gd` with a 4.7.2
debug/editor binary. Look for PASS and inspect for script errors. Omit
`--headless` for rendered checks and preview PNGs. The first test injects joypad
events and checks both renderers, clip sampling, right-stick-only auto-fire,
global corridor connectivity, full-world visibility, spawning, weapon damage,
death, the five-minute rescue timer, permanent upgrades and harder redeployment.
The gameplay regression walks a complete corridor without a position jump,
checks the scrolling 3D camera and full-world walls, and verifies monster
animation frames and 3D travel clip phases. The touch test covers weapon cards,
multi-touch movement, aim/fire, AUTO-off behavior, dash and touch menus. The
weapon/pickup test covers all four weapons, health, run-long magnet boost, and
the exact 30-second shield expiry.






