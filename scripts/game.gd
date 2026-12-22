extends Node
## Global state: settings, save (settings, records, the run in progress, achievements, online identity),
## translations, command-line flags.

signal achievement(id: String)

const SAVE_PATH := "user://cheese_guard.cfg"

var lang := "en"
var sound_on := true
var music_on := true
var cam_motion := true           # slow sway of the camera around the table
var best_score := 0
var best_wave := 0
var games_played := 0
var args := {}

# online identity (leaderboard server, see net.gd); scores made offline wait in `pending`
var key := ""
var pname := ""
var pending: Array = []
# achievements: id -> unix time; lifetime totals for the counting ones
var ach := {}
var totals := {"kills": 0, "kings": 0, "trap_kills": 0, "helmets": 0, "china": 0, "cheese_slaps": 0, "revives": 0}
# the run in progress ({} = none): wave, score, upgrades, cheese... (see main.gd snapshot())
var run := {}

## Achievement ids, in the order the list shows them. Texts: "ach_<id>" (name) and "achd_<id>" (how).
const ACHIEVEMENTS := [
	"first_squash", "double", "triple", "mega", "penta", "clang", "king", "kings5",
	"wave5", "wave10", "wave20", "wave30", "wave50", "untouched", "boss_clean", "last_crumb",
	"score10k", "score50k", "score250k", "mice100", "mice1000", "mice10000", "trapper", "trap_house",
	"fully_loaded", "second_wind", "whiff", "china_shop", "cheese_slap", "midnight", "top10",
]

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
	"continue": ["CONTINUE", "ПРОДОЛЖИТЬ"],
	"continue_wave": ["wave %d · %d points", "волна %d · %d очков"],
	"new_game": ["New game", "Новая игра"],
	"new_game_q": ["Start over? The current run (wave %d) will be lost.", "Начать заново? Текущая игра (волна %d) пропадёт."],
	"yes_new": ["START OVER", "ЗАНОВО"],
	"cancel": ["Cancel", "Отмена"],
	"leaders": ["Leaderboard", "Лидеры"],
	"achievements": ["Achievements", "Достижения"],
	"today": ["Today", "Сегодня"],
	"week": ["Week", "Неделя"],
	"all_time": ["All time", "Всё время"],
	"loading": ["Loading…", "Загрузка…"],
	"offline": ["No connection to the server", "Нет связи с сервером"],
	"no_scores": ["No scores yet. Be the first!", "Пока пусто. Будь первым!"],
	"players": ["players: %d", "игроков: %d"],
	"your_name": ["Your name", "Твоё имя"],
	"change": ["Change", "Изменить"],
	"save": ["SAVE", "СОХРАНИТЬ"],
	"name_taken": ["That name is taken", "Это имя уже занято"],
	"name_invalid": ["2–18 letters, digits, spaces", "2–18 букв, цифр, пробелов"],
	"back": ["BACK", "НАЗАД"],
	"wave_short": ["wave %d", "волна %d"],
	"ach_unlocked": ["Achievement unlocked!", "Новое достижение!"],
	"of_players": ["%s%% of players", "у %s%% игроков"],
	"ach_count": ["%d of %d", "%d из %d"],
	"revive_ad": ["WATCH AN AD — GET THE CHEESE BACK", "РЕКЛАМА — И СЫР ВЕРНЁТСЯ"],
	"revive_free": ["GET THE CHEESE BACK", "ВЕРНУТЬ СЫР"],
	"revive_hint": ["A fresh wedge, and you go on from wave %d with your score", "Новый кусок сыра — и дальше с волны %d с теми же очками"],
	"revive_wait": ["Loading the ad…", "Загружаем рекламу…"],
	"privacy": ["Ad privacy", "Реклама и данные"],
	"rank_line": ["Today #%d · all time #%d", "Сегодня №%d · за всё время №%d"],
	"motion": ["Camera: %s", "Камера: %s"],
	"motion_on": ["moving", "плавает"],
	"motion_off": ["still", "стоит"],
	"cheese_back": ["The cheese is back!", "Сыр вернулся!"],
	"ach_first_squash": ["First squash", "Первый шлёп"],
	"achd_first_squash": ["Squash your first mouse", "Прихлопни первую мышь"],
	"ach_double": ["Two for one", "Два по цене одного"],
	"achd_double": ["Squash 2 mice with one slam", "Прихлопни 2 мышей одним ударом"],
	"ach_triple": ["Hat trick", "Хет-трик"],
	"achd_triple": ["Squash 3 mice with one slam", "Прихлопни 3 мышей одним ударом"],
	"ach_mega": ["MEGA squash", "Мегашлёп"],
	"achd_mega": ["Squash 4 mice with one slam", "Прихлопни 4 мышей одним ударом"],
	"ach_penta": ["Mouse pancake", "Мышиный блин"],
	"achd_penta": ["Squash 5 mice with one slam", "Прихлопни 5 мышей одним ударом"],
	"ach_clang": ["Hard hat zone", "Каска не спасла"],
	"achd_clang": ["Knock a helmet off a mouse", "Сбей с мыши каску"],
	"ach_king": ["Down with the King", "Долой короля"],
	"achd_king": ["Defeat the King Rat", "Победи Крысиного короля"],
	"ach_kings5": ["Kingslayer", "Гроза королей"],
	"achd_kings5": ["Defeat 5 King Rats", "Победи 5 крысиных королей"],
	"ach_wave5": ["Warming up", "Разминка"],
	"achd_wave5": ["Reach wave 5", "Дойди до 5-й волны"],
	"ach_wave10": ["Cheese keeper", "Хранитель сыра"],
	"achd_wave10": ["Reach wave 10", "Дойди до 10-й волны"],
	"ach_wave20": ["Iron slipper", "Железный тапок"],
	"achd_wave20": ["Reach wave 20", "Дойди до 20-й волны"],
	"ach_wave30": ["Legend of the kitchen", "Легенда кухни"],
	"achd_wave30": ["Reach wave 30", "Дойди до 30-й волны"],
	"ach_wave50": ["Eternal Maasdam", "Вечный маасдам"],
	"achd_wave50": ["Reach wave 50", "Дойди до 50-й волны"],
	"ach_untouched": ["Not a crumb", "Ни крошки"],
	"achd_untouched": ["Clear a wave from wave 3 on without losing any cheese", "Отбей волну (с 3-й) и не отдай ни крошки"],
	"ach_boss_clean": ["The King goes hungry", "Король без обеда"],
	"achd_boss_clean": ["Clear a King Rat wave without losing any cheese", "Отбей волну с королём, не потеряв сыра"],
	"ach_last_crumb": ["By a whisker", "На волоске"],
	"achd_last_crumb": ["Clear a wave with less than 5% of the cheese left", "Отбей волну, когда сыра меньше 5%"],
	"ach_score10k": ["10 000 points", "10 000 очков"],
	"achd_score10k": ["Score 10 000 in one game", "Набери 10 000 очков за игру"],
	"ach_score50k": ["50 000 points", "50 000 очков"],
	"achd_score50k": ["Score 50 000 in one game", "Набери 50 000 очков за игру"],
	"ach_score250k": ["Quarter million", "Четверть миллиона"],
	"achd_score250k": ["Score 250 000 in one game", "Набери 250 000 очков за игру"],
	"ach_mice100": ["Pest control", "Санэпидемстанция"],
	"achd_mice100": ["Squash 100 mice", "Прихлопни 100 мышей"],
	"ach_mice1000": ["Exterminator", "Гроза мышей"],
	"achd_mice1000": ["Squash 1 000 mice", "Прихлопни 1 000 мышей"],
	"ach_mice10000": ["Pied Piper", "Крысолов"],
	"achd_mice10000": ["Squash 10 000 mice", "Прихлопни 10 000 мышей"],
	"ach_trapper": ["Snap happy", "Щёлк-щёлк"],
	"achd_trapper": ["Catch 10 mice in mousetraps", "Поймай 10 мышей в мышеловки"],
	"ach_trap_house": ["Trap house", "Мышеловочная"],
	"achd_trap_house": ["Have 5 mousetraps on the table", "Поставь на стол 5 мышеловок"],
	"ach_fully_loaded": ["Fully loaded", "Во всеоружии"],
	"achd_fully_loaded": ["Max out the Big slipper or the Quick hand", "Прокачай до предела Большой тапок или Быструю руку"],
	"ach_second_wind": ["Second helping", "Добавка"],
	"achd_second_wind": ["Get the cheese back after the mice ate it", "Верни сыр после того, как его съели"],
	"ach_whiff": ["Whoosh!", "Мимо кассы"],
	"achd_whiff": ["Miss 10 slams in a row", "Промахнись 10 раз подряд"],
	"ach_china_shop": ["Bull in a china shop", "Слон в посудной лавке"],
	"achd_china_shop": ["Slam the crockery 25 times", "Шлёпни по посуде 25 раз"],
	"ach_cheese_slap": ["Not the cheese!", "Только не по сыру!"],
	"achd_cheese_slap": ["Slam the cheese itself 25 times", "Шлёпни по самому сыру 25 раз"],
	"ach_midnight": ["Midnight snack", "Полночный перекус"],
	"achd_midnight": ["Guard the cheese between midnight and 4 am", "Охраняй сыр между полуночью и 4 утра"],
	"ach_top10": ["Top ten", "Десятка лучших"],
	"achd_top10": ["Get into the top 10 of a leaderboard", "Попади в десятку лучших"],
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
		# tests start clean and never touch the real save (save() is a no-op under --autotest)
		run = {}
		ach = {}
		for k in totals:
			totals[k] = 0
		key = ""
		pname = ""
		pending = []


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
	cam_motion = c.get_value("settings", "cam_motion", true)
	best_score = c.get_value("stats", "best_score", 0)
	best_wave = c.get_value("stats", "best_wave", 0)
	games_played = c.get_value("stats", "games", 0)
	key = c.get_value("net", "key", "")
	pname = c.get_value("net", "name", "")
	pending = c.get_value("net", "pending", [])
	ach = c.get_value("ach", "ids", {})
	var t: Dictionary = c.get_value("stats", "totals", {})
	for k in t:
		totals[k] = t[k]
	run = c.get_value("run", "snapshot", {})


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
	c.set_value("settings", "cam_motion", cam_motion)
	c.set_value("stats", "totals", totals)
	c.set_value("net", "key", key)
	c.set_value("net", "name", pname)
	c.set_value("net", "pending", pending)
	c.set_value("ach", "ids", ach)
	c.set_value("run", "snapshot", run)
	c.save(SAVE_PATH)


func record(score: int, wave: int) -> bool:
	games_played += 1
	var nb := score > best_score
	best_score = maxi(best_score, score)
	best_wave = maxi(best_wave, wave)
	save()
	return nb


func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "1.0"))


# ------------------------------------------------------------------ achievements
func has_ach(id: String) -> bool:
	return ach.has(id)


func unlock(id: String) -> void:
	if ach.has(id) or not id in ACHIEVEMENTS:
		return
	ach[id] = int(Time.get_unix_time_from_system())
	save()
	achievement.emit(id)


func ach_ids() -> Array:
	return ach.keys()


## Adds to a lifetime total and returns the new value.
func add_total(k: String, n := 1) -> int:
	totals[k] = int(totals.get(k, 0)) + n
	return totals[k]
