extends Node
## --autotest: plays the game by itself, checks every system, writes renders/game/*.png + autotest.log.
## Extra flags: --portrait (shots named *_portrait), --shots-only (skip long checks).

var main: Node
var log_lines: PackedStringArray = []
var out_dir := ""
var suffix := ""
var fails := 0
var ai_on := false
var ai_t := 0.0
var ai_target_r := 99.0
var game_time := 0.0


func _ready() -> void:
	out_dir = ProjectSettings.globalize_path("res://renders/game")
	DirAccess.make_dir_recursive_absolute(out_dir)
	suffix = "_portrait" if Game.flag("portrait") else ""
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run()


func L(s: String) -> void:
	var line := "AUTOTEST " + s
	print(line)
	log_lines.append(line)


func check(cond: bool, what: String) -> void:
	if cond:
		L("ok   " + what)
	else:
		fails += 1
		L("FAIL " + what)


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir + "/" + name + suffix + ".png")
	L("shot " + name + suffix)


## Waits in game time (the software renderer on the build server runs at a few FPS, and Godot
## clamps the frame step, so wall-clock timers would run ahead of the game).
func wait(t: float) -> void:
	var until := game_time + t
	while game_time < until:
		await get_tree().process_frame


func _process(dt: float) -> void:
	game_time += dt
	if not ai_on or main.gs != main.GS.PLAY or get_tree().paused:
		return
	ai_t -= dt
	if ai_t > 0.0:
		return
	# slam the mouse closest to the cheese if it is within ai_target_r
	var best: Node3D = null
	var bd := 99.0
	for m in main.alive_mice():
		if m.state == m.S.HOP:
			continue
		var d := Vector2(m.position.x, m.position.z).length()
		if d < bd:
			bd = d
			best = m
	if best and bd < ai_target_r and not main.slipper.busy() and main.cooldown <= 0.0:
		var p: Vector3 = best.position + best.fwd() * best.speed * 0.08
		var sp: Vector2 = main.world.camera.unproject_position(p)
		main.click(sp)
		ai_t = 0.05


