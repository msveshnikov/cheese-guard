# Notes for coding agents

- Read `README.md` (tools, rebuild, test commands) and `decisions.md` first; log new choices there and
  failures in `issues.md`.
- Everything is generated: textures (`blender/scripts/make_textures.py`), models and the level JSON
  (`build_assets.py`), icons (`make_icon.py`). Change the script and re-run; never edit glTF/JSON by hand.
- UI is built in code (`scripts/hud.gd`); all text goes through `Game.t()` with EN + RU.
- After every change: `--autotest`, look at `renders/game/*.png`, then commit, export Windows/Web/Android
  and deploy to `/var/www/maxims/cheese/` (this server serves https://maxims.top/).
- Online: `scripts/net.gd` talks to `server/server.js` (service `cheese-server`, https://maxims.top/cheese-api/).
  Autotests are offline unless `--net`; never point tests at the real server (use a local copy, see README).
- Android export needs `android/build` (gitignored): run `tools/setup_android_build.sh` (see README "Android with ads").
