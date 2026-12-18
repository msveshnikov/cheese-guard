extends Node3D
## The house slipper: hovers over the aim point, slams down on a tap/click.

signal impact(pos: Vector3, on: String)

enum S { HOVER, DOWN, HOLD, UP }

const HOVER_H := 1.5
const YAW := 50.0
var state := S.HOVER
var aim := Vector3(0, 0, 2.2)
var aim_on := "table"
var t := 0.0
var radius := 0.45
var model: Node3D
var marker: MeshInstance3D
var marker_mat: StandardMaterial3D
var _slam_from := Vector3.ZERO
var _slam_to := Vector3.ZERO
var _cur := Vector3(0, HOVER_H, 2.2)
var visible_hover := true


func _ready() -> void:
	model = (load("res://assets/models/slipper.glb") as PackedScene).instantiate()
	add_child(model)
	marker = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	marker.mesh = pm
	var g := Gradient.new()
	g.set_color(0, Color(0.15, 0.08, 0.04, 0.32))
	g.set_color(1, Color(0.15, 0.08, 0.04, 0.0))
	g.add_point(0.78, Color(0.15, 0.08, 0.04, 0.26))
	g.add_point(0.86, Color(0.15, 0.08, 0.04, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	marker_mat = StandardMaterial3D.new()
	marker_mat.albedo_texture = gt
	marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override = marker_mat
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)
	set_radius(radius)


func set_radius(r: float) -> void:
	radius = r
	model.scale = Vector3.ONE * (r / 0.45) * 1.25
	marker.scale = Vector3.ONE * r / 0.86


func set_aim(p: Vector3, on: String) -> void:
	aim = p
	aim_on = on


func busy() -> bool:
	return state != S.HOVER


func slam(p: Vector3, on: String) -> void:
	aim = p
	aim_on = on
	state = S.DOWN
	t = 0.0
	_slam_from = Vector3(p.x, p.y + HOVER_H * 0.8, p.z + 0.15)
	_slam_to = p
	Sfx.play_var("whoosh", -8.0, 0.1)


func _process(dt: float) -> void:
	t += dt
	marker.position = aim + Vector3(0, 0.012, 0)
	marker.visible = visible_hover and aim_on != "off"
	match state:
		S.HOVER:
			var want := aim + Vector3(0, HOVER_H, 0.25)
			_cur = _cur.lerp(want, clampf(dt * 16.0, 0.0, 1.0))
			model.position = _cur + Vector3(0, sin(Time.get_ticks_msec() * 0.004) * 0.03, 0)
			model.rotation = Vector3(deg_to_rad(-12), deg_to_rad(YAW), sin(Time.get_ticks_msec() * 0.003) * 0.05)
			model.visible = visible_hover
		S.DOWN:
			var k := clampf(t / 0.07, 0.0, 1.0)
			model.visible = true
			model.position = _slam_from.lerp(_slam_to, k * k)
			model.rotation = Vector3(deg_to_rad(lerpf(-12.0, 0.0, k)), deg_to_rad(YAW), 0)
			if k >= 1.0:
				state = S.HOLD
				t = 0.0
				model.scale = Vector3(1.08, 0.8, 1.08) * (radius / 0.45) * 1.25
				impact.emit(_slam_to, aim_on)
		S.HOLD:
			if t >= 0.09:
				state = S.UP
				t = 0.0
				model.scale = Vector3.ONE * (radius / 0.45) * 1.25
		S.UP:
			var k := clampf(t / 0.16, 0.0, 1.0)
			var want := aim + Vector3(0, HOVER_H, 0.25)
			model.position = _slam_to.lerp(want, 1.0 - (1.0 - k) * (1.0 - k))
			model.rotation = Vector3(deg_to_rad(lerpf(0.0, -12.0, k)), deg_to_rad(YAW), 0)
			if k >= 1.0:
				_cur = model.position
				state = S.HOVER
