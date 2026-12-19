extends Node3D
## Builds the kitchen at runtime from assets/levels/kitchen_layout.json + glTF models; owns the camera.

var lay: Dictionary
var cheese: Node3D
var camera: Camera3D
var sun: DirectionalLight3D
var table_rx := 6.4
var table_rz := 4.5
var obstacles: Array = []   # [x, z, r, h]
var base_yaw := 0.0
var zzz: Label3D
var plate_r := 1.62
var cam_target := Vector3(0, 0.2, 0.3)
var cam_pitch := 54.0
var cam_yaw := 0.0
var cam_dist := 11.0
var shake := 0.0
var orbit := false
var _orbit_t := 0.0
# gentle sway of the camera around the table while playing (setting Game.cam_motion)
var base_pitch := 52.0
var sway_yaw := 9.0
const SWAY_PITCH := 3.5
var dist_still := 11.0      # fits the table at the base angle
var dist_sway := 11.0       # fits it at every angle of the sway
var _sway_t := 0.0
var _sway_amt := 0.0
var _rng := RandomNumberGenerator.new()

const PLATE_PROFILE := [[0.0, 0.05], [1.05, 0.05], [1.22, 0.075], [1.42, 0.13], [1.6, 0.16], [1.64, 0.155]]


func build() -> void:
	var f := FileAccess.open("res://assets/levels/kitchen_layout.json", FileAccess.READ)
	lay = JSON.parse_string(f.get_as_text())
	table_rx = lay["table"]["rx"]
	table_rz = lay["table"]["rz"]
	obstacles = lay.get("obstacles", [])
	plate_r = lay["plate"]["radius"]
	var ct: Array = lay["camera"]["target"]
	cam_target = Vector3(ct[0], ct[1], ct[2])

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.2, 0.13, 0.09)
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.95, 0.85, 0.7)
	sm.sky_horizon_color = Color(1.0, 0.9, 0.75)
	sm.ground_bottom_color = Color(0.45, 0.28, 0.18)
	sm.ground_horizon_color = Color(0.9, 0.75, 0.6)
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1.0, 0.9, 0.8)
	e.ambient_light_energy = 0.5
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.25
	e.glow_enabled = true
	e.glow_intensity = 0.45
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 1.1
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.28
	e.adjustment_contrast = 1.1
	env.environment = e
	add_child(env)

	sun = DirectionalLight3D.new()
	var sd: Array = lay["sun"]["dir_from"]
	var from := Vector3(sd[0], sd[1], sd[2]).normalized()
	sun.look_at_from_position(from * 10.0, Vector3.ZERO, Vector3.UP)
	sun.light_color = Color(1.0, 0.9, 0.74)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 30.0
	sun.shadow_blur = 1.5
	sun.shadow_opacity = 0.72
	add_child(sun)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.0, 6.0, 0.5)
	lamp.omni_range = 16.0
	lamp.omni_attenuation = 1.1
	lamp.light_color = Color(1.0, 0.82, 0.6)
	lamp.light_energy = 0.7
	add_child(lamp)
	# cool back light: bright rims on the mice, cheese and props
	var rim := DirectionalLight3D.new()
	rim.look_at_from_position(Vector3(0.3, 0.45, -1.0) * 10.0, Vector3.ZERO, Vector3.UP)
	rim.light_color = Color(0.7, 0.82, 1.0)
	rim.light_energy = 0.7
	add_child(rim)

	# warm vignette over the 3D view, under the HUD
	var vl := CanvasLayer.new()
	vl.layer = 1
	var vr := ColorRect.new()
	vr.set_anchors_preset(Control.PRESET_FULL_RECT)
	vr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = load("res://shaders/vignette.gdshader")
	vr.material = vm
	vl.add_child(vr)
	add_child(vl)

	for n in ["kitchen", "plate", "props"]:
		var m: Node3D = (load("res://assets/models/%s.glb" % n) as PackedScene).instantiate()
		add_child(m)
		if n == "kitchen":
			_no_shadows(m, ["walls", "floor", "cabinets", "window", "curtains", "baseboard", "knobs", "mouse_holes"])
			_tint(m, "floor", Color(0.82, 0.8, 0.78))
			_tint(m, "chairs", Color(0.85, 0.8, 0.75))
			_tint(m, "tablecloth", Color(0.93, 0.9, 0.88))
			var zp: Node3D = m.find_child("cat_zzz", true, false)
			if zp:
				zzz = Label3D.new()
				zzz.text = "z"
				zzz.font = load("res://assets/fonts/Rubik.ttf")
				zzz.font_size = 96
				zzz.outline_size = 18
				zzz.modulate = Color(1, 1, 1)
				zzz.outline_modulate = Color(0.3, 0.15, 0.4)
				zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				zzz.pixel_size = 0.008
				zp.add_child(zzz)
		elif n == "plate":
			_tint(m, "plate", Color(0.95, 0.95, 0.93))
	cheese = preload("res://scripts/cheese.gd").new()
	add_child(cheese)
	cheese.setup(lay)

	camera = Camera3D.new()
	camera.fov = 40.0
	camera.near = 0.1
	camera.far = 80.0
	add_child(camera)
	get_viewport().size_changed.connect(fit_camera)
	fit_camera()