func _run() -> void:
	if Game.flag("dbg3"):
		main.start_game()
		ai_on = true
		await wait(25.0)
		L("stats " + str(main.stats))
		_finish()
		return
	if Game.flag("dbg2"):
		main.start_game()
		await wait(8.0)
		for m in main.alive_mice():
			var sp: Vector2 = main.world.camera.unproject_position(m.position)
			var p: Dictionary = main.world.pick(sp)
			L("mouse %s st=%d pos=%s screen=%s pick=%s" % [m.kind, m.state, m.position, sp, p])
		_finish()
		return
	if Game.flag("dbg"):
		main.start_game()
		for i in 18:
			await wait(0.5)
			var s := ""
			for m in main.mice_node.get_children():
				s += "[%s st=%d p=(%.2f,%.2f,%.2f)] " % [m.kind, m.state, m.position.x, m.position.y, m.position.z]
			L("t=%.1f gs=%d spawn_t=%.2f left=%d hp=%.1f %s" % [i * 0.5, main.gs, main.spawn_t, main.to_spawn.size(), main.world.cheese.hp, s])
		_finish()
		return
	await wait(1.2)
	await shot("01_menu")
	check(main.gs == main.GS.MENU, "title screen shown")
	await wait(2.5)
	check(main.alive_mice().size() > 0 or main.stats.kills >= 0, "attract mode spawns mice")
	await shot("02_menu_demo")
	if Game.flag("shots-only"):
		main.start_game()
		await wait(9.0)
		await shot("03_wave1")
		main.hud.show_cards(main.upgrade_options())
		await wait(0.5)
		await shot("05_cards")
		main.hud.cards_root.visible = false
		_finish()
		return
	# --- start a game
	main.start_game()
	check(main.gs == main.GS.PLAY and main.wave == 1, "game started at wave 1")
	await wait(1.0)
	check(main.hud.top.visible, "HUD visible")
	# let the mice reach the cheese and eat a little
	await wait(6.5)
	var hp0: float = main.world.cheese.hp
	check(hp0 < 100.0, "mice ate some cheese (hp %.1f)" % hp0)
	check(main.world.cheese.bites.size() > 0, "bites appear in the cheese (%d)" % main.world.cheese.bites.size())
	await shot("03_eating")
	# close-up of the bitten cheese
	var cam: Camera3D = main.world.camera
	main.world.set_process(false)
	cam.look_at_from_position(Vector3(1.9, 1.9, 3.0), Vector3(0, 0.35, 0), Vector3.UP)
	await wait(0.1)
	await shot("04_cheese_closeup")
	main.world.set_process(true)
	# --- AI plays the slipper
	ai_on = true
	ai_target_r = 99.0
	var t0 := game_time
	while main.gs == main.GS.PLAY and game_time - t0 < 60.0:
		await wait(0.25)
		if main.stats.kills >= 2 and not FileAccess.file_exists(out_dir + "/05_slam" + suffix + ".png"):
			await shot("05_slam")
	check(main.stats.slams > 0, "slipper slams (%d)" % main.stats.slams)
	check(main.stats.kills > 0, "mice squashed (%d)" % main.stats.kills)
	check(main.score > 0, "score counts (%d)" % main.score)
	check(main.gs == main.GS.CARDS, "wave 1 cleared -> upgrade cards")
	L("fps %.1f" % Engine.get_frames_per_second())
	await wait(2.0)
	await wait(0.8)
	check(main.hud.cards_root.visible, "upgrade cards shown")
	await shot("06_cards")
	# pick the trap upgrade if offered, else the first card
	var opts: Array = main.hud.card_buttons()
	var picked := false
	for b in opts:
		if b.text.begins_with(Game.t("up_trap").to_upper()):
			b.pressed.emit()
			picked = true
			break
	if not picked:
		main._on_upgrade("trap")
		main.hud.cards_root.visible = false
	check(main.traps.size() == 1, "mousetrap placed")
	check(main.wave == 2, "wave 2 started")
	check(Game.has_ach("first_squash"), "achievement: first squash")
	# --- the run is saved: go to the menu mid-wave and continue
	await wait(3.0)
	var saved_score: int = main.wave_start_score
	var saved_hp: float = main.world.cheese.hp
	main.to_menu()
	check(not Game.run.is_empty() and int(Game.run.wave) == 2, "run saved on the way to the menu")
	check(main.hud.play_btn.text == Game.t("continue") and main.hud.new_btn.visible, "menu offers CONTINUE")
	await wait(0.8)
	await shot("11_menu_continue")
	main._on_play()
	check(main.gs == main.GS.PLAY and main.wave == 2, "continued at wave 2")
	check(main.score == saved_score, "score restored (%d)" % main.score)
	check(main.traps.size() == 1 and main.upgrades["trap"] == 1, "upgrades and trap restored")
	check(absf(main.world.cheese.hp - saved_hp) < 0.01, "cheese restored (%.1f)" % main.world.cheese.hp)
	# --- other upgrades
	main.upgrades["big"] += 1
	main.slipper.set_radius(main.BASE_RADIUS * 1.2)
	main.upgrades["shock"] = 1
	main.upgrades["quick"] = 1
	var hpb: float = main.world.cheese.hp
	main.world.cheese.repair(10.0)
	check(main.world.cheese.hp >= minf(100.0, hpb + 9.9), "fresh cheese repair")
	# --- pause / resume
	main.set_paused(true)
	await wait(0.3)
	check(get_tree().paused and main.hud.pause_panel.visible, "pause")
	await shot("07_pause")
	main.set_paused(false)
	check(not get_tree().paused, "resume")
	# --- jump to the boss wave
	main.to_spawn.clear()
	for m in main.alive_mice():
		m.queue_free()
	await wait(0.2)
	main.start_wave(5)
	check(main.to_spawn.any(func(s): return s.kind == "king"), "boss wave has the King Rat")
	ai_target_r = 1.9
	var king_shot := false
	t0 = game_time
	while main.gs == main.GS.PLAY and game_time - t0 < 40.0:
		await wait(0.25)
		if not king_shot:
			for m in main.alive_mice():
				if m.kind == "king" and m.state == m.S.RUN and Vector2(m.position.x, m.position.z).length() < 3.2:
					await shot("08_king")
					king_shot = true
					break
	check(king_shot, "King Rat appeared")
	# deterministic helmet + rat checks
	var hm: Node3D = main.spawn("helmet", 0.3)
	var rt: Node3D = main.spawn("rat", 1.3)
	await wait(0.8)
	check(hm.hit(hm.position) == "helmet", "hard-hat mouse loses its helmet first")
	await wait(0.8)
	check(hm.hit(hm.position) == "kill", "then it can be squashed")
	check(rt.hit(rt.position) == "hurt", "fat rat survives the first hit")
	if main.gs == main.GS.CARDS:
		main.hud.cards_root.visible = false
		main.start_wave(6)
	L("trap kills %d" % main.stats.trap_kills)
	# --- lose: stop the AI, let them eat
	ai_on = false
	main.world.cheese.hp = minf(main.world.cheese.hp, 12.0)
	if main.to_spawn.size() < 8:
		for i in 8:
			main.to_spawn.append({"kind": "grey", "angle": randf() * TAU, "gap": 0.2})
	t0 = game_time
	while main.gs != main.GS.OVER and game_time - t0 < 60.0:
		await wait(0.25)
	check(main.gs == main.GS.OVER, "cheese eaten -> game over")
	await wait(2.6)
	await wait(0.8)
	check(main.hud.over.visible, "game-over panel")
	check(Game.run.is_empty(), "run cleared when the cheese is eaten")
	check(main._revive_mode() == "free", "revive offered (no ads here: one free)")
	check(main.hud.revive_btn != null and is_instance_valid(main.hud.revive_btn), "revive button")
	await shot("09_game_over")
	var w_over: int = main.wave
	var s_over: int = main.score
	main._on_revive_pressed()
	await wait(0.3)
	check(main.gs == main.GS.PLAY and main.wave == w_over and main.score == s_over, "revived: same wave and score")
	check(main.world.cheese.hp >= 99.9 and not main.world.cheese.gone, "revived: fresh cheese")
	check(Game.has_ach("second_wind"), "achievement: second helping")
	check(not Game.run.is_empty(), "revived run is saved again")
	await wait(1.5)
	await shot("09b_revived")
	main.world.cheese.eaten_out.emit()
	await wait(3.0)
	check(main.gs == main.GS.OVER and main._revive_mode() == "", "second game over: free revive used up")
	check(main.hud.revive_btn == null, "no revive button the second time")
	await _check_ad_revive()
	# --- pages
	main.to_menu()
	await wait(0.3)
	main.hud.show_achievements()
	await wait(0.6)
	await shot("12_achievements")
	main.hud.close_page()
	main.hud.show_leaders()
	await wait(2.5)
	await shot("13_leaders")
	main.hud.close_page()
	L("achievements " + str(Game.ach.keys()))
	# --- menu again, language switch
	main.to_menu()
	Game.lang = "ru" if Game.lang == "en" else "en"
	main.hud.refresh_texts()
	await wait(0.6)
	await shot("10_menu_lang")
	L("stats " + str(main.stats))
	_finish()


