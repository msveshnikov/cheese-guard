extends Node3D
## Cartoon effects made from simple meshes and tweens (renderer-independent, cheap on phones).

var world: Node3D
var _star_mesh: ArrayMesh
var _star_mat: StandardMaterial3D
var _puff_mesh: SphereMesh
var _crumb_mesh: BoxMesh
var _crumb_mat: StandardMaterial3D
var _ring_mesh: TorusMesh
var _font: Font
var crumbs: Array = []     # [node, vel, life]
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	_star_mesh = _make_star()
	_star_mat = StandardMaterial3D.new()
	_star_mat.albedo_color = Color(1.0, 0.86, 0.2)
	_star_mat.emission_enabled = true
	_star_mat.emission = Color(1.0, 0.75, 0.1)
	_star_mat.emission_energy_multiplier = 0.6
	_star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_puff_mesh = SphereMesh.new()
	_puff_mesh.radius = 0.5
	_puff_mesh.height = 1.0
	_puff_mesh.radial_segments = 12
	_puff_mesh.rings = 6
	_crumb_mesh = BoxMesh.new()
	_crumb_mesh.size = Vector3(0.035, 0.03, 0.035)
	_crumb_mat = StandardMaterial3D.new()
	_crumb_mat.albedo_color = Color(1.0, 0.85, 0.45)
	_crumb_mat.roughness = 0.6
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.86
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = 32
	_ring_mesh.ring_segments = 6
	_font = load("res://assets/fonts/Rubik.ttf")


func _make_star() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	for i in 10:
		var a := TAU * i / 10.0 - PI / 2
		var r := 0.05 if i % 2 == 0 else 0.022
		pts.append(Vector3(cos(a) * r, sin(a) * r, 0))
	for side in [1.0, -1.0]:
		var c := Vector3(0, 0, 0.012 * side)
		for i in 10:
			var a := pts[i]
			var b := pts[(i + 1) % 10]
			st.set_normal(Vector3(0, 0, side))
			if side > 0:
				st.add_vertex(c); st.add_vertex(a); st.add_vertex(b)
			else:
				st.add_vertex(c); st.add_vertex(b); st.add_vertex(a)
	return st.commit()


func _unshaded(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Stars circling above a (moving) node for `t` seconds.
func stars(parent: Node3D, h: float, t: float) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(0, h + 0.18, 0)
	parent.add_child(holder)
	for i in 3:
		var s := MeshInstance3D.new()
		s.mesh = _star_mesh
		s.material_override = _star_mat
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := TAU * i / 3.0
		s.position = Vector3(cos(a) * 0.14, 0, sin(a) * 0.14)
		s.scale = Vector3.ONE * 1.3
		holder.add_child(s)
	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_property(holder, "rotation:y", TAU * 2.0 * t, t)
	tw.tween_property(holder, "scale", Vector3.ONE * 0.2, 0.2).set_delay(maxf(0.0, t - 0.2))
	tw.chain().tween_callback(holder.queue_free)


func puff(pos: Vector3, s: float) -> void:
	for i in 8:
		var m := MeshInstance3D.new()
		m.mesh = _puff_mesh
		var mat := _unshaded(Color(1, 1, 1, 0.85))
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		var a := TAU * i / 8.0 + rng.randf() * 0.4
		var d := Vector3(cos(a), rng.randf_range(0.3, 0.9), sin(a))
		m.position = pos
		m.scale = Vector3.ONE * 0.08 * s
		var tw := m.create_tween()
		tw.set_parallel(true)
		tw.tween_property(m, "position", pos + d * 0.22 * s, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(m, "scale", Vector3.ONE * rng.randf_range(0.14, 0.2) * s, 0.35)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.4).set_delay(0.1)
		tw.chain().tween_callback(m.queue_free)


func ghost(model: Node3D, xf: Transform3D, s: float) -> void:
	var g: Node3D = model.duplicate()
	add_child(g)
	g.global_transform = xf
	g.scale = Vector3.ONE * s
	g.position.y += 0.05
	var mat := _unshaded(Color(0.92, 0.97, 1.0, 0.55))
	mat.no_depth_test = false
	_override(g, mat)
	var halo := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.05
	tm.outer_radius = 0.065
	halo.mesh = tm
	var hm := _unshaded(Color(1.0, 0.9, 0.3, 0.9))
	halo.material_override = hm
	halo.position = Vector3(0, 0.36, -0.1)
	g.add_child(halo)
	var start := g.position
	var tw := g.create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(t: float):
		g.position = start + Vector3(sin(t * 9.0) * 0.12 * s, t * 1.4, 0)
		g.rotation.z = sin(t * 9.0) * 0.25, 0.0, 1.0, 1.3)
	tw.tween_property(mat, "albedo_color:a", 0.0, 1.3).set_ease(Tween.EASE_IN)
	tw.tween_property(hm, "albedo_color:a", 0.0, 1.3).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(g.queue_free)


func _override(n: Node, mat: Material) -> void:
	if n is GeometryInstance3D:
		n.material_override = mat
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_override(c, mat)


func fly_off(n: Node3D, away: Vector3) -> void:
	var xf := n.global_transform
	n.get_parent().remove_child(n)
	add_child(n)
	n.global_transform = xf
	var start := n.position
	var dirv := (away + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))).normalized()
	var tw := n.create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(t: float):
		n.position = start + dirv * t * 1.6 + Vector3(0, sin(t * PI) * 0.9 - t * 0.6, 0)
		n.rotation = Vector3(t * 9.0, t * 5.0, 0), 0.0, 1.0, 0.9)
	tw.tween_property(n, "scale", n.scale * 0.6, 0.9).set_delay(0.4)
	tw.chain().tween_callback(n.queue_free)


