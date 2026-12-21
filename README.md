# Stormbound Arena

An original **real-time 3D elemental combat game**, implemented in Godot 4.3+ (tested with Godot 4.8). The game now includes six offline-generated skinned humanoid models with real anatomical base geometry, original anime-inspired costumes and hair, and 20-bone skeletons. Arena meshes are built in code. The models are stylized prototypes, not AAA photorealistic art. No existing WWE game assets, characters, or UI are copied.

## Play on Windows, Linux or macOS

1. Install the standard Godot 4 editor (not the .NET build), version 4.3 or newer.
2. Clone or download this repository, then unzip it if needed.
3. In Godot Project Manager click **Import**, choose `project.godot`, then **Import & Edit**.
4. Press **F6/F5** (use F5 to run the entire project). The main menu opens.
5. Choose Campaign, Local Duel, Tag Team, Tournament or Training.

No plugin, Python installation, external art pack, or internet connection is needed for offline play.

## Features

- Real-time 3D models and ten atmospheric arena variations with lighting, geometry and effects.
- 42 original roster entries across six elemental powers and seven tiers, using six base skinned characters with tier-specific material variants.
- 100 sequential campaign stages with increasing opponent power and boss stages every five fights.
- Punch, kick, block, jump, heavy smash, combos, three energy-powered attacks, knockback and knockout.
- Local 1v1, three-fighter tag duel, five-round tournament and training mode.
- Coins, credits, XP, daily login reward, persistent unlocks, five upgrade paths, and purchasable aura cosmetics.
- Split keyboard, gamepads, touch overlay, swipe smashes, and optional LAN phone controls.
- Automatic local save. No online account or real-money purchases.

## Controls

| Action | Player 1 | Player 2 |
|---|---|---|
| Move | A / D | Left / Right arrows |
| Jump | W | Up |
| Block | S | Down |
| Punch / kick | F / G | J / K |
| Heavy smash | H | L |
| Power I / II / Ultimate | Q / E / R | U / I / O |
| Tag teammate | T | P |

Gamepad: left stick/D-pad move, X/A attacks, Y smash, LB block, B/RB power I/II, right-stick click ultimate, left-stick click tag. Escape pauses. F11 toggles fullscreen. Touch overlay works with a mouse or touch display. Swipe horizontally to smash, up for Power I, down to kick.

## TV & phone controllers

Connect the PC to your TV with HDMI and use fullscreen. Use **Phone Controllers > Start sharing** while your PC and both phones are on the same trusted private Wi-Fi network. On each phone, open the local IP address and port displayed in the game, select a different player, and enter the displayed PIN. Return to the menu and start Local Duel or Tag Team. No app installation is needed on the phones. If Windows asks, allow connections only on private networks. Stop sharing when done. The controller server is not intended to be exposed to the public internet.

## Mobile export and graphics

The project includes touch controls and a landscape viewport; it can be exported to Android after installing Godot export templates, JDK and Android SDK and configuring the editor. It is not an APK or an Android TV package. For native TV distribution further platform-specific packaging and device testing are required. Connecting a PC to a TV is the currently supported TV route.

The game targets an original cinematic fighting-game direction. Achieving AAA realism will require custom high-detail skinned 3D character models, PBR textures, a full animation library, VFX, and device-specific performance tuning. This source is not an Unreal Engine project. Godot was chosen for this edition because it was available and allowed functional testing.

## Test

Run `godot --headless --path . -- --test`. The built-in smoke test checks roster size, purchase, upgrade, combat damage, special attack, character tagging, menus and LAN startup. Rendering and physical devices need separate playtesting.

## Visual update and optional rigged character assets

The visual update adds original custom contoured armor meshes, articulated poses with wind-up/strike/recovery phases, textured basalt ruins with animated emissive fissures, chains, elemental lightning mesh effects, additive impact flashes, and a clearer HUD. The original procedural character meshes remain available as a fallback. The source supports optional imported Mixamo-style skinned GLBs at:

- `assets/characters/hero_0.glb` — Raiden Vale
- `assets/characters/hero_1.glb` — Kairo Ash
- `assets/characters/hero_ID.glb` — another roster entry

Use a standing, upright, game-ready character with a humanoid skeleton. The game attempts to map named upper/lower limbs and spine/head bones to the strike pose system, centers and sizes the model, and uses the procedural fighter if it cannot find an imported compatible model. The included six GLBs use the standard bone names and the shared live posing system. They are generated using the CC0 MakeHuman base mesh. Individual combat poses and skin deformation still need artist polish and device testing. No external Meshy model is included in this repository until export and integration have been verified.

Settings now include Adaptive Quality (reduce internal 3D render resolution when measured FPS is low, recover when stable). It is an optional performance aid, not a guarantee of latency or frame rate. A fixed-FPS movie recording does not demonstrate real-time performance.

## Free local character creation

Install Blender (free) and obtain the MakeHuman CC0 hm08 base OBJ from the MakeHuman Community MPFB2 repository. Generate six new elemental models or any number of local variants with:

`blender -b -t 4 -P tools/generate_fighters.py -- /path/to/base.obj assets/characters 6`

The generator creates fresh material palettes, sculpted hair, costume geometry, weights and a live 20-bone humanoid skeleton per model. This script has no cloud API or per-character credit cost. No AI cloud provider is claimed to be unlimited. Existing character IDs remain stable; models for additional IDs are accepted automatically.

Base mesh: MakeHuman hm08; explicitly dedicated to CC0 in September 2020 by Data Collection AB, Joel Palmius and Jonas Hauquier. See https://github.com/makehumancommunity/mpfb2 and https://creativecommons.org/publicdomain/zero/1.0/. Original generation, rigging, clothes and hair geometry are in the tool script.

## Champion visual pass

Raiden Vale and Kairo Ash now have separate 50-bone sculpted humanoids using the
MakeHuman CC0 hm08 mesh, adult male and muscular targets, optional pectoral,
dorsi, arm and V-shape targets, and CC0 anatomical vertex weights. The generator
adds hand-finger articulation, closed fighting fists, modeled hair locks,
layered leather and metal armor, cloth panels and a compact material-specific
surface shader. Other roster members retain the earlier elemental variants.
The volcanic arena has more fractured geometry, asymmetric cascades and warm/cool
lighting. The combat camera is closer, with a smaller HUD.

To regenerate the two models, obtain the source files from
https://github.com/makehumancommunity/makehuman/tree/master/makehuman/data
and the hm08 base mesh from https://github.com/makehumancommunity/mpfb2 :
rename `caucasian-male-young.target` to `male.target`, rename
`universal-male-young-maxmuscle-averageweight.target` to `muscle.target`, and
copy `default_weights.mhw` as `weights.json`. Optional additional morph targets
are named in `tools/generate_champions.py`. All source data used here is CC0.
Then run:
```
blender -b -t 4 -P tools/generate_champions.py -- /path/to/base.obj /path/to/targets assets/characters
python tools/fix_champion_materials.py
godot --headless --editor --import --quit
godot --headless -- --test
```

The actual game can be captured with normal scripted training inputs using
`godot --path . --write-movie demo.avi --fixed-fps 60 --quit-after 480 -- --demo-capture`.
This records the playable game simulation, not a pre-rendered animation. The
capture is fixed-rate/offline; it is not a real-time device performance test.
The current artwork is still a non-photorealistic development build. A final
AAA-quality fighting game requires professional production-ready character meshes,
skin/cloth/armor texture maps, mocap or hand-authored animation clips, and
testing on the actual target phone and TV hardware.