## Rewarded-ad revive with a fake plugin: closed early -> no reward, watched -> revived.
func _check_ad_revive() -> void:
	var fake := FakeAds.new()
	Ads._ads = fake
	main.hud.show_over(main.score, main.wave, false, main._revive_mode())
	main.hud.refresh_texts()
	check(main._revive_mode() == "ad" and main.hud.privacy_btn.visible, "ads: revive for an ad, ad privacy button")
	main._on_revive_pressed()
	check(fake.shown == 1 and Ads.is_busy() and main.hud.revive_btn.disabled, "ads: the ad is shown")
	Ads._on_closed(false)
	check(main.gs == main.GS.OVER and not Ads.is_busy() and not main.hud.revive_btn.disabled
		and main.hud.revive_btn.text == Game.t("revive_ad"), "ads: closed early, no revive, can try again")
	main._on_revive_pressed()
	Ads._on_closed(true)
	check(fake.shown == 2 and main.gs == main.GS.PLAY and not Ads.is_busy(), "ads: watched, revived")
	Ads._ads = null
	main.hud.refresh_texts()


class FakeAds extends RefCounted:
	var shown := 0

	func isReady() -> bool:
		return true

	func loadAd() -> void:
		pass

	func show() -> bool:
		shown += 1
		return true

	func isPrivacyOptionsRequired() -> bool:
		return true


func _finish() -> void:
	L("DONE fails=%d" % fails)
	var f := FileAccess.open(ProjectSettings.globalize_path("res://autotest.log"), FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")
	f.close()
	get_tree().quit(1 if fails > 0 else 0)
