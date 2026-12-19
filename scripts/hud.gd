extends CanvasLayer
## All UI, built in code: HUD, title menu, upgrade cards, pause and game-over panels.

signal play_pressed
signal menu_pressed
signal pause_toggled(paused: bool)
signal upgrade_chosen(id: String)
signal settings_changed

const C_DARK := Color(0.23, 0.13, 0.07, 0.86)
const C_EDGE := Color(1.0, 0.82, 0.35)
const C_TEXT := Color(1.0, 0.97, 0.9)
const C_BTN := Color(0.96, 0.62, 0.12)
const C_BTN_H := Color(1.0, 0.72, 0.22)

var font: Font
var root: Control
var top: Control
var wave_lbl: Label
var left_lbl: Label
var score_lbl: Label
var bar: Control
var pause_btn: Button
var banner: Label
var sub_banner: Label
var menu: Control
var title_lbl: Label
var sub_lbl: Label
var best_lbl: Label
var how_lbl: Label
var play_btn: Button
var lang_btn: Button
var sound_btn: Button
var music_btn: Button
var credits_lbl: Label
var cards_root: Control
var cards_title: Label
var cards_box: BoxContainer
var over: Control
var over_box: VBoxContainer
var pause_panel: Control
var hp_frac := 1.0
var hp_shown := 1.0
var _hp_flash := 0.0


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = load("res://assets/fonts/Rubik.ttf")
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 26
	root.theme = th
	add_child(root)
	_build_top()
	_build_banner()
	_build_menu()
	_build_cards()
	_build_over()
	_build_pause()
	get_viewport().size_changed.connect(_layout)
	_layout()
	refresh_texts()


# ------------------------------------------------------------------ kit
func _style(bg: Color, edge := Color(0, 0, 0, 0), radius := 18, border := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = edge
	s.set_border_width_all(border)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.shadow_color = Color(0, 0, 0, 0.25)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 3)
	return s


func _label(text: String, size := 26, col := C_TEXT, outline := 8) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.04))
	l.add_theme_constant_override("outline_size", outline)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, size := 30, bg := C_BTN, bgh := C_BTN_H) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color(0.3, 0.13, 0.02))
	b.add_theme_color_override("font_hover_color", Color(0.3, 0.13, 0.02))
	b.add_theme_color_override("font_pressed_color", Color(0.3, 0.13, 0.02))
	b.add_theme_color_override("font_focus_color", Color(0.3, 0.13, 0.02))
	b.add_theme_stylebox_override("normal", _style(bg, Color(1, 0.95, 0.75), 22, 3))
	b.add_theme_stylebox_override("hover", _style(bgh, Color(1, 1, 0.85), 22, 3))
	b.add_theme_stylebox_override("pressed", _style(bg.darkened(0.15), Color(1, 0.95, 0.75), 22, 3))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_entered.connect(func(): Sfx.play("hover", -16.0))
	return b


func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(C_DARK, C_EDGE, 26, 3))
	return p


