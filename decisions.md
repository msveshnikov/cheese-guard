# Decisions (made without asking)

- **No ChatGPT concept art**: the pipeline orders art in the Claude desktop built-in browser, which does not
  exist on the build server. The style block in the design doc was the target; results were checked on
  Blender previews and in-game screenshots instead.
- **Name**: Cheese Guard / «Сырная оборона». Slot `maxims.top/cheese/`, package `com.maxsoft.cheeseguard`.
- **Units / axes**: 1 unit ≈ 23 cm, table top at y=0, table radius 4.6, plate radius 1.62, cheese wedge
  R 1.5, H 0.82, 80° (Godot angles −100°…−20°), its centroid at the origin so mice can aim at (0,0,0).
  Characters face +Y in Blender (= −Z in Godot); limb pivots at the hip, tail pivot at its base.
- **Bites** are spheres in the cheese's local space, at most 96, sent to the shader as a uniform array;
  inside them fragments are discarded with a jagged "teeth" edge; back faces are drawn as flat inner paste.
  A mouse eats a column of 2–3 stacked bites (low, middle, top) before it moves forward into the notch.
  When 96 bites are used, new bites merge into the nearest old one. Hit points (100) are separate from
  the visual bites; one full bite ≈ 1.3·(r/0.17)² HP.
- **Mice** are not rigged: body, head, four legs and the tail are separate glTF nodes animated in code;
  the tail bends in a vertex shader. Vertex colours, one material per mouse.
- **No blood**: a squashed mouse goes flat, sees stars, poofs and leaves a little ghost with a halo.
- **Hidden mice**: a silhouette overlay (`depth_test_inverted`) shows mice behind the cheese, and a slam
  landing on top of the cheese also hits at the floor point under the cursor.
- **Camera** is fitted to the table ellipse for any aspect; portrait turns the view 90° so the long axis of
  the oval runs up the screen, and looks down more steeply.
- **1.1 visual pass** (after "too primitive"): oval table 12.8 × 9 (was a round one), tablecloth skirt with
  folds, rug, cat, plant; props on the table (teapot, cup, jam, salt & pepper, bread board, napkin) that
  mice steer around and that the slipper lands on (`obstacles` in the layout JSON). Lighting: AgX,
  glow, saturation 1.28, sky reflections, a cool rim light, vignette, glossy fur material with rim.
  Slam = star flash + puff ring.
- **Sounds**: Kenney CC0 interface/impact samples copied from the Gomoku project, cartoon sounds
  synthesized in `sfx.gd` at start-up. Font: Rubik (OFL), covers Cyrillic.
- **Web/Android** use the Compatibility renderer; desktop uses Mobile (same as the other games).
- **APK** is debug-signed (no release key on this server).
- **Music**: Suno tracks made on request, downloaded by the user: "Kitchen Tiptoe" (`menu_1/2.mp3`, title
  screen) and "Slipper Panic" (`game_1/2.mp3`, play). `sfx.gd` plays a random `menu_*` / `game_*` track
  and moves to another when it ends; `--autotest` keeps music off.
- **1.2: saved runs.** The run is saved (`Game.run`) at every wave start, every 5 s of play, on the way to the
  menu and when the app loses focus or closes. CONTINUE restarts the saved wave with the score it had when
  that wave began and the cheese as it is now (no gain from quitting mid-wave, no loss either). Only an eaten
  cheese ends the run.
- **Revive.** From wave 3, after the cheese is eaten: a fresh wedge, the same wave again, score and upgrades
  kept. Android: an AdMob fullscreen ad each time, unlimited (as the user asked). Web/Windows have no ads:
  one free revive per run, so the leaderboard is not just about patience. Each game over submits the run
  to the leaderboard (the server keeps each player's best).
- **Leaderboard** = a copy of the Balls server design (device key + unique random name, best run per player
  for day/week/all, achievements with rarity), as a separate service so Balls is untouched. Names are
  cheese/kitchen themed ("Голодный Ёжик32", "SleepyKitten12").
- **Ads**: the Balls AdMob plugin and ids for now (user: "use the Balls one; I'll register a Cheese Guard
  ad unit after Google Play"). The APK built here targets SDK 34 (see README, Android with ads).
- **Camera sway** (setting, on by default): ±9° yaw (portrait ±6°), ±3.5° pitch on slow out-of-step sines; the
  camera distance is fitted so the table stays on screen at every angle of the sway.
- **Richer kitchen**: Windsor chairs (turned legs, spindles, cushions), yarn basket, milk bowl, apple crate,
  plate shelf and a clock.
- **1.2.1**: the score is sent after every cleared wave too (`final: false`; the server keeps the best run
  and counts only final ones as games), so a long saved run is on the leaderboard without a game over.
  The offline queue keeps the last 10 entries.
- **1.2.3: rewarded ads and consent.** The revive uses a rewarded unit ("Revive rewarded") instead of an interstitial,
  because AdMob has a separate format for rewards. An ad closed early gives nothing and the button comes back; an
  ad that cannot be loaded or shown still revives. GDPR: Google UMP asks at the start (message "Cheese Guard GDPR" in AdMob,
  EN + RU, with "Do not consent"), 2 s after the launch because the form has only 10 s to load. Where the law needs it, the
  menu has an "Ad privacy" button to change the choice. The plugin source is now in `android_plugin/`.
