extends Node3D
## One mouse: hops onto the table, runs to the cheese, nibbles it bite by bite, gets squashed.

enum S { HOP, RUN, EAT, STUN, DEAD }

const KINDS := {
	"grey": {"model": "mouse_grey", "scale": 1.7, "speed": 1.05, "hp": 1, "eat": 2.4, "score": 10, "rmax": 0.19},
	"runner": {"model": "mouse_brown", "scale": 1.45, "speed": 1.75, "hp": 1, "eat": 2.0, "score": 15, "rmax": 0.17, "zigzag": true},
	"helmet": {"model": "mouse_grey", "scale": 1.8, "speed": 1.0, "hp": 2, "eat": 2.4, "score": 20, "rmax": 0.19, "helmet": true},
	"rat": {"model": "rat", "scale": 2.3, "speed": 0.7, "hp": 3, "eat": 4.5, "score": 30, "rmax": 0.25},
	"king": {"model": "king", "scale": 3.4, "speed": 0.55, "hp": 12, "eat": 7.0, "score": 250, "rmax": 0.3, "crown": true},
}

static var _scenes := {}
static var _tail_mat: ShaderMaterial
static var _sil_mat: ShaderMaterial
static var _fur_mat: StandardMaterial3D

var kind := "grey"
var k: Dictionary
var state := S.HOP
var hp := 1
var speed := 1.0
var sc := 1.0
var dir := Vector3.FORWARD
var heading := 0.0
var target := Vector3.ZERO
var world: Node3D
var cheese: Node3D
var model: Node3D
var head: Node3D
var legs: Array[Node3D] = []
var hat: Node3D
var has_helmet := false
var bite_id := -1
var bite_level := 0
var levels: Array = []
var phase := 0.0
var t_state := 0.0
var stun_t := 0.0
var hop_from := Vector3.ZERO
var hop_to := Vector3.ZERO
var zig_phase := 0.0
var push := Vector3.ZERO
var eat_mult := 1.0
var nibble_t := 0.0
var radius := 0.17
var rng := RandomNumberGenerator.new()
var main: Node


func setup(kind_: String, w: Node3D, angle: float, speed_mult: float, m: Node) -> void:
	kind = kind_
	k = KINDS[kind]
	world = w
	main = m
	cheese = w.cheese
	rng.randomize()
	hp = k["hp"]
	sc = k["scale"] * rng.randf_range(0.95, 1.05)
	speed = k["speed"] * speed_mult * rng.randf_range(0.92, 1.08)
	radius = 0.17 * sc
	zig_phase = rng.randf() * TAU
	var mname: String = k["model"]
	if not _scenes.has(mname):
		_scenes[mname] = load("res://assets/models/%s.glb" % mname)
	model = (_scenes[mname] as PackedScene).instantiate()
	add_child(model)
	model.scale = Vector3.ONE * sc
	head = model.find_child("head", true, false)
	for n in ["leg_fl", "leg_fr", "leg_bl", "leg_br"]:
		legs.append(model.find_child(n, true, false))
	var tail: MeshInstance3D = model.find_child("tail", true, false)
	if tail:
		if _tail_mat == null:
			_tail_mat = ShaderMaterial.new()
			_tail_mat.shader = load("res://shaders/tail.gdshader")
		tail.material_override = _tail_mat
	if _sil_mat == null:
		_sil_mat = ShaderMaterial.new()
		_sil_mat.shader = load("res://shaders/silhouette.gdshader")
	if _fur_mat == null:
		_fur_mat = StandardMaterial3D.new()
		_fur_mat.vertex_color_use_as_albedo = true
		_fur_mat.roughness = 0.5
		_fur_mat.metallic_specular = 0.6
		_fur_mat.rim_enabled = true
		_fur_mat.rim = 0.65
		_fur_mat.rim_tint = 0.35
	for n in ["body", "head", "leg_fl", "leg_fr", "leg_bl", "leg_br"]:
		var mi: MeshInstance3D = model.find_child(n, true, false)
		if mi:
			mi.material_override = _fur_mat
			if n == "body" or n == "head":
				mi.material_overlay = _sil_mat
	hat = model.find_child("hat", true, false)
	if k.get("helmet", false):
		_attach("helmet")
		has_helmet = true
	if k.get("crown", false):
		_attach("crown")
	var a := angle
	for i in 12:     # don't climb up right into a teapot
		var tp: Vector3 = world.rim_point(a, -0.3)
		var clear := true
		for ob in world.obstacles:
			if Vector2(tp.x - ob[0], tp.z - ob[1]).length() < ob[2] + radius + 0.2:
				clear = false
		if clear:
			break
		a += 0.25
	hop_from = world.rim_point(a, 0.45) + Vector3(0, -0.55, 0)
	hop_to = world.rim_point(a, -0.3) + Vector3(0, 0.005, 0)
	position = hop_from
	target = Vector3.ZERO
	dir = (Vector3.ZERO - hop_to).normalized()
	heading = atan2(-dir.x, -dir.z)
	rotation.y = heading
	var lv0: float = cheese.y0
	levels = [lv0 + 0.16, lv0 + 0.42, lv0 + 0.68] if sc < 2.0 else ([lv0 + 0.22, lv0 + 0.58] if sc < 3.0 else [lv0 + 0.3, lv0 + 0.62])
	state = S.HOP
	t_state = 0.0