func _center(c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(c)
	return cc


# ------------------------------------------------------------------ HUD
func _build_top() -> void:
	top = Control.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 70
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	var lp := _panel()
	lp.position = Vector2(12, 10)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", -4)
	wave_lbl = _label("", 26)
	wave_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	left_lbl = _label("", 18, Color(1, 0.85, 0.6), 6)
	left_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lv.add_child(wave_lbl)
	lv.add_child(left_lbl)
	lp.add_child(lv)
	lp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(lp)
	bar = Control.new()
	bar.custom_minimum_size = Vector2(360, 50)
	bar.size = bar.custom_minimum_size
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(_draw_bar)
	top.add_child(bar)
	score_lbl = _label("0", 34)
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(score_lbl)
	pause_btn = _button("II", 26, Color(1, 0.9, 0.7), Color(1, 0.95, 0.85))
	pause_btn.custom_minimum_size = Vector2(60, 56)
	pause_btn.pressed.connect(func():
		Sfx.play("click", -6.0)
		pause_toggled.emit(not pause_panel.visible))
	top.add_child(pause_btn)
	top.visible = false


func _draw_bar() -> void:
	var w := bar.size.x
	var h := bar.size.y
	var r := Rect2(Vector2(h * 0.9, 8), Vector2(w - h * 0.9, h - 16))
	bar.draw_style_box(_style(Color(0.2, 0.1, 0.05, 0.85), Color(1, 0.9, 0.6), 14, 3), r)
	var inner := r.grow(-6)
	var f := clampf(hp_shown, 0.0, 1.0)
	if f > 0.0:
		var fill := Rect2(inner.position, Vector2(inner.size.x * f, inner.size.y))
		var col := Color(1.0, 0.82, 0.25).lerp(Color(1, 0.4, 0.25), clampf((0.35 - f) / 0.35, 0.0, 1.0))
		if _hp_flash > 0.0:
			col = col.lerp(Color(1, 1, 1), _hp_flash * 0.6)
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(8)
		bar.draw_style_box(sb, fill)
		# cheese holes in the fill
		var hx := [0.08, 0.22, 0.37, 0.5, 0.64, 0.78, 0.9]
		for i in hx.size():
			var x: float = inner.position.x + inner.size.x * hx[i]
			if x < fill.end.x - 6:
				var y := inner.position.y + inner.size.y * (0.35 if i % 2 == 0 else 0.65)
				bar.draw_circle(Vector2(x, y), inner.size.y * (0.16 + 0.06 * (i % 3)), col.darkened(0.18))
	var txt := "%d%%" % int(ceil(f * 100.0))
	bar.draw_string_outline(font, Vector2(r.position.x, r.position.y + r.size.y * 0.72), txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, 6, Color(0.25, 0.12, 0.04))
	bar.draw_string(font, Vector2(r.position.x, r.position.y + r.size.y * 0.72), txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, C_TEXT)
	# cheese wedge icon
	var s := h * 0.9
	var pts := PackedVector2Array([Vector2(2, s * 0.78), Vector2(s * 0.95, s * 0.78), Vector2(s * 0.95, s * 0.34), Vector2(s * 0.3, s * 0.12)])
	bar.draw_colored_polygon(pts, Color(1.0, 0.8, 0.25))
	bar.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.45, 0.25, 0.05), 3.0)
	bar.draw_circle(Vector2(s * 0.45, s * 0.55), s * 0.08, Color(0.85, 0.6, 0.1))
	bar.draw_circle(Vector2(s * 0.72, s * 0.48), s * 0.06, Color(0.85, 0.6, 0.1))
	bar.draw_circle(Vector2(s * 0.68, s * 0.68), s * 0.05, Color(0.85, 0.6, 0.1))


func set_hp(f: float) -> void:
	if f < hp_frac - 0.0001:
		_hp_flash = 1.0
	hp_frac = f


func set_wave(n: int, left: int) -> void:
	wave_lbl.text = Game.t("wave") % n
	left_lbl.text = Game.t("mice_left") % left


func set_score(s: int) -> void:
	score_lbl.text = str(s)
	var tw := score_lbl.create_tween()
	score_lbl.pivot_offset = score_lbl.size * Vector2(1, 0.5)
	tw.tween_property(score_lbl, "scale", Vector2.ONE * 1.18, 0.05)
	tw.tween_property(score_lbl, "scale", Vector2.ONE, 0.15)


func _process(dt: float) -> void:
	hp_shown = move_toward(hp_shown, hp_frac, dt * 0.8)
	_hp_flash = maxf(0.0, _hp_flash - dt * 4.0)
	if bar.visible and top.visible:
		bar.queue_redraw()


