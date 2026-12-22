extends Node3D
## Game flow: title (attract mode), waves, slipper input, upgrades, traps, game over.

enum GS { MENU, PLAY, CARDS, OVER }

const MouseScript := preload("res://scripts/mouse.gd")
const BASE_RADIUS := 0.45
const BASE_COOLDOWN := 0.36

var gs := GS.MENU
var world: Node3D
var fx: Node3D
var slipper: Node3D
var hud: CanvasLayer
var mice_node: Node3D
var rng := RandomNumberGenerator.new()

var wave := 0
var score := 0
var kills := 0
var to_spawn: Array = []
var spawn_t := 0.0
var speed_mult := 1.0
var cooldown := 0.0
var queued = null
var _slam_pick: Dictionary = {}
var upgrades := {"big": 0, "quick": 0, "fresh": 0, "trap": 0, "shock": 0}
var traps: Array = []
var _trap_scene: PackedScene
var _nibble_snd_t := 0.0
var _demo_t := 0.0
var _demo_slam_t := 0.0
var _over_t := -1.0
var wave_running := false
var stats := {"slams": 0, "hits": 0, "kills": 0, "combo_max": 0, "helmets": 0, "trap_kills": 0, "bites": 0}
# the run is saved (Game.run) so it can be continued: what it had when the current wave began
var wave_start_score := 0
var wave_start_kills := 0
var wave_start_hp := 100.0
var revives := 0
var run_secs := 0.0
var _snap_t := 0.0
var _miss_streak := 0
const REVIVE_FROM_WAVE := 3


func _ready() -> void:
	rng.randomize()
	world = preload("res://scripts/world.gd").new()
	add_child(world)
	world.build()
	world.cheese.eaten_out.connect(_on_eaten_out)
	fx = preload("res://scripts/fx.gd").new()
	fx.world = world
	add_child(fx)
	mice_node = Node3D.new()
	add_child(mice_node)
	slipper = preload("res://scripts/slipper.gd").new()
	add_child(slipper)
	slipper.impact.connect(_on_impact)
	hud = preload("res://scripts/hud.gd").new()
	add_child(hud)
	hud.play_pressed.connect(_on_play)
	hud.new_game_pressed.connect(start_game)
	hud.revive_pressed.connect(_on_revive_pressed)
	hud.menu_pressed.connect(to_menu)
	hud.pause_toggled.connect(set_paused)
	hud.upgrade_chosen.connect(_on_upgrade)
	_trap_scene = load("res://assets/models/trap.glb")
	to_menu()
	if Game.flag("autotest") or Game.flag("tour"):
		var at := preload("res://scripts/autotest.gd").new()
		at.main = self
		add_child(at)


# ------------------------------------------------------------------ flow
func to_menu() -> void:
	if gs in [GS.PLAY, GS.CARDS]:
		save_run()
	get_tree().paused = false
	hud.show_pause(false)
	hud.over.visible = false
	hud.cards_root.visible = false
	_clear_board()
	gs = GS.MENU
	world.orbit = true
	hud.show_menu(true)
	slipper.visible_hover = true
	Sfx.set_music("menu")


func _on_play() -> void:
	if Game.run.is_empty():
		start_game()
	else:
		continue_game()


func _begin() -> void:
	get_tree().paused = false
	hud.show_pause(false)
	hud.over.visible = false
	_clear_board()
	hud.show_menu(false)
	world.orbit = false
	Sfx.set_music("game")
	_miss_streak = 0
	var h: int = Time.get_datetime_dict_from_system().hour
	if h < 4:
		Game.unlock("midnight")


## A new run from wave 1 (the saved one, if any, is dropped).
func start_game() -> void:
	_begin()
	score = 0
	kills = 0
	wave = 0
	revives = 0
	run_secs = 0.0
	for k in stats:
		stats[k] = 0
	for k in upgrades:
		upgrades[k] = 0
	slipper.set_radius(BASE_RADIUS)
	hud.set_score(0)
	gs = GS.PLAY
	start_wave(1)