func _attach(n: String) -> void:
	if hat == null:
		return
	if not _scenes.has(n):
		_scenes[n] = load("res://assets/models/%s.glb" % n)
	var acc: Node3D = (_scenes[n] as PackedScene).instantiate()
	acc.name = n
	hat.add_child(acc)


func alive() -> bool:
	return state != S.DEAD


func eating() -> bool:
	return state == S.EAT


func fwd() -> Vector3:
	return Vector3(-sin(heading), 0, -cos(heading))


func mouth_point(y: float) -> Vector3:
	var p := position + fwd() * (0.3 * sc)
	p.y = y
	return p


func _process(dt: float) -> void:
	t_state += dt
	if cheese.gone and state != S.DEAD and state != S.HOP:
		# the cheese is gone: happy hops
		phase += dt * 9.0
		model.position.y = absf(sin(phase)) * 0.12 * sc
		model.rotation.x = 0.0
		rotation.y += dt * 2.5
		return
	match state:
		S.HOP:
			var t := clampf(t_state / 0.5, 0.0, 1.0)
			position = hop_from.lerp(hop_to, t)
			position.y = lerpf(hop_from.y, hop_to.y, t) + sin(t * PI) * 0.55
			model.rotation.x = lerpf(-0.6, 0.0, t)
			if t >= 1.0:
				_go(S.RUN)
				if rng.randf() < 0.5:
					Sfx.play_var("squeak%d" % rng.randi_range(0, 2), -14.0, 0.15)
		S.RUN:
			_run(dt)
		S.EAT:
			_eat(dt)
		S.STUN:
			stun_t -= dt
			model.rotation.z = sin(t_state * 18.0) * 0.12 * clampf(stun_t, 0.0, 1.0)
			_slide(dt)
			if stun_t <= 0.0:
				model.rotation.z = 0.0
				_go(S.RUN)
		S.DEAD:
			pass


func _go(s: int) -> void:
	state = s
	t_state = 0.0


func _run(dt: float) -> void:
	var to := target - position
	to.y = 0.0
	if to.length() < 0.12:
		# reached the middle without meeting cheese: pick some remaining cheese
		target = cheese.random_solid_point(rng, levels[0])
		target.y = 0.0
		to = target - position
		to.y = 0.0
	var want := to.normalized()
	if k.get("zigzag", false) and to.length() > 1.6:
		var side := Vector3(-want.z, 0, want.x)
		want = (want + side * sin(t_state * 3.2 + zig_phase) * 0.9).normalized()
	want += push
	push = Vector3.ZERO
	# steer around the teapot, cup, jar...
	for ob in world.obstacles:
		var c := Vector3(ob[0], 0.0, ob[1])
		var rel := position - c
		rel.y = 0.0
		var dist := rel.length()
		var rr: float = ob[2] + radius + 0.1
		if dist < rr + 0.7 and dist > 0.001:
			var away := rel / dist
			if want.dot(-away) > -0.2:
				var tang := Vector3(-away.z, 0.0, away.x)
				if tang.dot(want) < 0.0:
					tang = -tang
				var w := clampf((rr + 0.7 - dist) / 0.7, 0.0, 1.0)
				want = (want + tang * w * 1.6 + away * w * 0.4).normalized()
	var wa := atan2(-want.x, -want.z)
	heading = lerp_angle(heading, wa, clampf(dt * 8.0, 0.0, 1.0))
	rotation.y = heading
	var step := fwd() * speed * dt
	# stop at the cheese surface
	if cheese.is_solid(mouth_point(levels[0]) + step):
		_start_eating()
		return
	position += step
	_resolve_obstacles()
	position.y = world.ground_y(position.x, position.z)
	phase += dt * speed * 26.0 / sc
	_animate_run()


