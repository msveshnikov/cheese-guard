<div align="center">

<img src="docs/cover.jpg" alt="Cheese Guard: a crowned King Rat and a gang of mice around a wedge of Maasdam on a kitchen table, a house slipper about to land" width="100%">

# 🧀 Cheese Guard · Сырная оборона

**The mice are coming for the cheese. Grab the slipper!**

A 3D arcade about one big wedge of Maasdam, a gingham tablecloth and far too many mice.

[![Play in browser](https://img.shields.io/badge/▶_play-in_browser-f39c12?style=for-the-badge)](https://maxims.top/cheese/)
[![Release](https://img.shields.io/github/v/release/msveshnikov/cheese-guard?style=for-the-badge&color=e8b923&label=release)](https://github.com/msveshnikov/cheese-guard/releases/latest)
[![Windows](https://img.shields.io/badge/Windows-.exe-0078d4?style=for-the-badge&logo=windows&logoColor=white)](https://github.com/msveshnikov/cheese-guard/releases/latest/download/CheeseGuard.exe)
[![Android](https://img.shields.io/badge/Android-.apk-3ddc84?style=for-the-badge&logo=android&logoColor=white)](https://github.com/msveshnikov/cheese-guard/releases/latest/download/CheeseGuard.apk)

![Godot 4.8](https://img.shields.io/badge/Godot-4.8-478cbf?logo=godotengine&logoColor=white)
![Blender 5.0](https://img.shields.io/badge/Blender-5.0-e87d0d?logo=blender&logoColor=white)
![Languages](https://img.shields.io/badge/lang-EN_%7C_RU-c0392b)
![Assets](https://img.shields.io/badge/assets-100%25_generated_by_code-8e44ad)

</div>

---

A big wedge of Maasdam sits on a porcelain plate in the middle of an oval kitchen table, between a teapot,
a jam jar, a cup of tea and a bread board. Mice climb over the table edge from every side and run for it,
weaving around the crockery. Squash them with a house slipper before they gnaw the cheese away, bite by
bite. When the last crumb is gone, the game is over.

No blood: squashed mice go flat as a pancake, see stars and float away as little ghosts. 👻

## 📸 Screenshots

<table>
  <tr>
    <td width="50%"><img src="docs/menu.jpg" alt="Title screen with CONTINUE, the leaderboard and achievements"></td>
    <td width="50%"><img src="docs/game_over.jpg" alt="Game over: your rank today and all time, and the button that brings the cheese back"></td>
  </tr>
  <tr>
    <td><img src="docs/leaders.jpg" alt="Online leaderboard (test server data)"></td>
    <td><img src="docs/achievements.jpg" alt="Achievements with how many players have each one"></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/closeup.jpg" alt="Close-up of the Maasdam wedge with mice nibbling at it"></td>
    <td width="50%"><img src="docs/cards.jpg" alt="Three upgrade cards to pick from after a wave"></td>
  </tr>
</table>

<p align="center"><img src="docs/portrait.jpg" alt="Portrait layout on a phone" width="300"><br><sub>Portrait on a phone: the table turns so its long side runs up the screen.</sub></p>

## 🎮 How to play

**Tap** or **click** where the mice are and the slipper slams down. Squash several at once for a combo.
Every mouse that reaches the cheese starts eating, and the bites are real: they cut into the 3D wedge and
open up the holes inside. Clear a wave to win back some cheese and pick an upgrade.

**Your run is saved.** Leave for the menu or close the game at wave 22, and CONTINUE brings you back to
wave 22 with your score, upgrades and the cheese as it was. A run ends only when the mice eat the cheese,
and even then (from wave 3) you can bring the cheese back: on Android by watching an ad, as many times
as you like; on the web and Windows once per run. The run goes to the **online leaderboard** after every cleared wave and at the end
(today, this week, all time), under a random funny name you can change.

| Combo | |
|---|---|
| 2 mice in one slam | **Double squash!** |
| 3 mice | **Triple squash!** |
| 4 or more | **MEGA SQUASH!** |

### 🐭 The mice

| | Who | Hits | Points | Notes |
|---|---|:-:|:-:|---|
| 🐭 | Grey mouse | 1 | 10 | the everyday raider |
| 💨 | Runner | 1 | 15 | small, fast and zig-zags |
| ⛑️ | Hard-hat mouse | 2 | 20 | the first hit knocks the helmet off |
| 🐀 | Rat | 3 | 30 | slow, fat and eats a lot |
| 👑 | King Rat | 12 | 250 | a boss every 5th wave |

### ⬆️ Upgrades (pick one after each wave)

| | Upgrade | What it does |
|---|---|---|
| 🥿 | Big slipper | the slipper hits a 20% wider area |
| ⚡ | Quick hand | slam 20% more often |
| 🧀 | Fresh cheese | restore 35 cheese and close the bites |
| 🪤 | Mousetrap | a trap on the table catches mice by itself |
| 💥 | Shockwave | every slam stuns mice around it |

## ✨ Features

- 🧀 **Cheese that really gets eaten.** Every nibble cuts a jagged bite into the mesh. A shader discards
  bite spheres, the inside shows as solid paste, and the Maasdam's hidden holes open up as the bites go deeper.
- 🫖 **A real kitchen.** An oval table with a folded tablecloth, a rug, Windsor chairs with seat cushions,
  a basket of yarn, a crate of apples, a shelf of plates and a ginger cat asleep on a cushion. Mice steer around the teapot, the cup and the jam jar, and the slipper lands on them too.
- 👀 **Nobody hides.** Mice behind the cheese show as silhouettes, and a tap on them still lands.
- 🌈 **A warm, bright look.** AgX tone mapping, glow, sky reflections, a cool rim light, a vignette,
  and a star flash on every slam.
- 📱 **Any screen.** Mouse or touch, landscape or portrait, and the camera fits the table to any aspect ratio.
- 🎵 **Music made with Suno.** "Kitchen Tiptoe" on the title screen, "Slipper Panic" in play.
- 🏆 **Leaderboards and 31 achievements**: combos, waves, the King Rat, mousetraps, "Midnight snack",
  "Bull in a china shop" and more, each with the share of players who have it.
- 🎥 **A living camera**: the view sways slowly around the table (can be switched off in the menu).
- 🌍 **English and Russian**, with an attract-mode demo on the title screen and a local best score.

## 🛠️ Made by code

Every model, texture and icon is built by Python scripts in Blender (`blender/scripts/`), and the
level layout is written to JSON. Godot assembles the scene from those at runtime. The cartoon sounds
(squeaks, squish, nibble, poof) are synthesized when the game starts.

<p align="center"><img src="docs/blender_kitchen.jpg" alt="The whole kitchen rendered in Blender"></p>

<table>
  <tr>
    <td><img src="docs/blender_cheese.jpg" alt="Maasdam wedge rendered in Blender"></td>
    <td><img src="docs/blender_mouse.jpg" alt="Grey mouse rendered in Blender"></td>
  </tr>
  <tr>
    <td><img src="docs/blender_rat.jpg" alt="Rat rendered in Blender"></td>
    <td><img src="docs/blender_slipper.jpg" alt="Plaid house slipper rendered in Blender"></td>
  </tr>
</table>

## 🇷🇺 По-русски

На кухонном столе лежит здоровенный кусок маасдама, и со всех сторон на него лезут мыши. Хватай тапок и
шлёпай их, пока они не сгрызли сыр! Обычные мыши, юркие бегуны, мыши в касках, толстые крысы и каждую
пятую волну Король Крыс. Комбо за нескольких мышей одним ударом, улучшения после каждой волны.
Игра сохраняется: вернёшься к своей волне с теми же очками. Онлайн-таблица лидеров, 31 достижение,
а если мыши всё-таки съели сыр, его можно вернуть (на Android за просмотр рекламы).
Играть в браузере: **https://maxims.top/cheese/**. Сборки для Windows и Android лежат в
[релизах](https://github.com/msveshnikov/cheese-guard/releases/latest).

---

# For developers

## Tools (build server, aarch64 Linux)

- Godot 4.8: `/usr/local/bin/godot` (export templates in `~/.local/share/godot/export_templates/4.8.stable`)
- Blender 5.0: `/usr/bin/blender`
- Python 3 + numpy (textures). Screenshots need a display: `xvfb-run` (installed), llvmpipe renders ~2 FPS.

## Rebuild

```
python3 blender/scripts/make_textures.py                                  # assets/textures/*.png
blender -b --factory-startup -P blender/scripts/build_assets.py [-- --only cheese,kitchen,props,mouse,slipper,trap --render]
blender -b --factory-startup -P blender/scripts/make_icon.py              # assets/ui/icon*.png, icon.ico
godot --headless --path . --import
```

`build_assets.py` writes the glTF models to `assets/models/` and the level description
`assets/levels/kitchen_layout.json` (oval table radii, plate size, cheese wedge parameters, prop obstacles, all in Godot coordinates).
The kitchen also produces `props.glb` (table props in one mesh) whose footprints mice steer around.
Godot builds the scene at runtime from those (`scripts/world.gd`); `scenes/main.tscn` is a single node.

## Code

| File | Role |
|---|---|
| `scripts/game.gd` (autoload) | settings, save, EN/RU strings, command-line flags |
| `scripts/sfx.gd` (autoload) | Kenney samples + synthesized squeaks, squish, nibble, poof, clang; music from `assets/music/` |
| `scripts/main.gd` | game flow, waves, input, slam hits, combos, upgrades, traps, attract mode |
| `scripts/world.gd` | kitchen, lights, camera fitting (any aspect), screen → table picking |
| `scripts/cheese.gd` + `shaders/cheese.gdshader` | wedge shape test, bites, hit points, repair, crumble |
| `scripts/mouse.gd` + `shaders/tail.gdshader` | mouse kinds, hop/run/eat/stun/death, procedural animation |
| `scripts/slipper.gd` | hover, slam, aim marker |
| `scripts/fx.gd` | stars, puffs, ghosts, crumbs, dust rings, floating text |
| `scripts/hud.gd` | all UI in code: HUD, menu, cards, game over with revive, leaderboard and achievement pages, toasts |
| `scripts/net.gd` (autoload) | leaderboard client (same protocol as Balls): hello/key/name, scores, top lists, achievements |
| `scripts/ads.gd` (autoload) | AdMob rewarded ad for the revive and GDPR consent, Android only (plugin `addons/balls_ads`) |
| `server/server.js` | leaderboard + achievements server, Node 22, no dependencies, SQLite (`node:sqlite`) |
| `scripts/autotest.gd` | self-test with screenshots |

## Test

```
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 960x540 -- --autotest
xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --rendering-driver opengl3 --resolution 540x960 -- --autotest --portrait --shots-only
godot --headless --path . -- --autotest --dbg3        # fast gameplay check without rendering
```
Screenshots go to `renders/game/`, the log to `autotest.log` (lines `AUTOTEST ok|FAIL ...`).
Waits in the autotest count game time (Godot clamps the frame step at low FPS).

## Leaderboard server

`server/server.js` runs on this server as the systemd service `cheese-server` (port 8095, from
`~/cheese-server`, data in `~/cheese-server/data/cheese.sqlite`); nginx proxies `https://maxims.top/cheese-api/`
to it. Endpoints: `POST /hello /name /score /ach`, `GET /top?period=day|week|all /achstats /health`.
To update: `cp server/server.js ~/cheese-server/ && sudo systemctl restart cheese-server`.
For tests with a filled leaderboard run a copy on another port with its own `DATA_DIR` and pass
`--net --api=http://127.0.0.1:<port>/cheese-api` to the autotest.

## Android with ads

The Android preset uses the gradle build (the AdMob plugin needs it). The template is not in git:
`tools/setup_android_build.sh` unpacks it into `android/build` and patches it for this aarch64 server
(Debian `aapt2`, build-tools 36.1.0, compile/target SDK 34 because Debian aapt2 cannot read android-35/36).
For Google Play build on a regular PC with SDK 36.
The ad plugin (`addons/balls_ads`, source in `android_plugin/`) started as the Balls one and is now Cheese Guard's own:
rewarded ads and the Google UMP consent form. The AdMob app id is in its `AndroidManifest.xml`, the ad unit in
`scripts/ads.gd`. Do not copy the Balls AAR over it. Rebuild: `cd android_plugin && ./gradlew.bat assembleRelease`, then
copy `build/outputs/aar/BallsAds-release.aar` to `addons/balls_ads/bin/`.

## Build & deploy

```
godot --headless --path . --export-release "Windows Desktop" build/windows/CheeseGuard.exe
godot --headless --path . --export-release "Web" build/web/index.html
godot --headless --path . --export-debug "Android" build/android/CheeseGuard.apk     # debug-signed
cp build/web/* build/android/CheeseGuard.apk build/windows/CheeseGuard.exe /var/www/maxims/cheese/
```

## Credits

Sounds by [Kenney](https://kenney.nl) (CC0), font Rubik (OFL), music made with Suno for this game.
Everything else (models, textures, icon, synthesized sounds, code) is generated in this repository.
See [`assets/CREDITS.md`](assets/CREDITS.md).

<p align="center">More games: <a href="https://maxims.top/">maxims.top</a></p>
