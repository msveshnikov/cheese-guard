# Issues and workarounds

- Godot under Xvfb renders with llvmpipe at ~2 FPS. Godot clamps the frame step at low FPS, so game
  time runs slower than wall-clock time: the autotest waits count game time (`autotest.gd: wait()`).
- `_set()` as a method name in `mouse.gd` clashed with `Object._set` → renamed to `_go()`.
- glTF importer in Blender sets roots to quaternion rotation: `make_icon.py` switches them to XYZ first.
- The server cannot reach its own public IP (maxims.top → 130.61.36.214 fails from inside), so the deploy
  was checked with `curl --resolve maxims.top:443:127.0.0.1`. No browser on the server: the live web
  page was not opened here.
- Windows export wanted 16–256 px entries in the .ico: `make_icon.py` writes all six.