func _resolve_obstacles() -> void:
	for ob in world.obstacles:
		var rel := Vector2(position.x - ob[0], position.z - ob[1])
		var rr: float = ob[2] + radius * 0.8
		if rel.length() < rr and rel.length() > 0.001:
			rel = rel.normalized() * rr
			position.x = ob[0] + rel.x
			position.z = ob[1] + rel.y
	if not world.on_table(position.x, position.z, 0.15):
		var k := 1.0 / sqrt(pow(position.x / (world.table_rx - 0.15), 2) + pow(position.z / (world.table_rz - 0.15), 2))
		position.x *= k
		position.z *= k


func _slide(dt: float) -> void:
	position += push * dt
	if state != S.HOP:
		_resolve_obstacles()
	push = push.move_toward(Vector3.ZERO, dt * 2.0)
	position.y = world.ground_y(position.x, position.z)


func _animate_run() -> void:
	var s := sin(phase)
	var c := cos(phase)
	if legs.size() == 4 and legs[0]:
		legs[0].rotation.x = s * 0.8
		legs[3].rotation.x = s * 0.8
		legs[1].rotation.x = -s * 0.8
		legs[2].rotation.x = -s * 0.8
	model.position.y = absf(c) * 0.018 * sc
	model.rotation.x = lerpf(model.rotation.x, 0.0, 0.2)
	if head:
		head.rotation.x = c * 0.06


func _start_eating() -> void:
	_go(S.EAT)
	bite_level = 0
	bite_id = -1
	for l in legs:
		if l:
			l.rotation.x = 0.0


func _eat(dt: float) -> void:
	if bite_id < 0 or cheese.get_bite(bite_id) == null:
		var lv: float = levels[bite_level]
		var bp := mouth_point(lv) + fwd() * (0.05 * sc)
		bite_id = cheese.new_bite(bp, k["rmax"])
	var going: bool = cheese.eat(bite_id, k["eat"] * eat_mult * dt)
	# rear up for the higher bites
	var lift := float(bite_level) / maxf(1.0, levels.size() - 1.0)
	model.rotation.x = lerpf(model.rotation.x, -0.55 * lift, dt * 6.0)
	if head:
		head.rotation.x = -0.18 + sin(t_state * 24.0) * 0.22
	model.position.y = absf(sin(t_state * 12.0)) * 0.008 * sc
	nibble_t -= dt
	if nibble_t <= 0.0:
		nibble_t = rng.randf_range(0.25, 0.5)
		main.on_nibble(self)
	if not going:
		bite_id = -1
		bite_level += 1
		if bite_level >= levels.size():
			bite_level = 0
			if not cheese.is_solid(mouth_point(levels[0]) + fwd() * 0.05):
				_go(S.RUN)


## Slipper hit. Returns "kill", "hurt" or "helmet".
func hit(from: Vector3, stun_only := false) -> String:
	if state == S.DEAD:
		return ""
	var away := position - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else fwd() * -1.0
	if stun_only:
		_stun(1.2, away * 0.5)
		return "stun"
	if has_helmet:
		has_helmet = false
		hp -= 1
		var h := hat.get_node_or_null("helmet") if hat else null
		if h:
			main.fx.fly_off(h, away)
		_stun(0.5, away * 1.0)
		return "helmet"
	hp -= 1
	if hp > 0:
		_stun(0.65, away * 1.2)
		var tw := create_tween()
		tw.tween_property(model, "scale", Vector3(1.3, 0.45, 1.3) * sc, 0.05)
		tw.tween_property(model, "scale", Vector3.ONE * sc, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		return "hurt"
	_die()
	return "kill"


func _stun(t: float, knock: Vector3) -> void:
	stun_t = t
	push = knock
	bite_id = -1
	_go(S.STUN)
	main.fx.stars(self, 0.32 * sc, t)


func _die() -> void:
	_go(S.DEAD)
	for n in ["body", "head"]:
		var mi: MeshInstance3D = model.find_child(n, true, false)
		if mi:
			mi.material_overlay = null
	model.rotation = Vector3(0, 0, 0)
	var tw := create_tween()
	tw.tween_property(model, "scale", Vector3(1.45 * sc, 0.13 * sc, 1.45 * sc), 0.06)
	tw.tween_interval(0.55)
	tw.tween_callback(func():
		main.fx.puff(global_position + Vector3(0, 0.08, 0), sc)
		main.fx.ghost(model, global_transform, sc)
		Sfx.play_var("poof", -10.0, 0.2)
		queue_free())
	main.fx.stars(self, 0.12 * sc, 0.6)


func trap_kill() -> void:
	if state == S.DEAD:
		return
	_die()
