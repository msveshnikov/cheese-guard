extends Node
## Sounds: Kenney CC0 samples from assets/audio + cartoon sounds synthesized at start-up.
## Music: any assets/music/*.ogg|*.mp3 (menu_* on the title screen, game_* in a game).

const RATE := 22050
var streams := {}
var pool: Array[AudioStreamPlayer] = []
var music: AudioStreamPlayer
var music_tracks := {"menu": [], "game": []}
var music_kind := ""
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	music = AudioStreamPlayer.new()
	music.volume_db = -9.0
	add_child(music)
	music.finished.connect(_next_track)
	for n in ["click", "hover", "back", "confirm", "toggle", "error", "victory", "defeat", "alert", "unlock",
			"soft", "tick", "plate_0", "plate_1", "wood_0", "wood_1", "wood_2", "found"]:
		var s = load("res://assets/audio/%s.ogg" % n)
		if s:
			streams[n] = s
	_synth_all()
	_find_music()


func play(name: String, vol_db := 0.0, pitch := 1.0) -> void:
	if not Game.sound_on or not streams.has(name):
		return
	for p in pool:
		if not p.playing:
			p.stream = streams[name]
			p.volume_db = vol_db
			p.pitch_scale = pitch
			p.play()
			return


func play_var(name: String, vol_db := 0.0, spread := 0.12) -> void:
	play(name, vol_db, 1.0 + _rng.randf_range(-spread, spread))


func thud() -> void:
	play("wood_%d" % _rng.randi_range(0, 2), -2.0, _rng.randf_range(0.8, 0.95))


# ------------------------------------------------------------------ music
func _find_music() -> void:
	for dir_path in ["res://assets/music"]:
		var files: PackedStringArray = ResourceLoader.list_directory(dir_path)
		for f in files:
			var fn := String(f).trim_suffix(".import").trim_suffix(".remap")
			if not (fn.ends_with(".ogg") or fn.ends_with(".mp3")):
				continue
			var kind: String = "menu" if fn.begins_with("menu") else "game"
			var path: String = dir_path + "/" + fn
			if path not in music_tracks[kind]:
				music_tracks[kind].append(path)


func set_music(kind: String) -> void:
	if kind == music_kind and music.playing:
		return
	music_kind = kind
	_next_track()


func _next_track() -> void:
	music.stop()
	if not Game.music_on or music_kind == "":
		return
	var list: Array = music_tracks.get(music_kind, [])
	if list.is_empty():
		list = music_tracks["game"] + music_tracks["menu"]
	if list.is_empty():
		return
	var s = load(list[_rng.randi() % list.size()])
	if s == null:
		return
	if s is AudioStreamMP3 or s is AudioStreamOggVorbis:
		s.loop = false
	music.stream = s
	music.play()


func refresh_music() -> void:
	if Game.music_on:
		_next_track()
	else:
		music.stop()


