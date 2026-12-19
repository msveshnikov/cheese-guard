extends Node
## Global state: settings, save, translations, command-line flags.

const SAVE_PATH := "user://cheese_guard.cfg"

var lang := "en"
var sound_on := true
var music_on := true
var best_score := 0
var best_wave := 0
var games_played := 0
var args := {}

const TEXT := {
	"title": ["CHEESE GUARD", "СЫРНАЯ ОБОРОНА"],
	"subtitle": ["The mice are coming for the cheese. Grab the slipper!", "Мыши идут за сыром. Хватай тапок!"],
	"play": ["PLAY", "ИГРАТЬ"],
	"how": ["Tap or click to slam the slipper. Squash several mice at once for a combo.",
		"Тапни или кликни — тапок шлёпнет. Прихлопни несколько мышей сразу — будет комбо."],
	"best": ["Best: %d  ·  wave %d", "Рекорд: %d  ·  волна %d"],
	"wave": ["Wave %d", "Волна %d"],
	"wave_big": ["WAVE %d", "ВОЛНА %d"],
	"boss_wave": ["The King Rat is coming!", "Идёт Крысиный король!"],
	"cleared": ["Wave cleared!", "Волна отбита!"],
	"bonus": ["Cheese bonus +%d", "Бонус за сыр +%d"],
	"mice_left": ["mice: %d", "мышей: %d"],
	"score": ["Score", "Очки"],
	"pick": ["Pick an upgrade", "Выбери улучшение"],
	"over": ["The mice ate the cheese!", "Мыши съели сыр!"],
	"over_score": ["Score: %d", "Очки: %d"],
	"over_wave": ["You held out until wave %d", "Ты продержался до волны %d"],
	"new_best": ["New record!", "Новый рекорд!"],
	"retry": ["PLAY AGAIN", "ЕЩЁ РАЗ"],
	"menu": ["MENU", "МЕНЮ"],
	"resume": ["RESUME", "ПРОДОЛЖИТЬ"],
	"paused": ["Paused", "Пауза"],
	"sound": ["Sound: %s", "Звук: %s"],
	"music": ["Music: %s", "Музыка: %s"],
	"on": ["on", "вкл"],
	"off": ["off", "выкл"],
	"lang": ["Русский", "English"],
	"double": ["Double squash!", "Двойной шлёп!"],
	"triple": ["Triple squash!", "Тройной шлёп!"],
	"mega": ["MEGA SQUASH!", "МЕГАШЛЁП!"],
	"helmet_off": ["Clang!", "Бдзынь!"],
	"snap": ["Snap!", "Щёлк!"],
	"up_big": ["Big slipper", "Большой тапок"],
	"up_big_d": ["The slipper hits a 20% wider area", "Тапок бьёт по площади на 20% шире"],
	"up_quick": ["Quick hand", "Быстрая рука"],
	"up_quick_d": ["Slam 20% more often", "Шлёпать на 20% чаще"],
	"up_fresh": ["Fresh cheese", "Свежий сыр"],
	"up_fresh_d": ["Restore 35 cheese and close the bites", "Вернуть 35 сыра и заделать укусы"],
	"up_trap": ["Mousetrap", "Мышеловка"],
	"up_trap_d": ["A trap on the table catches mice by itself", "Мышеловка на столе ловит мышей сама"],
	"up_shock": ["Shockwave", "Ударная волна"],
	"up_shock_d": ["Every slam stuns mice around it", "Каждый удар оглушает мышей вокруг"],
	"level": ["level %d", "уровень %d"],
	"credits": ["Made with Godot and Blender · sounds by Kenney (CC0) · music made with Suno", "Сделано на Godot и Blender · звуки Kenney (CC0) · музыка создана в Suno"],
}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var s := String(a).trim_prefix("--")
		if "=" in s:
			args[s.get_slice("=", 0)] = s.get_slice("=", 1)
		else:
			args[s] = true
	var loc := OS.get_locale_language()
	lang = "ru" if loc in ["ru", "uk", "be", "kk"] else "en"
	load_save()
	if args.has("lang"):
		lang = str(args["lang"])
	if args.has("autotest"):
		sound_on = false
		music_on = false


func flag(n: String) -> bool:
	return args.has(n)


func t(key: String) -> String:
	if not TEXT.has(key):
		return key
	return TEXT[key][1 if lang == "ru" else 0]


func load_save() -> void:
	var c := ConfigFile.new()
	if c.load(SAVE_PATH) != OK:
		return
	lang = c.get_value("settings", "lang", lang)
	sound_on = c.get_value("settings", "sound", true)
	music_on = c.get_value("settings", "music", true)
	best_score = c.get_value("stats", "best_score", 0)
	best_wave = c.get_value("stats", "best_wave", 0)
	games_played = c.get_value("stats", "games", 0)


func save() -> void:
	if flag("autotest"):
		return
	var c := ConfigFile.new()
	c.set_value("settings", "lang", lang)
	c.set_value("settings", "sound", sound_on)
	c.set_value("settings", "music", music_on)
	c.set_value("stats", "best_score", best_score)
	c.set_value("stats", "best_wave", best_wave)
	c.set_value("stats", "games", games_played)
	c.save(SAVE_PATH)


func record(score: int, wave: int) -> bool:
	games_played += 1
	var nb := score > best_score
	best_score = maxi(best_score, score)
	best_wave = maxi(best_wave, wave)
	save()
	return nb