## Goes on with the saved run: the wave that was being played starts again with the cheese as it was,
## and the score it had when that wave began (or the upgrade cards, if the wave was already cleared).
func continue_game() -> void:
	var r: Dictionary = Game.run
	_begin()
	score = int(r.get("score", 0))
	kills = int(r.get("kills", 0))
	revives = int(r.get("revives", 0))
	run_secs = float(r.get("secs", 0.0))
	var st: Dictionary = r.get("stats", {})
	for k in stats:
		stats[k] = int(st.get(k, 0))
	var up: Dictionary = r.get("upgrades", {})
	for k in upgrades:
		upgrades[k] = int(up.get(k, 0))
	slipper.set_radius(BASE_RADIUS * pow(1.2, upgrades["big"]))
	for i in upgrades["trap"]:
		add_trap()
	world.cheese.set_state(r.get("cheese", {}))
	hud.hp_shown = world.cheese.hp / world.cheese.MAX_HP
	hud.set_score(score)
	var w := maxi(1, int(r.get("wave", 1)))
	if r.get("cards", false):
		wave = w
		gs = GS.CARDS
		_update_hud()
		var opts := upgrade_options()
		if opts.is_empty():
			start_wave(wave + 1)
		else:
			hud.show_cards(opts)
	else:
		gs = GS.PLAY
		start_wave(w)


## What is needed to continue the run later (see continue_game).
func snapshot() -> Dictionary:
	var cards := gs == GS.CARDS
	return {
		"wave": wave, "cards": cards,
		"score": score if cards else wave_start_score,
		"kills": kills if cards else wave_start_kills,
		"cheese": world.cheese.get_state(), "upgrades": upgrades.duplicate(),
		"revives": revives, "secs": run_secs, "stats": stats.duplicate(),
	}


func save_run() -> void:
	if gs not in [GS.PLAY, GS.CARDS] or wave < 1 or world.cheese.gone:
		return
	Game.run = snapshot()
	Game.save()


func _clear_board() -> void:
	for m in mice_node.get_children():
		m.queue_free()
	for t in traps:
		t.node.queue_free()
	traps.clear()
	fx.clear_all()
	to_spawn.clear()
	world.cheese.reset()
	hud.set_hp(1.0)
	hud.hp_shown = 1.0
	_over_t = -1.0
	wave_running = false
	queued = null


func start_wave(n: int) -> void:
	wave = n
	wave_start_score = score
	wave_start_kills = kills
	wave_start_hp = world.cheese.hp
	for w in [5, 10, 20, 30, 50]:
		if n >= w:
			Game.unlock("wave%d" % w)
	to_spawn = make_wave(n)
	speed_mult = minf(1.45, 1.0 + 0.035 * (n - 1))
	spawn_t = 1.7
	wave_running = true
	gs = GS.PLAY
	var boss := n % 5 == 0
	hud.show_banner(Game.t("wave_big") % n, Game.t("boss_wave") if boss else "", 1.1)
	Sfx.play("fanfare", -6.0)
	if boss:
		Sfx.play("alert", -6.0)
	_update_hud()
	save_run()


func make_wave(n: int) -> Array:
	var out: Array = []
	var count := mini(5 + n * 3, 70)
	var gap := maxf(0.26, 1.45 * pow(0.9, n - 1))
	var i := 0
	while i < count:
		var a := rng.randf() * TAU
		if n >= 3 and rng.randf() < 0.22:
			var pack := rng.randi_range(3, 5)
			var kind := _pick_kind(n)
			for j in pack:
				out.append({"kind": kind, "angle": a + rng.randf_range(-0.22, 0.22), "gap": 0.16})
			out[-1]["gap"] = gap * 1.8
			i += pack
		else:
			out.append({"kind": _pick_kind(n), "angle": a, "gap": gap * rng.randf_range(0.7, 1.3)})
			i += 1
	if n % 5 == 0:
		for b in n / 5:
			out.insert(mini(out.size(), out.size() / 3 + b * 4), {"kind": "king", "angle": rng.randf() * TAU, "gap": 2.0})
	return out


func _pick_kind(n: int) -> String:
	var w := {"grey": 1.0}
	if n >= 2:
		w["runner"] = 0.2 + 0.04 * n
	if n >= 3:
		w["helmet"] = 0.15 + 0.03 * n
	if n >= 4:
		w["rat"] = 0.1 + 0.03 * n
	var tot := 0.0
	for k in w:
		tot += w[k]
	var r := rng.randf() * tot
	for k in w:
		r -= w[k]
		if r <= 0.0:
			return k
	return "grey"


