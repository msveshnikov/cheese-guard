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
- **Music**: Suno tracks made on request ("Kitchen Tiptoe" for the menu, "Slipper Panic" for play);
  downloading needs Suno credits, so the user downloads them into `assets/music/` (`menu_1.mp3`,
  `game_1.mp3`). `sfx.gd` plays any `menu_*` / `game_*` `.ogg|.mp3` it finds; without them the game is silent
  apart from effects.