func dust_ring(pos: Vector3, r: float, col := Color(1.0, 0.95, 0.85, 0.7)) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _ring_mesh
	var mat := _unshaded(col)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.position = pos + Vector3(0, 0.02, 0)
	m.scale = Vector3(r * 0.6, 0.3, r * 0.6)
	var tw := m.create_tween()
	tw.set_parallel(true)
	tw.tween_property(m, "scale", Vector3(r * 1.5, 0.1, r * 1.5), 0.32).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.32)
	tw.chain().tween_callback(m.queue_free)


## Cartoon "whack" at the slipper's landing: a flat star flash and dust puffs thrown sideways.
func impact_flash(pos: Vector3, r: float, power := 1.0) -> void:
	var star := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 12
	for i in n * 2:
		var a0 := TAU * i / (n * 2.0)
		var a1 := TAU * (i + 1) / (n * 2.0)
		var r0 := 1.0 if i % 2 == 0 else 0.45
		var r1 := 0.45 if i % 2 == 0 else 1.0
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(cos(a1) * r1, 0, sin(a1) * r1))
		st.add_vertex(Vector3(cos(a0) * r0, 0, sin(a0) * r0))
	star.mesh = st.commit()
	var mat := _unshaded(Color(1.0, 0.97, 0.75, 0.85))
	star.material_override = mat
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(star)
	star.position = pos + Vector3(0, 0.03, 0)
	star.rotation.y = rng.randf() * TAU
	star.scale = Vector3.ONE * r * 0.5
	var tw := star.create_tween()
	tw.set_parallel(true)
	tw.tween_property(star, "scale", Vector3.ONE * r * 1.7 * power, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.22).set_delay(0.04)
	tw.chain().tween_callback(star.queue_free)
	for i in 10:
		var m := MeshInstance3D.new()
		m.mesh = _puff_mesh
		var pm := _unshaded(Color(1, 0.96, 0.9, 0.75))
		m.material_override = pm
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		var a := TAU * i / 10.0 + rng.randf() * 0.3
		var dirv := Vector3(cos(a), 0.15, sin(a))
		m.position = pos + dirv * r * 0.7 + Vector3(0, 0.05, 0)
		m.scale = Vector3.ONE * 0.1
		var t2 := m.create_tween()
		t2.set_parallel(true)
		t2.tween_property(m, "position", pos + dirv * r * (1.6 + rng.randf() * 0.5) * power + Vector3(0, 0.15, 0), 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t2.tween_property(m, "scale", Vector3.ONE * rng.randf_range(0.14, 0.24) * power, 0.4)
		t2.tween_property(pm, "albedo_color:a", 0.0, 0.42).set_delay(0.12)
		t2.chain().tween_callback(m.queue_free)


func crumb_burst(pos: Vector3, n: int, col := Color(1.0, 0.85, 0.45), power := 1.0) -> void:
	for i in n:
		if crumbs.size() > 120:
			return
		var m := MeshInstance3D.new()
		m.mesh = _crumb_mesh
		m.material_override = _crumb_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		m.position = pos
		m.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)
		var a := rng.randf() * TAU
		var v := Vector3(cos(a) * rng.randf_range(0.2, 0.7), rng.randf_range(0.6, 1.4), sin(a) * rng.randf_range(0.2, 0.7)) * power
		crumbs.append([m, v, rng.randf_range(0.9, 1.6)])


func float_text(pos: Vector3, text: String, col := Color(1, 1, 1), size := 64, dur := 0.9) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = _font
	l.font_size = size
	l.outline_size = 14
	l.modulate = col
	l.outline_modulate = Color(0.25, 0.12, 0.05, 1.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.pixel_size = 0.006
	l.render_priority = 10
	l.outline_render_priority = 9
	add_child(l)
	l.position = pos + Vector3(0, 0.4, 0)
	l.scale = Vector3.ONE * 0.4
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 0.6, dur)
	tw.tween_property(l, "modulate:a", 0.0, dur * 0.4).set_delay(dur * 0.6)
	tw.tween_property(l, "outline_modulate:a", 0.0, dur * 0.4).set_delay(dur * 0.6)
	tw.chain().tween_callback(l.queue_free)


func _process(dt: float) -> void:
	var i := crumbs.size() - 1
	while i >= 0:
		var c: Array = crumbs[i]
		var m: MeshInstance3D = c[0]
		var v: Vector3 = c[1]
		c[2] -= dt
		var gy: float = world.ground_y(m.position.x, m.position.z) + 0.015 if world else 0.0
		if m.position.y > gy or v.y > 0.0:
			v.y -= 5.5 * dt
			m.position += v * dt
			m.rotation.x += dt * 8.0
			if m.position.y < gy:
				m.position.y = gy
				v = Vector3(v.x * 0.3, 0, v.z * 0.3)
			c[1] = v
		if c[2] < 0.3:
			m.scale = Vector3.ONE * maxf(0.01, c[2] / 0.3)
		if c[2] <= 0.0:
			m.queue_free()
			crumbs.remove_at(i)
		i -= 1


func clear_all() -> void:
	for c in crumbs:
		c[0].queue_free()
	crumbs.clear()