func spawn(kind: String, angle: float) -> Node3D:
	var m: Node3D = MouseScript.new()
	mice_node.add_child(m)
	m.setup(kind, world, angle, speed_mult, self)
	return m


func alive_mice() -> Array:
	var out: Array = []
	for m in mice_node.get_children():
		if m.alive():
			out.append(m)
	return out


# ------------------------------------------------------------------ input
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_ESCAPE, KEY_P] and gs in [GS.PLAY, GS.CARDS]:
			set_paused(not get_tree().paused)
		return
	if get_tree().paused:
		return
	if e is InputEventMouseMotion and gs == GS.PLAY:
		var p: Dictionary = world.pick(e.position)
		if not p.is_empty():
			slipper.set_aim(p.pos, p.on)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		click(e.position)


func click(screen: Vector2) -> void:
	if gs != GS.PLAY or get_tree().paused:
		return
	var p: Dictionary = world.pick(screen)
	if p.is_empty() or p.on == "off":
		return
	if slipper.busy() or cooldown > 0.0:
		queued = p
		return
	_slam(p)


func _slam(p: Dictionary) -> void:
	_slam_pick = p
	slipper.slam(p.pos, p.on)
	cooldown = BASE_COOLDOWN * pow(0.8, upgrades["quick"])
	queued = null
	if gs == GS.PLAY:
		stats.slams += 1


func set_paused(v: bool) -> void:
	if gs == GS.MENU or gs == GS.OVER:
		v = false
	get_tree().paused = v
	hud.show_pause(v)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST]:
		if gs in [GS.PLAY, GS.CARDS]:
			save_run()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and gs == GS.PLAY and not Game.flag("autotest") and not Ads.is_busy():
		set_paused(true)


# ------------------------------------------------------------------ slam
func _on_impact(pos: Vector3, on: String) -> void:
	world.add_shake(0.14)
	fx.dust_ring(pos, slipper.radius)
	fx.impact_flash(pos, slipper.radius)
	if gs == GS.PLAY:
		if on == "prop" and Game.add_total("china") >= 25:
			Game.unlock("china_shop")
		elif on == "cheese" and Game.add_total("cheese_slaps") >= 25:
			Game.unlock("cheese_slap")
	match on:
		"plate":
			Sfx.play("plate_%d" % rng.randi_range(0, 1), -4.0, rng.randf_range(0.9, 1.05))
		"prop":
			Sfx.play("plate_%d" % rng.randi_range(0, 1), -2.0, rng.randf_range(0.7, 0.85))
		"cheese":
			Sfx.play("soft", -2.0, 0.8)
			fx.crumb_burst(pos + Vector3(0, 0.03, 0), 6)
		_:
			Sfx.thud()
	var hit_list: Array = []
	var stun_list: Array = []
	var shock_r: float = slipper.radius * (1.8 + 0.45 * upgrades["shock"]) if upgrades["shock"] > 0 else 0.0
	# landing on top of the cheese also counts at the floor point the player aimed at
	# (mice gnawing behind the cheese are hidden by it and only show as silhouettes)
	var gp: Vector3 = _slam_pick.get("ground", pos) if on in ["cheese", "prop"] else pos
	_slam_pick = {}
	for m in alive_mice():
		var d := minf(Vector2(m.position.x - pos.x, m.position.z - pos.z).length(),
				Vector2(m.position.x - gp.x, m.position.z - gp.z).length())
		if d < slipper.radius + m.radius * 0.6:
			hit_list.append(m)
		elif d < shock_r:
			stun_list.append(m)
	if Game.flag("dbg3"):
		var dd := 99.0
		for m in alive_mice():
			dd = minf(dd, Vector2(m.position.x - pos.x, m.position.z - pos.z).length())
		print("AUTOTEST impact %s on=%s nearest=%.2f hits=%d" % [pos, on, dd, hit_list.size()])
	var n_kill := 0
	var results: Array = []
	for m in hit_list:
		var r: String = m.hit(pos)
		results.append([m, r])
		if r == "kill":
			n_kill += 1
	if not hit_list.is_empty():
		Sfx.play_var("squish", -2.0, 0.1)
		Sfx.play_var("squeak%d" % rng.randi_range(0, 2), -6.0, 0.2)
	for m in stun_list:
		m.hit(pos, true)
	if shock_r > 0.0:
		fx.dust_ring(pos, shock_r, Color(1.0, 0.9, 0.5, 0.45))
	if gs != GS.PLAY:
		return
	stats.hits += hit_list.size()
	if hit_list.is_empty() and stun_list.is_empty():
		_miss_streak += 1
		if _miss_streak >= 10:
			Game.unlock("whiff")
	else:
		_miss_streak = 0
	var mult := maxi(1, n_kill)
	for pair in results:
		var m: Node3D = pair[0]
		var r: String = pair[1]
		if r == "kill":
			var pts: int = m.k["score"] * mult
			score += pts
			_count_kill(m)
			fx.float_text(m.position, "+%d" % pts, Color(1, 0.95, 0.6), 56)
		elif r == "helmet":
			Sfx.play("clang", -4.0)
			stats.helmets += 1
			Game.add_total("helmets")
			Game.unlock("clang")
			fx.float_text(m.position, Game.t("helmet_off"), Color(1, 0.85, 0.3), 48)
	if n_kill >= 2:
		var key := "double" if n_kill == 2 else ("triple" if n_kill == 3 else "mega")
		fx.float_text(pos + Vector3(0, 0.5, 0), Game.t(key), Color(1.0, 0.55, 0.2), 80, 1.3)
		Sfx.play("found", -4.0, 1.0 + 0.1 * n_kill)
		world.add_shake(0.1)
		stats.combo_max = maxi(stats.combo_max, n_kill)
		for pair in [[2, "double"], [3, "triple"], [4, "mega"], [5, "penta"]]:
			if n_kill >= pair[0]:
				Game.unlock(pair[1])
	if n_kill > 0:
		_score_changed()
	_update_hud()


