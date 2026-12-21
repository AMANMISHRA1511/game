# Stormbound Arena

An original **real-time 3D elemental combat game**, implemented in Godot 4.3+ (tested with Godot 4.8). All fighters and arena meshes are built in code. This first edition uses stylized procedural 3D geometry, not photorealistic rigged characters. No existing WWE game assets, characters, or UI are copied.

## Play on Windows, Linux or macOS

1. Install the standard Godot 4 editor (not the .NET build), version 4.3 or newer.
2. Clone or download this repository, then unzip it if needed.
3. In Godot Project Manager click **Import**, choose `project.godot`, then **Import & Edit**.
4. Press **F6/F5** (use F5 to run the entire project). The main menu opens.
5. Choose Campaign, Local Duel, Tag Team, Tournament or Training.

No plugin, Python installation, external art pack, or internet connection is needed for offline play.

## Features

- Real-time 3D models and ten atmospheric arena variations with lighting, geometry and effects.
- 30 original character variants across six elemental powers, five tiers.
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

The visual update adds original custom contoured armor meshes, articulated poses with wind-up/strike/recovery phases, textured basalt ruins with animated emissive fissures, chains, elemental lightning mesh effects, additive impact flashes, and a clearer HUD. **These procedural meshes are still placeholders for the realistic hero assets.** The source supports optional imported Mixamo-style skinned GLBs at:

- `assets/characters/hero_0.glb` — Raiden Vale
- `assets/characters/hero_1.glb` — Kairo Ash
- `assets/characters/hero_ID.glb` — another roster entry

Use a standing, upright, game-ready character with a humanoid skeleton. The game attempts to map named upper/lower limbs and spine/head bones to the strike pose system, centers and sizes the model, and uses the procedural fighter if it cannot find an imported compatible model. Imported assets must be visually tested for orientation, scale, deformation and animation before release. No external Meshy model is included in this repository until export and integration have been verified.

Settings now include Adaptive Quality (reduce internal 3D render resolution when measured FPS is low, recover when stable). It is an optional performance aid, not a guarantee of latency or frame rate. A fixed-FPS movie recording does not demonstrate real-time performance.
