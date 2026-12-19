extends Node3D
## The cheese wedge: analytic shape from the layout JSON, bites (shader spheres), hit points.

signal eaten_out

const MAX_BITES := 96
const MAX_HP := 100.0

var wheel_c := Vector2.ZERO      # wheel centre (x, z)
var R := 1.5
var H := 0.82
var y0 := 0.05
var th0 := -100.0
var th1 := -20.0
var hp := MAX_HP
var bites: Array = []            # {pos: Vector3, r: float, rmax: float, hp: float, id: int}
var _next_id := 1
var _mats: Array[ShaderMaterial] = []
var _dirty := true
var mesh_root: Node3D
var gone := false


func setup(lay: Dictionary) -> void:
	var c: Dictionary = lay["cheese"]
	wheel_c = Vector2(c["wheel_center"][0], c["wheel_center"][1])
	R = c["R"]
	H = c["H"]
	y0 = c["y0"]
	th0 = c["theta0"]
	th1 = c["theta1"]
	var scn: PackedScene = load("res://assets/models/cheese.glb")
	mesh_root = scn.instantiate()
	add_child(mesh_root)
	var sh: Shader = load("res://shaders/cheese.gdshader")
	for mi in _meshes(mesh_root):
		for s in mi.mesh.get_surface_count():
			var m := ShaderMaterial.new()
			m.shader = sh
			var src := mi.mesh.surface_get_material(s)
			var is_rind := src != null and String(src.resource_name).contains("rind")
			if is_rind:
				m.set_shader_parameter("base_color", Color(0.9, 0.6, 0.14))
				m.set_shader_parameter("rind", 1.0)
				m.set_shader_parameter("gloss", 0.8)
			else:
				m.set_shader_parameter("base_color", Color(0.98, 0.84, 0.46))
				m.set_shader_parameter("gloss", 0.45)
			m.set_shader_parameter("inner_color", Color(0.96, 0.78, 0.38))
			mi.set_surface_override_material(s, m)
			_mats.append(m)


func _meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out


func reset() -> void:
	hp = MAX_HP
	bites.clear()
	gone = false
	mesh_root.visible = true
	mesh_root.scale = Vector3.ONE
	mesh_root.position = Vector3.ZERO
	_dirty = true


func in_wedge(p: Vector3, margin := 0.0) -> bool:
	if p.y < y0 - 0.01 or p.y > y0 + H + 0.01:
		return false
	var rel := Vector2(p.x, p.z) - wheel_c
	var r := rel.length()
	if r > R - margin:
		return false
	var a := rad_to_deg(atan2(rel.y, rel.x))
	return a >= th0 and a <= th1


func is_solid(p: Vector3) -> bool:
	if gone or not in_wedge(p):
		return false
	for b in bites:
		if p.distance_to(b.pos) < b.r * 0.92:
			return false
	return true


func top_solid(x: float, z: float) -> bool:
	return is_solid(Vector3(x, y0 + H - 0.05, z))


## A random solid point near the bottom (for mice that reached the middle without finding cheese).
func random_solid_point(rng: RandomNumberGenerator, y: float) -> Vector3:
	for i in 60:
		var a := deg_to_rad(rng.randf_range(th0 + 4, th1 - 4))
		var r := rng.randf_range(0.2, R - 0.1)
		var p := Vector3(wheel_c.x + cos(a) * r, y, wheel_c.y + sin(a) * r)
		if is_solid(p):
			return p
	return Vector3(wheel_c.x, y, wheel_c.y)


func new_bite(pos: Vector3, rmax: float) -> int:
	if bites.size() >= MAX_BITES:
		# merge: grow the nearest old bite instead of adding a new one
		var best = bites[0]
		for b in bites:
			if b.pos.distance_to(pos) < best.pos.distance_to(pos):
				best = b
		best.pos = best.pos.lerp(pos, 0.5)
		best.rmax = minf(best.rmax + 0.04, 0.32)
		best.hp = 0.0
		return best.id
	var b := {"pos": pos, "r": 0.02, "rmax": rmax, "hp": 0.0, "id": _next_id}
	_next_id += 1
	bites.append(b)
	_dirty = true
	return b.id


func get_bite(id: int):
	for b in bites:
		if b.id == id:
			return b
	return null


## Eat `amount` hit points through bite `id`. Returns false when that bite is finished (full size).
func eat(id: int, amount: float) -> bool:
	if gone:
		return false
	var b = get_bite(id)
	if b == null:
		return false
	hp = maxf(0.0, hp - amount)
	var full := 1.3 * pow(b.rmax / 0.17, 2.0)
	b.hp += amount
	var f := clampf(b.hp / full, 0.0, 1.0)
	b.r = lerpf(0.02, b.rmax, sqrt(f))
	_dirty = true
	if hp <= 0.0 and not gone:
		eaten_out.emit()
	return f < 1.0


func repair(amount: float) -> void:
	hp = minf(MAX_HP, hp + amount)
	var left := amount
	while left > 0.0 and not bites.is_empty():
		var b = bites[bites.size() - 1]
		if b.hp <= left:
			left -= b.hp
			bites.pop_back()
		else:
			b.hp -= left
			var full := 1.3 * pow(b.rmax / 0.17, 2.0)
			b.r = lerpf(0.02, b.rmax, sqrt(clampf(b.hp / full, 0.0, 1.0)))
			left = 0.0
	_dirty = true


func _process(_dt: float) -> void:
	if not _dirty:
		return
	_dirty = false
	var arr := PackedVector4Array()
	arr.resize(MAX_BITES)
	var n := mini(bites.size(), MAX_BITES)
	for i in n:
		var b = bites[i]
		arr[i] = Vector4(b.pos.x, b.pos.y, b.pos.z, b.r)
	for m in _mats:
		m.set_shader_parameter("bites", arr)
		m.set_shader_parameter("bite_count", n)


## Hit points and bites, for the saved run.
func get_state() -> Dictionary:
	var bl: Array = []
	for b in bites:
		bl.append([b.pos.x, b.pos.y, b.pos.z, b.r, b.rmax, b.hp])
	return {"hp": hp, "bites": bl}


func set_state(d: Dictionary) -> void:
	reset()
	hp = clampf(float(d.get("hp", MAX_HP)), 1.0, MAX_HP)
	for a in d.get("bites", []):
		if a is Array and a.size() >= 6 and bites.size() < MAX_BITES:
			bites.append({"pos": Vector3(a[0], a[1], a[2]), "r": float(a[3]), "rmax": float(a[4]), "hp": float(a[5]), "id": _next_id})
			_next_id += 1
	_dirty = true


## Last crumbs vanish (game over).
func crumble() -> Tween:
	gone = true
	var tw := create_tween()
	tw.tween_property(mesh_root, "scale", Vector3(1.1, 0.02, 1.1), 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): mesh_root.visible = false)
	return tw