func _count_kill(m: Node3D) -> void:
	kills += 1
	stats.kills += 1
	var total := Game.add_total("kills")
	Game.unlock("first_squash")
	for pair in [[100, "mice100"], [1000, "mice1000"], [10000, "mice10000"]]:
		if total >= pair[0]:
			Game.unlock(pair[1])
	if m.kind == "king":
		Game.unlock("king")
		if Game.add_total("kings") >= 5:
			Game.unlock("kings5")


func _score_changed() -> void:
	hud.set_score(score)
	for pair in [[10000, "score10k"], [50000, "score50k"], [250000, "score250k"]]:
		if score >= pair[0]:
			Game.unlock(pair[1])


func on_nibble(m: Node3D) -> void:
	stats.bites += 1
	fx.crumb_burst(m.mouth_point(m.position.y + 0.1 * m.sc), 2, Color(1.0, 0.85, 0.45), 0.5)
	if _nibble_snd_t <= 0.0:
		_nibble_snd_t = 0.09
		Sfx.play_var("nibble", -8.0, 0.2)


# ------------------------------------------------------------------ upgrades
func upgrade_options() -> Array:
	var all: Array = []
	if upgrades["big"] < 4:
		all.append({"id": "big", "level": upgrades["big"]})
	if upgrades["quick"] < 4:
		all.append({"id": "quick", "level": upgrades["quick"]})
	if world.cheese.hp < 88.0:
		all.append({"id": "fresh", "level": 0})
	if upgrades["trap"] < 5:
		all.append({"id": "trap", "level": upgrades["trap"]})
	if upgrades["shock"] < 3:
		all.append({"id": "shock", "level": upgrades["shock"]})
	var out: Array = []
	while out.size() < 3 and not all.is_empty():
		out.append(all.pop_at(rng.randi() % all.size()))
	return out


func _on_upgrade(id: String) -> void:
	upgrades[id] += 1
	match id:
		"big":
			slipper.set_radius(BASE_RADIUS * pow(1.2, upgrades["big"]))
		"fresh":
			world.cheese.repair(35.0)
			fx.crumb_burst(Vector3(0, 0.9, 0), 14, Color(1, 0.9, 0.5), 1.2)
		"trap":
			add_trap()
			if traps.size() >= 5:
				Game.unlock("trap_house")
	if upgrades["big"] >= 4 or upgrades["quick"] >= 4:
		Game.unlock("fully_loaded")
	start_wave(wave + 1)