func _tint(n: Node, name: String, c: Color) -> void:
	if n is MeshInstance3D and String(n.name) == name:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m is BaseMaterial3D:
				var d: BaseMaterial3D = m.duplicate()
				d.albedo_color = d.albedo_color * c
				mi.set_surface_override_material(i, d)
	for ch in n.get_children():
		_tint(ch, name, c)


func _no_shadows(n: Node, names: Array) -> void:
	if n is GeometryInstance3D and String(n.name) in names:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadows(c, names)


## Height of the surface a mouse walks on (table cloth or plate).
func ground_y(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	if r >= PLATE_PROFILE[-1][0]:
		return 0.005
	for i in range(1, PLATE_PROFILE.size()):
		var a: Array = PLATE_PROFILE[i - 1]
		var b: Array = PLATE_PROFILE[i]
		if r <= b[0]:
			return lerpf(a[1], b[1], (r - a[0]) / maxf(0.001, b[0] - a[0]))
	return 0.005


func fit_camera() -> void:
	if camera == null:
		return
	var vs := get_viewport().get_visible_rect().size
	var aspect := vs.x / maxf(1.0, vs.y)
	# portrait screens: look more from above so the round table uses the tall screen
	# portrait: look along the long side of the oval table
	base_yaw = 0.0 if aspect >= 1.0 else 90.0
	base_pitch = 52.0 if aspect >= 1.0 else 58.0
	sway_yaw = 9.0 if aspect >= 1.0 else 6.0
	dist_still = _fit_dist(vs, base_yaw, base_pitch)
	dist_sway = dist_still
	for sy in [-1.0, 1.0]:
		for sp in [-1.0, 1.0]:
			dist_sway = maxf(dist_sway, _fit_dist(vs, base_yaw + sy * sway_yaw, base_pitch + sp * SWAY_PITCH))
	cam_yaw = base_yaw
	cam_pitch = base_pitch
	cam_dist = dist_sway if Game.cam_motion else dist_still
	_place_camera(cam_dist, Vector3.ZERO)


## Smallest camera distance at which the whole table is on screen, for one camera angle.
func _fit_dist(vs: Vector2, yaw: float, pitch: float) -> float:
	cam_yaw = yaw
	cam_pitch = pitch
	var lo := 4.0
	var hi := 40.0
	for it in 22:
		var mid := (lo + hi) * 0.5
		_place_camera(mid, Vector3.ZERO)
		if _table_fits(vs):
			hi = mid
		else:
			lo = mid
	return hi


func _place_camera(d: float, off: Vector3) -> void:
	var pr := deg_to_rad(cam_pitch)
	var yr := deg_to_rad(cam_yaw)
	var dir := Vector3(sin(yr) * cos(pr), sin(pr), cos(yr) * cos(pr))
	camera.look_at_from_position(cam_target + dir * d + off, cam_target + off, Vector3.UP)


func _table_fits(vs: Vector2) -> bool:
	var mx := vs.x * 0.01
	var top := vs.y * 0.085    # room for the HUD
	var bot := -vs.y * 0.015   # the near rim may touch the bottom edge
	for k in 32:
		var a := TAU * k / 32.0
		var p := Vector3(cos(a) * (table_rx + 0.1), 0.0, sin(a) * (table_rz + 0.1))
		if camera.is_position_behind(p):
			return false
		var s := camera.unproject_position(p)
		if s.x < mx or s.x > vs.x - mx or s.y < top or s.y > vs.y - bot:
			return false
	return true


func add_shake(a: float) -> void:
	shake = minf(0.35, shake + a)


func _process(dt: float) -> void:
	if camera == null:
		return
	if zzz:
		var zt := Time.get_ticks_msec() * 0.001
		var f := fmod(zt, 2.4) / 2.4
		zzz.text = ["z", "zZ", "zZz"][int(f * 3.0)]
		zzz.position = Vector3(f * 0.3, f * 0.6, 0)
		zzz.modulate.a = 1.0 - f * 0.6
	var off := Vector3.ZERO
	if shake > 0.0:
		shake = maxf(0.0, shake - dt * 1.6)
		off = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * shake * 0.25
	if orbit:
		_orbit_t += dt
		cam_yaw = base_yaw + sin(_orbit_t * 0.18) * 24.0
		_place_camera(cam_dist * 0.82, off)
	else:
		# sway: slow, out-of-step sines on yaw and pitch; eases in and out when the setting changes
		_sway_amt = move_toward(_sway_amt, 1.0 if Game.cam_motion else 0.0, dt * 0.5)
		_sway_t += dt
		var ty := base_yaw + sin(_sway_t * TAU / 34.0) * sway_yaw * _sway_amt
		var tp := base_pitch + sin(_sway_t * TAU / 23.0 + 1.0) * SWAY_PITCH * _sway_amt
		cam_yaw = move_toward(cam_yaw, ty, dt * 60.0)
		cam_pitch = move_toward(cam_pitch, tp, dt * 20.0)
		cam_dist = move_toward(cam_dist, lerpf(dist_still, dist_sway, _sway_amt), dt * 4.0)
		_place_camera(cam_dist, off)


## Screen point -> point on the walking surface (or the top of the cheese).
func pick(screen: Vector2) -> Dictionary:
	var o := camera.project_ray_origin(screen)
	var d := camera.project_ray_normal(screen)
	if absf(d.y) < 1e-4:
		return {}
	# tops of the props and the cheese first (the nearest along the ray wins)
	var best_t := INF
	var best: Dictionary = {}
	for ob in obstacles:
		var th: float = ob[3]
		var tt := (th - o.y) / d.y
		if tt > 0.0 and tt < best_t:
			var pp := o + d * tt
			if Vector2(pp.x - ob[0], pp.z - ob[1]).length() < ob[2] * 0.8:
				best_t = tt
				best = {"pos": pp, "on": "prop"}
	var ty: float = cheese.y0 + cheese.H
	var t0 := (ty - o.y) / d.y
	if t0 > 0.0 and t0 < best_t:
		var p0 := o + d * t0
		if cheese.top_solid(p0.x, p0.z):
			best = {"pos": p0, "on": "cheese"}
	if not best.is_empty():
		best["ground"] = _ground_hit(o, d)
		return best
	var p := _ground_hit(o, d)
	var on := "table"
	var r := Vector2(p.x, p.z).length()
	if r < plate_r:
		on = "plate"
	elif not on_table(p.x, p.z, 0.0):
		on = "off"
	return {"pos": p, "on": on, "ground": p}


func _ground_hit(o: Vector3, d: Vector3) -> Vector3:
	var t := (0.05 - o.y) / d.y
	var p := o + d * t
	for i in 3:
		var gy := ground_y(p.x, p.z)
		t = (gy - o.y) / d.y
		p = o + d * t
	return p


func on_table(x: float, z: float, margin: float) -> bool:
	var a := x / (table_rx - margin)
	var b := z / (table_rz - margin)
	return a * a + b * b < 1.0


## A point on the table rim at polar angle `a`, pulled in by `inset`.
func rim_point(a: float, inset: float) -> Vector3:
	return Vector3(cos(a) * (table_rx + inset), 0.0, sin(a) * (table_rz + inset))