# ------------------------------------------------------------------ banner
func _build_banner() -> void:
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner = _label("", 76, Color(1, 0.88, 0.3), 16)
	sub_banner = _label("", 30, C_TEXT, 10)
	v.add_child(banner)
	v.add_child(sub_banner)
	var cc := _center(v)
	root.add_child(cc)
	banner.modulate.a = 0.0
	sub_banner.modulate.a = 0.0


func show_banner(text: String, sub := "", dur := 1.6) -> void:
	banner.text = text
	sub_banner.text = sub
	for l in [banner, sub_banner]:
		var tw: Tween = l.create_tween()
		l.modulate.a = 0.0
		l.pivot_offset = l.size * 0.5
		l.scale = Vector2.ONE * 0.6
		tw.set_parallel(true)
		tw.tween_property(l, "modulate:a", 1.0, 0.15)
		tw.tween_property(l, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.chain().tween_interval(dur)
		tw.chain().tween_property(l, "modulate:a", 0.0, 0.3)


# ------------------------------------------------------------------ menu
func _build_menu() -> void:
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(menu)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	title_lbl = _label("", 92, Color(1.0, 0.85, 0.25), 22)
	sub_lbl = _label("", 28, C_TEXT, 10)
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.custom_minimum_size = Vector2(600, 0)
	play_btn = _button("", 44)
	play_btn.custom_minimum_size = Vector2(320, 92)
	play_btn.pressed.connect(func():
		Sfx.play("confirm", -4.0)
		play_pressed.emit())
	best_lbl = _label("", 24, Color(1, 0.88, 0.6), 8)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	lang_btn = _button("", 22, Color(1, 0.9, 0.7), Color(1, 0.95, 0.85))
	sound_btn = _button("", 22, Color(1, 0.9, 0.7), Color(1, 0.95, 0.85))
	music_btn = _button("", 22, Color(1, 0.9, 0.7), Color(1, 0.95, 0.85))
	for b in [lang_btn, sound_btn, music_btn]:
		b.custom_minimum_size = Vector2(170, 52)
		row.add_child(b)
	lang_btn.pressed.connect(func():
		Game.lang = "en" if Game.lang == "ru" else "ru"
		Game.save()
		Sfx.play("toggle", -6.0)
		refresh_texts()
		settings_changed.emit())
	sound_btn.pressed.connect(func():
		Game.sound_on = not Game.sound_on
		Game.save()
		Sfx.play("toggle", -6.0)
		refresh_texts())
	music_btn.pressed.connect(func():
		Game.music_on = not Game.music_on
		Game.save()
		Sfx.play("toggle", -6.0)
		Sfx.refresh_music()
		refresh_texts())
	how_lbl = _label("", 21, Color(1, 0.95, 0.85), 7)
	how_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how_lbl.custom_minimum_size = Vector2(560, 0)
	var pc := CenterContainer.new()
	pc.add_child(play_btn)
	for c in [title_lbl, sub_lbl, pc, best_lbl, row, how_lbl]:
		v.add_child(c)
	var cc := _center(v)
	menu.add_child(cc)
	credits_lbl = _label("", 16, Color(1, 0.95, 0.85, 0.8), 5)
	credits_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	credits_lbl.offset_top = -34
	credits_lbl.offset_bottom = -8
	menu.add_child(credits_lbl)
	var tw := title_lbl.create_tween().set_loops()
	tw.tween_property(title_lbl, "rotation", 0.025, 1.2).set_trans(Tween.TRANS_SINE)
	tw.tween_property(title_lbl, "rotation", -0.025, 1.2).set_trans(Tween.TRANS_SINE)


func refresh_texts() -> void:
	title_lbl.text = Game.t("title")
	sub_lbl.text = Game.t("subtitle")
	play_btn.text = Game.t("play")
	best_lbl.text = Game.t("best") % [Game.best_score, Game.best_wave]
	best_lbl.visible = Game.best_score > 0
	lang_btn.text = Game.t("lang")
	sound_btn.text = Game.t("sound") % Game.t("on" if Game.sound_on else "off")
	music_btn.text = Game.t("music") % Game.t("on" if Game.music_on else "off")
	how_lbl.text = Game.t("how")
	credits_lbl.text = Game.t("credits")
	_layout()


func show_menu(v: bool) -> void:
	menu.visible = v
	top.visible = not v
	if v:
		refresh_texts()
		title_lbl.pivot_offset = title_lbl.size * 0.5


# ------------------------------------------------------------------ upgrade cards
func _build_cards() -> void:
	cards_root = ColorRect.new()
	(cards_root as ColorRect).color = Color(0.1, 0.05, 0.02, 0.45)
	cards_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cards_root)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	cards_title = _label("", 46, Color(1, 0.88, 0.3), 14)
	cards_box = BoxContainer.new()
	cards_box.add_theme_constant_override("separation", 18)
	cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(cards_title)
	v.add_child(cards_box)
	cards_root.add_child(_center(v))
	cards_root.visible = false


