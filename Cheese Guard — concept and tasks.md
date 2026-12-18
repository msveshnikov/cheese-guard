# Cheese Guard / Сырная оборона — design doc

## Pitch
A huge wedge of Maasdam lies on a porcelain plate in the middle of a kitchen table. Mice pour over the
table edge from every side and run for it. Squash them with a house slipper (tap / click) before they
gnaw the cheese away. Waves get bigger and meaner; when the cheese is gone, the game is over.

- Genre: 3D arcade / tower-defence-lite, endless waves, high score.
- Camera: fixed three-quarter top-down view of the round table (fits the table on any aspect, portrait
  or landscape), slow orbit on the title screen, small shake on every slam.
- Platforms: Web (maxims.top/cheese), Android (APK), Windows (exe).
- Controls: one verb — tap/click to slam the slipper. On desktop the slipper hovers under the cursor.

## Core loop
1. Wave banner → mice spawn at the table rim (hop up from below) from random sides, sometimes in packs.
2. They run to the cheese, stop at its surface (which recedes as it is eaten) and nibble: real bites
   appear in the cheese (shader-cut spheres with jagged edges, hole cavities are revealed inside).
3. Player slams: every mouse under the slipper is flattened into a pancake, stars spin, a puff of smoke,
   a little ghost floats away (cartoon, no blood). Several at once → combo (Double / Triple / Mega squash).
4. Wave cleared → pick one of three upgrades → next wave.
5. Cheese HP reaches 0 → the last crumbs vanish → game over (score, best, wave), retry.

## Opponents
| Kind | Look | Speed | HP | Eats/s | From wave |
|---|---|---|---|---|---|
| Grey mouse | grey fur, pink ears | 1.0 | 1 | 2.5 | 1 |
| Runner | small, brown, zigzags | 1.75 | 1 | 2.0 | 2 |
| Hard-hat mouse | yellow helmet (pops off on 1st hit) | 0.95 | 2 | 2.5 | 3 |
| Fat rat | big, dark, slow | 0.6 | 3 | 5 | 4 |
| King Rat (boss) | huge, crown, every 5th wave | 0.5 | 12 | 8 | 5 |

## Upgrades (1 of 3 after each wave)
Big slipper (+20 % radius), Quick slipper (−20 % cooldown), Fresh cheese (+35 HP, bites shrink),
Mousetrap (+1 trap on the table, re-arms), Shockwave (each slam stuns mice around the hit).

## Style block (would be pasted into every art prompt)
"Cosy cartoon 3D, soft warm afternoon light from a kitchen window, rounded chunky shapes like a
Pixar short, saturated but gentle colours: butter-yellow Maasdam with big glossy holes and a golden
waxy rind, white porcelain plate with a cobalt rim, red-and-white gingham tablecloth, honey wood,
cream and terracotta floor tiles, mint wallpaper. Mice are cute and round with big pink ears and
shiny black eyes. No blood, no gore."

Concept art: ChatGPT in the desktop built-in browser is not available on the build server, so the
style block above was used directly as the target and checked against in-game screenshots
(see decisions.md).

## Tasks (vertical slice = the whole game: one level)
- task1 environment: kitchen room, table + gingham cloth, plate, cheese wedge (booleans for holes),
  textures (numpy) — `blender/scripts/build_assets.py`, `make_textures.py`.
- task2 characters: grey mouse, runner, fat rat, king rat; helmet, crown; slipper, mousetrap.
  Parts are separate nodes (body, head, 4 legs, tail) animated procedurally in Godot.
- task3 level: `assets/levels/kitchen_layout.json` — table radius, cheese wedge parameters, spawn ring,
  camera target, light directions.
- task4 population: wave table in `scripts/waves.gd`.
- task5 game: Godot 4.8, UI in code, EN/RU, sfx, autotest, exports, deploy.