func add_trap() -> void:
	var pos := Vector3.ZERO
	for i in 40:
		var a := rng.randf() * TAU
		pos = world.rim_point(a, -rng.randf_range(1.2, 2.4)) + Vector3(0, 0.005, 0)
		var ok := Vector2(pos.x, pos.z).length() > 2.2
		for t in traps:
			if t.node.position.distance_to(pos) < 1.0:
				ok = false
		for ob in world.obstacles:
			if Vector2(pos.x - ob[0], pos.z - ob[1]).length() < ob[2] + 0.5:
				ok = false
		if ok:
			break
	var n: Node3D = _trap_scene.instantiate()
	n.position = pos
	n.rotation.y = rng.randf() * TAU
	n.scale = Vector3.ONE * 1.6
	add_child(n)
	var bar: Node3D = n.find_child("bar", true, false)
	traps.append({"node": n, "bar": bar, "armed": true, "t": 0.0})
	fx.puff(pos + Vector3(0, 0.05, 0), 1.0)
	Sfx.play("pop", -4.0)


func _update_traps(dt: float) -> void:
	for t in traps:
		if not t.armed:
			t.t -= dt
			if t.t <= 0.0:
				t.armed = true
				if t.bar:
					t.bar.create_tween().tween_property(t.bar, "rotation:x", 0.0, 0.3)
			continue
		for m in alive_mice():
			if m.state == m.S.HOP:
				continue
			var d := Vector2(m.position.x - t.node.position.x, m.position.z - t.node.position.z).length()
			if d < 0.3 + m.radius * 0.4:
				t.armed = false
				t.t = 5.0
				if t.bar:
					t.bar.create_tween().tween_property(t.bar, "rotation:x", -PI, 0.06)
				m.trap_kill()
				Sfx.play("snap", -2.0)
				world.add_shake(0.05)
				fx.float_text(m.position, Game.t("snap"), Color(1, 0.8, 0.5), 50)
				if gs == GS.PLAY:
					var pts: int = m.k["score"]
					score += pts
					_count_kill(m)
					stats.trap_kills += 1
					if Game.add_total("trap_kills") >= 10:
						Game.unlock("trapper")
					_score_changed()
				break


# ------------------------------------------------------------------ loop
func _process(dt: float) -> void:
	_nibble_snd_t -= dt
	cooldown -= dt
	if queued != null and not slipper.busy() and cooldown <= 0.0 and gs == GS.PLAY:
		_slam(queued)
	_separate()
	_update_traps(dt)
	hud.set_hp(world.cheese.hp / world.cheese.MAX_HP)
	match gs:
		GS.MENU:
			_demo(dt)
		GS.PLAY:
			run_secs += dt
			_snap_t += dt
			if _snap_t > 5.0:
				_snap_t = 0.0
				save_run()
			if wave_running:
				spawn_t -= dt
				while not to_spawn.is_empty() and spawn_t <= 0.0:
					var s: Dictionary = to_spawn.pop_front()
					spawn(s.kind, s.angle)
					spawn_t += s.gap
				if to_spawn.is_empty() and alive_mice().is_empty() and not world.cheese.gone:
					_wave_cleared()
				_update_hud()
		GS.OVER:
			if _over_t >= 0.0:
				_over_t -= dt
				if _over_t < 0.0:
					hud.show_over(score, wave, _new_best, _revive_mode(), _ranks)
					Sfx.play("defeat", -4.0)


var _new_best := false
var _ranks := {}


func _update_hud() -> void:
	hud.set_wave(wave, to_spawn.size() + alive_mice().size())


func _wave_cleared() -> void:
	wave_running = false
	gs = GS.CARDS
	var bonus := int(world.cheese.hp) * wave
	score += bonus
	_score_changed()
	if wave >= 3 and world.cheese.hp >= wave_start_hp - 0.001:
		Game.unlock("untouched")
		if wave % 5 == 0:
			Game.unlock("boss_clean")
	if world.cheese.hp < 5.0:
		Game.unlock("last_crumb")
	save_run()
	# the run goes to the leaderboard after every cleared wave (the server keeps each player's best),
	# so a long saved run shows up without waiting for a game over
	_submit(false)
	hud.show_banner(Game.t("cleared"), Game.t("bonus") % bonus, 1.0)
	Sfx.play("victory", -6.0)
	get_tree().create_timer(1.7).timeout.connect(func():
		if gs == GS.CARDS:
			var opts := upgrade_options()
			if opts.is_empty():
				start_wave(wave + 1)
			else:
				hud.show_cards(opts))


