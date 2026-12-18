extends Node3D
## Builds the kitchen at runtime from assets/levels/kitchen_layout.json + glTF models; owns the camera.

var lay: Dictionary
var cheese: Node3D
var camera: Camera3D
var sun: DirectionalLight3D
var table_r := 4.6
var plate_r := 1.62
var cam_target := Vector3(0, 0.2, 0.3)
var cam_pitch := 61.0
var cam_yaw := 0.0
var cam_dist := 11.0
var shake := 0.0
var orbit := false
var _orbit_t := 0.0
var _rng := RandomNumberGenerator.new()

const PLATE_PROFILE := [[0.0, 0.05], [1.05, 0.05], [1.22, 0.075], [1.42, 0.13], [1.6, 0.16], [1.64, 0.155]]


func build() -> void:
	var f := FileAccess.open("res://assets/levels/kitchen_layout.json", FileAccess.READ)
	lay = JSON.parse_string(f.get_as_text())
	table_r = lay["table"]["radius"]
	plate_r = lay["plate"]["radius"]
	var ct: Array = lay["camera"]["target"]
	cam_target = Vector3(ct[0], ct[1], ct[2])

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.11, 0.08)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.98, 0.9, 0.82)
	e.ambient_light_energy = 0.4
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.92
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.08
	e.adjustment_contrast = 1.04
	env.environment = e
	add_child(env)

	sun = DirectionalLight3D.new()
	var sd: Array = lay["sun"]["dir_from"]
	var from := Vector3(sd[0], sd[1], sd[2]).normalized()
	sun.look_at_from_position(from * 10.0, Vector3.ZERO, Vector3.UP)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 24.0
	sun.shadow_blur = 1.5
	sun.shadow_opacity = 0.7
	add_child(sun)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.0, 6.5, 0.5)
	lamp.omni_range = 14.0
	lamp.omni_attenuation = 1.2
	lamp.light_color = Color(1.0, 0.85, 0.65)
	lamp.light_energy = 0.55
	add_child(lamp)
	var fill := DirectionalLight3D.new()
	fill.look_at_from_position(Vector3(0.6, 0.5, 1.0) * 10.0, Vector3.ZERO, Vector3.UP)
	fill.light_color = Color(0.75, 0.85, 1.0)
	fill.light_energy = 0.18
	add_child(fill)

	for n in ["kitchen", "plate"]:
		var m: Node3D = (load("res://assets/models/%s.glb" % n) as PackedScene).instantiate()
		add_child(m)
		if n == "kitchen":
			_no_shadows(m, ["walls", "floor", "cabinets", "window", "curtains", "baseboard", "knobs", "mouse_holes"])
			_tint(m, "floor", Color(0.82, 0.8, 0.78))
			_tint(m, "chairs", Color(0.85, 0.8, 0.75))
			_tint(m, "tablecloth", Color(0.93, 0.9, 0.88))
		else:
			_tint(m, "plate", Color(0.9, 0.9, 0.88))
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
	cam_pitch = 61.0 if aspect >= 1.0 else lerpf(70.0, 61.0, clampf((aspect - 0.45) / 0.55, 0.0, 1.0))
	var lo := 4.0
	var hi := 40.0
	for it in 22:
		var mid := (lo + hi) * 0.5
		_place_camera(mid, Vector3.ZERO)
		if _table_fits(vs):
			hi = mid
		else:
			lo = mid
	cam_dist = hi
	_place_camera(cam_dist, Vector3.ZERO)


func _place_camera(d: float, off: Vector3) -> void:
	var pr := deg_to_rad(cam_pitch)
	var yr := deg_to_rad(cam_yaw)
	var dir := Vector3(sin(yr) * cos(pr), sin(pr), cos(yr) * cos(pr))
	camera.look_at_from_position(cam_target + dir * d + off, cam_target + off, Vector3.UP)


func _table_fits(vs: Vector2) -> bool:
	var rr := table_r + 0.15
	var mx := vs.x * 0.03
	var top := vs.y * 0.1      # room for the HUD
	var bot := vs.y * 0.02
	for k in 24:
		var a := TAU * k / 24.0
		var p := Vector3(cos(a) * rr, 0.0, sin(a) * rr)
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
	var off := Vector3.ZERO
	if shake > 0.0:
		shake = maxf(0.0, shake - dt * 1.6)
		off = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * shake * 0.25
	if orbit:
		_orbit_t += dt
		cam_yaw = sin(_orbit_t * 0.18) * 28.0
		_place_camera(cam_dist * 0.82, off)
	else:
		if absf(cam_yaw) > 0.01:
			cam_yaw = move_toward(cam_yaw, 0.0, dt * 60.0)
		_place_camera(cam_dist, off)


## Screen point -> point on the walking surface (or the top of the cheese).
func pick(screen: Vector2) -> Dictionary:
	var o := camera.project_ray_origin(screen)
	var d := camera.project_ray_normal(screen)
	if absf(d.y) < 1e-4:
		return {}
	# cheese top first
	var ty: float = cheese.y0 + cheese.H
	var t0 := (ty - o.y) / d.y
	if t0 > 0.0:
		var p0 := o + d * t0
		if cheese.top_solid(p0.x, p0.z):
			return {"pos": p0, "on": "cheese", "ground": _ground_hit(o, d)}
	var p := _ground_hit(o, d)
	var on := "table"
	var r := Vector2(p.x, p.z).length()
	if r < plate_r:
		on = "plate"
	elif r > table_r:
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