# ------------------------------------------------------------------ synthesis
func _wav(data: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w


func _buf(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(sec * RATE))
	return b


func _synth_all() -> void:
	_rng.seed = 12345
	# squeak: chirpy sine sweep with vibrato
	for v in 3:
		var b := _buf(0.2 + 0.04 * v)
		var ph := 0.0
		var n := b.size()
		for i in n:
			var t := float(i) / n
			var f := 1900.0 + 900.0 * sin(t * PI) + 140.0 * sin(i / float(RATE) * TAU * (28.0 + 6 * v)) + 200 * v
			ph += TAU * f / RATE
			var env := sin(t * PI) * (1.0 - t * 0.4)
			b[i] = (sin(ph) * 0.8 + sin(ph * 2.0) * 0.15) * env * 0.55
		streams["squeak%d" % v] = _wav(b)
	# squish: low thump + wet noise
	var lp := 0.0
	var b2 := _buf(0.32)
	var ph2 := 0.0
	for i in b2.size():
		var t := float(i) / RATE
		var f := 140.0 * exp(-t * 9.0) + 45.0
		ph2 += TAU * f / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * (0.25 * exp(-t * 6.0) + 0.03)
		b2[i] = sin(ph2) * exp(-t * 11.0) * 0.9 + lp * exp(-t * 14.0) * 1.6
	streams["squish"] = _wav(b2)
	# nibble: three tiny crunchy clicks
	var b3 := _buf(0.16)
	for k in 3:
		var st := int((0.012 + k * 0.045 + _rng.randf() * 0.01) * RATE)
		var hp := 0.0
		var prev := 0.0
		for j in int(0.03 * RATE):
			var x := _rng.randf_range(-1.0, 1.0)
			hp = 0.7 * (hp + x - prev)
			prev = x
			if st + j < b3.size():
				b3[st + j] += hp * exp(-j / (0.006 * RATE)) * 0.7
	streams["nibble"] = _wav(b3)
	# poof: soft noise whoosh
	var b4 := _buf(0.38)
	lp = 0.0
	for i in b4.size():
		var t := float(i) / b4.size()
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * (0.18 * (1.0 - t) + 0.02)
		b4[i] = lp * sin(t * PI) * 1.8
	streams["poof"] = _wav(b4)
	# whoosh: rising band noise
	var b5 := _buf(0.12)
	lp = 0.0
	for i in b5.size():
		var t := float(i) / b5.size()
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * (0.05 + 0.3 * t)
		b5[i] = lp * t * 1.2
	streams["whoosh"] = _wav(b5)
	# clang: metallic partials (helmet)
	var b6 := _buf(0.5)
	for i in b6.size():
		var t := float(i) / RATE
		var s := 0.0
		for p in [[880.0, 1.0], [1336.0, 0.6], [2211.0, 0.4], [3020.0, 0.25]]:
			s += sin(TAU * p[0] * t) * p[1] * exp(-t * (5.0 + p[0] / 600.0))
		b6[i] = s * 0.35 * minf(1.0, t * 400.0)
	streams["clang"] = _wav(b6)
	# snap: trap click
	var b7 := _buf(0.12)
	for i in b7.size():
		var t := float(i) / RATE
		b7[i] = (_rng.randf_range(-1.0, 1.0) * exp(-t * 120.0) + sin(TAU * 2300.0 * t) * exp(-t * 40.0) * 0.5) * 0.8
	streams["snap"] = _wav(b7)
	# fanfare: rising arpeggio (wave start)
	streams["fanfare"] = _wav(_arp([523.25, 659.25, 783.99, 1046.5], 0.09, 0.35))
	streams["sad"] = _wav(_arp([392.0, 349.23, 311.13, 261.63], 0.16, 0.6))
	# crumble: long crunchy noise (cheese gone)
	var b8 := _buf(0.9)
	for i in b8.size():
		var t := float(i) / b8.size()
		var x := _rng.randf_range(-1.0, 1.0)
		b8[i] = x * (1.0 - t) * (0.4 + 0.6 * float(_rng.randf() < 0.25)) * 0.5
	streams["crumble"] = _wav(b8)
	# pop: ghost / upgrade bubble
	var b9 := _buf(0.12)
	var ph9 := 0.0
	for i in b9.size():
		var t := float(i) / b9.size()
		ph9 += TAU * (500.0 + 1400.0 * t) / RATE
		b9[i] = sin(ph9) * sin(t * PI) * 0.6
	streams["pop"] = _wav(b9)


func _arp(freqs: Array, step: float, tail: float) -> PackedFloat32Array:
	var b := _buf(step * freqs.size() + tail)
	for k in freqs.size():
		var st := int(k * step * RATE)
		var f: float = freqs[k]
		for j in int((step + tail) * RATE):
			if st + j >= b.size():
				break
			var t := float(j) / RATE
			var tri := 2.0 * absf(2.0 * fmod(t * f, 1.0) - 1.0) - 1.0
			b[st + j] += tri * exp(-t * 6.0) * 0.28 * minf(1.0, t * 300.0)
	return b


## Silences everything while a fullscreen ad plays.
func duck(on: bool) -> void:
	AudioServer.set_bus_mute(0, on)
