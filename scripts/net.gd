extends Node
## Autoload "Net": talks to the leaderboard server (server/server.js, https://maxims.top/cheese-api/).
## Same design as in Balls: plain HTTPS + JSON, a secret device key made by the server on the first hello,
## a random unique name the player can change. Scores made offline are queued in the save and sent later.

signal hello_done(ok: bool)

const API := "https://maxims.top/cheese-api"

var online := false
var ach_stats := {}   # {players: n, counts: {id: n}}
var _busy_hello := false


func _ready() -> void:
	if Game.flag("offline") or (Game.flag("autotest") and not Game.flag("net")):
		Game.args["offline"] = true
		return
	hello()


func api() -> String:
	return str(Game.args.get("api", API))


func _platform() -> String:
	return "Web" if OS.has_feature("web") else OS.get_name()


## One request; the callback gets (ok: bool, data: Dictionary).
func request(method: int, path: String, body: Dictionary, cb: Callable) -> void:
	if Game.flag("offline"):
		cb.call(false, {})
		return
	var h := HTTPRequest.new()
	h.timeout = 12.0
	# the browser already un-gzips responses on the web; Godot would try again and fail
	h.accept_gzip = not OS.has_feature("web")
	add_child(h)
	h.request_completed.connect(func(result: int, code: int, _headers, raw: PackedByteArray):
		h.queue_free()
		var data = null
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			data = JSON.parse_string(raw.get_string_from_utf8())
		var ok: bool = data is Dictionary and data.get("ok", false)
		online = result == HTTPRequest.RESULT_SUCCESS
		cb.call(ok, data if data is Dictionary else {}))
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := h.request(api() + path, headers, method, JSON.stringify(body) if method == HTTPClient.METHOD_POST else "")
	if err != OK:
		h.queue_free()
		cb.call(false, {})


func hello() -> void:
	if _busy_hello:
		return
	_busy_hello = true
	var body := {"key": Game.key, "name": Game.pname, "lang": Game.lang, "os": _platform(), "version": Game.version()}
	request(HTTPClient.METHOD_POST, "/hello", body, func(ok: bool, d: Dictionary):
		_busy_hello = false
		if ok:
			Game.key = str(d.key)
			Game.pname = str(d.name)
			# achievements made on another install with the same key come back here
			for id in d.get("ach", []):
				if not Game.ach.has(id) and id in Game.ACHIEVEMENTS:
					Game.ach[id] = 0
			Game.save()
			_flush()
			sync_ach()
		hello_done.emit(ok))


## Sends a finished run (the cheese was eaten). cb(ok, data) gets the ranks: {day|week|all: {best, rank, total}}.
func submit(entry: Dictionary, cb := Callable()) -> void:
	if Game.flag("offline"):
		if cb.is_valid():
			cb.call(false, {})
		return
	if Game.key == "":
		_queue(entry)
		Game.save()
		hello()
		if cb.is_valid():
			cb.call(false, {})
		return
	var body := entry.duplicate()
	body.key = Game.key
	body.ach = Game.ach_ids()
	request(HTTPClient.METHOD_POST, "/score", body, func(ok: bool, d: Dictionary):
		if not ok and d.is_empty():
			_queue(entry)
		elif ok:
			for per in ["day", "week", "all"]:
				var r = d.get(per)
				if r is Dictionary and int(r.rank) <= 10 and int(r.total) >= 10:
					Game.unlock("top10")
		if cb.is_valid():
			cb.call(ok, d))


## Keeps a score made offline for later; only the last few (the run's score only grows).
func _queue(entry: Dictionary) -> void:
	Game.pending.append(entry)
	while Game.pending.size() > 10:
		Game.pending.pop_front()
	Game.save()


func _flush() -> void:
	var pend: Array = Game.pending
	Game.pending = []
	Game.save()
	for e in pend:
		submit(e)


func top(period: String, cb: Callable) -> void:
	request(HTTPClient.METHOD_GET, "/top?period=%s&key=%s" % [period, Game.key.uri_encode()], {}, cb)


func rename(name: String, cb: Callable) -> void:
	request(HTTPClient.METHOD_POST, "/name", {"key": Game.key, "name": name}, func(ok: bool, d: Dictionary):
		if ok:
			Game.pname = str(d.name)
			Game.save()
		cb.call(ok, d))


func sync_ach(cb := Callable()) -> void:
	if Game.key == "":
		if cb.is_valid():
			cb.call(false, {})
		return
	request(HTTPClient.METHOD_POST, "/ach", {"key": Game.key, "ids": Game.ach_ids()}, func(ok: bool, d: Dictionary):
		if ok:
			ach_stats = d.get("stats", {})
		if cb.is_valid():
			cb.call(ok, d))


## Share of players with an achievement, in percent, or -1 if unknown.
func ach_percent(id: String) -> float:
	var n := int(ach_stats.get("players", 0))
	if n <= 0:
		return -1.0
	return 100.0 * float(ach_stats.get("counts", {}).get(id, 0)) / n