func _on_eaten_out() -> void:
	if gs == GS.MENU:
		world.cheese.reset()
		return
	gs = GS.OVER
	wave_running = false
	to_spawn.clear()
	world.cheese.crumble()
	fx.crumb_burst(Vector3(0, 0.5, 0), 30, Color(1, 0.85, 0.45), 1.4)
	Sfx.play("crumble", -2.0)
	Sfx.play("sad", -4.0)
	hud.cards_root.visible = false
	_new_best = Game.record(score, wave)
	# the run is over unless the player brings the cheese back (revive)
	Game.run = {}
	Game.save()
	_ranks = {}
	_submit(true)
	_over_t = 1.8


## Sends the run's score; `final` = the cheese was eaten (only those count as games played on the server).
func _submit(final: bool) -> void:
	Net.submit({"score": score, "wave": wave, "kills": kills, "revives": revives, "secs": int(run_secs), "final": final},
		func(ok: bool, d: Dictionary):
			if ok and final and gs == GS.OVER:
				_ranks = d
				if hud.over.visible:
					hud.set_over_ranks(d))


## "ad": an ad brings the cheese back (Android); "free": one free revive per run where there are no ads;
## "": no revive (early waves, or the free one is used up).
func _revive_mode() -> String:
	if wave < REVIVE_FROM_WAVE:
		return ""
	if Ads.available():
		return "ad"
	return "free" if revives == 0 else ""


func _on_revive_pressed() -> void:
	if gs != GS.OVER or _revive_mode() == "":
		return
	hud.set_revive_waiting(true)
	Ads.show_for_reward(revive, hud.set_revive_waiting.bind(false))   # closed early: the button is back


## A fresh wedge after the cheese was eaten: the same wave starts again, score and upgrades stay.
func revive() -> void:
	if gs != GS.OVER:
		return
	hud.set_revive_waiting(false)
	hud.over.visible = false
	_over_t = -1.0
	revives += 1
	Game.add_total("revives")
	Game.unlock("second_wind")
	for m in mice_node.get_children():
		fx.puff(m.position + Vector3(0, 0.1, 0), 0.8)
		m.queue_free()
	world.cheese.reset()
	hud.hp_shown = 0.0
	fx.crumb_burst(Vector3(0, 0.9, 0), 24, Color(1, 0.9, 0.5), 1.4)
	Sfx.play("unlock", -2.0)
	gs = GS.PLAY
	_miss_streak = 0
	start_wave(wave)
	hud.show_banner(Game.t("cheese_back"), Game.t("wave_big") % wave, 1.2)


func _separate() -> void:
	var ms := alive_mice()
	var n := ms.size()
	for i in n:
		var a: Node3D = ms[i]
		for j in range(i + 1, n):
			var b: Node3D = ms[j]
			var d := Vector2(b.position.x - a.position.x, b.position.z - a.position.z)
			var minr: float = (a.radius + b.radius) * 0.8
			var l := d.length()
			if l < minr and l > 0.0001:
				var push := d / l * (minr - l) * 0.5
				var ae: bool = a.eating()
				var be: bool = b.eating()
				if not ae:
					a.position.x -= push.x * (2.0 if be else 1.0)
					a.position.z -= push.y * (2.0 if be else 1.0)
				if not be:
					b.position.x += push.x * (2.0 if ae else 1.0)
					b.position.z += push.y * (2.0 if ae else 1.0)


## Title screen attract mode: mice come, the slipper swats them by itself.
func _demo(dt: float) -> void:
	_demo_t -= dt
	_demo_slam_t -= dt
	var ms := alive_mice()
	if _demo_t <= 0.0 and ms.size() < 5:
		_demo_t = rng.randf_range(0.8, 1.8)
		var kinds := ["grey", "grey", "runner", "helmet", "rat"]
		spawn(kinds[rng.randi() % kinds.size()], rng.randf() * TAU)
	var best: Node3D = null
	var bd := 99.0
	for m in ms:
		var d := Vector2(m.position.x, m.position.z).length()
		if m.state != m.S.HOP and d < bd:
			bd = d
			best = m
	if best:
		slipper.set_aim(best.position, "table")
		if bd < 2.7 and _demo_slam_t <= 0.0 and not slipper.busy():
			_demo_slam_t = 0.7
			slipper.slam(best.position + best.fwd() * best.speed * 0.07, "table")