const CARD_COL := {
	"big": Color(0.95, 0.45, 0.12), "quick": Color(0.25, 0.65, 0.95),
	"fresh": Color(0.98, 0.75, 0.1), "trap": Color(0.85, 0.25, 0.25),
	"shock": Color(0.6, 0.35, 0.95),
}


func show_cards(opts: Array) -> void:
	for c in cards_box.get_children():
		c.queue_free()
	cards_title.text = Game.t("pick")
	var portrait := root.size.x < root.size.y
	cards_box.vertical = portrait
	for o in opts:
		var b := _button("", 24, Color(1.0, 0.93, 0.75), Color(1, 0.97, 0.85))
		b.custom_minimum_size = Vector2(250, 200) if not portrait else Vector2(460, 140)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var lvl := ""
		if o.get("level", 0) > 0:
			lvl = "\n(" + (Game.t("level") % (o["level"] + 1)) + ")"
		var acc: Color = CARD_COL.get(o["id"], Color(0.9, 0.5, 0.1))
		b.add_theme_stylebox_override("normal", _style(Color(1.0, 0.94, 0.78), acc, 22, 5))
		b.add_theme_stylebox_override("hover", _style(Color(1, 0.98, 0.88), acc.lightened(0.3), 22, 6))
		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 14
		box.offset_right = -14
		box.offset_top = 12
		box.offset_bottom = -12
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 8)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var head := _label(Game.t("up_" + o["id"]).to_upper(), 30, acc.lightened(0.15), 9)
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var desc := _label(Game.t("up_" + o["id"] + "_d") + lvl, 22, Color(0.32, 0.16, 0.04), 0)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(head)
		box.add_child(desc)
		b.add_child(box)
		var id: String = o["id"]
		b.pressed.connect(func():
			Sfx.play("unlock", -4.0)
			cards_root.visible = false
			upgrade_chosen.emit(id))
		cards_box.add_child(b)
		b.scale = Vector2.ONE * 0.5
		b.pivot_offset = b.custom_minimum_size * 0.5
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	cards_root.visible = true


func card_buttons() -> Array:
	return cards_box.get_children()


# ------------------------------------------------------------------ game over / pause
func _build_over() -> void:
	over = ColorRect.new()
	(over as ColorRect).color = Color(0.1, 0.05, 0.02, 0.5)
	over.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(over)
	var p := _panel()
	over_box = VBoxContainer.new()
	over_box.add_theme_constant_override("separation", 14)
	p.add_child(over_box)
	over.add_child(_center(p))
	over.visible = false


func show_over(score: int, wave: int, new_best: bool) -> void:
	for c in over_box.get_children():
		c.queue_free()
	over_box.add_child(_label(Game.t("over"), 46, Color(1, 0.85, 0.3), 14))
	if new_best:
		over_box.add_child(_label(Game.t("new_best"), 30, Color(0.6, 1.0, 0.5), 10))
	over_box.add_child(_label(Game.t("over_score") % score, 36))
	over_box.add_child(_label(Game.t("over_wave") % wave, 24, Color(1, 0.9, 0.7), 8))
	over_box.add_child(_label(Game.t("best") % [Game.best_score, Game.best_wave], 22, Color(1, 0.85, 0.6), 7))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	var a := _button(Game.t("retry"), 30)
	a.custom_minimum_size = Vector2(240, 72)
	a.pressed.connect(func():
		Sfx.play("confirm", -4.0)
		over.visible = false
		play_pressed.emit())
	var m := _button(Game.t("menu"), 26, Color(1, 0.9, 0.7), Color(1, 0.95, 0.85))
	m.custom_minimum_size = Vector2(170, 72)
	m.pressed.connect(func():
		Sfx.play("back", -4.0)
		over.visible = false
		menu_pressed.emit())
	row.add_child(a)
	row.add_child(m)
	over_box.add_child(row)
	over.visible = true
	over.modulate.a = 0.0
	over.create_tween().tween_property(over, "modulate:a", 1.0, 0.4)


func _build_pause() -> void:
	pause_panel = ColorRect.new()
	(pause_panel as ColorRect).color = Color(0.1, 0.05, 0.02, 0.5)
	pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(pause_panel)
	pause_panel.visible = false


func show_pause(v: bool) -> void:
	for c in pause_panel.get_children():
		c.queue_free()
	pause_panel.visible = v
	if not v:
		return
	var p := _panel()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	p.add_child(box)
	box.add_child(_label(Game.t("paused"), 48, Color(1, 0.88, 0.3), 14))
	var r := _button(Game.t("resume"), 30)
	r.custom_minimum_size = Vector2(300, 70)
	r.pressed.connect(func():
		Sfx.play("click", -6.0)
		pause_toggled.emit(false))
	var s := _button(Game.t("sound") % Game.t("on" if Game.sound_on else "off"), 24, Color(1, 0.9, 0.7), Color(1, 0.95, 0.85))
	s.pressed.connect(func():
		Game.sound_on = not Game.sound_on
		Game.save()
		s.text = Game.t("sound") % Game.t("on" if Game.sound_on else "off"))
	var mu := _button(Game.t("music") % Game.t("on" if Game.music_on else "off"), 24, Color(1, 0.9, 0.7), Color(1, 0.95, 0.85))
	mu.pressed.connect(func():
		Game.music_on = not Game.music_on
		Game.save()
		Sfx.refresh_music()
		mu.text = Game.t("music") % Game.t("on" if Game.music_on else "off"))
	var m := _button(Game.t("menu"), 26, Color(1, 0.9, 0.7), Color(1, 0.95, 0.85))
	m.pressed.connect(func():
		Sfx.play("back", -4.0)
		pause_panel.visible = false
		menu_pressed.emit())
	for b in [r, s, mu, m]:
		box.add_child(b)
	pause_panel.add_child(_center(p))


# ------------------------------------------------------------------ layout
func _layout() -> void:
	if root == null:
		return
	var vs := root.get_viewport_rect().size
	var portrait := vs.x < vs.y
	var bw := clampf(vs.x * (0.42 if portrait else 0.3), 240.0, 420.0)
	bar.custom_minimum_size = Vector2(bw, 50)
	bar.size = bar.custom_minimum_size
	if portrait:
		bar.position = Vector2((vs.x - bw) * 0.5, 84)
	else:
		bar.position = Vector2((vs.x - bw) * 0.5, 12)
	pause_btn.position = Vector2(vs.x - 72, 12)
	score_lbl.size = Vector2(260, 50)
	score_lbl.position = Vector2(vs.x - 72 - 270, 14)
	title_lbl.add_theme_font_size_override("font_size", 64 if portrait else 92)
	sub_lbl.custom_minimum_size.x = minf(600.0, vs.x - 60.0)
	how_lbl.custom_minimum_size.x = minf(560.0, vs.x - 60.0)
