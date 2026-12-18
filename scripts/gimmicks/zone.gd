extends Node3D
## 상자 모양 구역: 바람(주기적 돌풍), 상승 기류, 컨베이어 벨트.
## 노드의 회전이 구역의 방향이다. half = 반쪽 크기 (x, 높이, z).

var half := Vector3(3, 3, 3)
var push := Vector3.ZERO      # 월드 기준 밀어내는 속도
var lift := 0.0               # 위로 띄우는 속도
var cycle := 0.0              # 0이면 항상 켜짐
var on_time := 2.5
var warn := 1.0
var offset := 0.0
var style := "wind"           # wind / updraft / belt
var _t := 0.0
var _on := false
var _was_on := false
var streaks: CPUParticles3D


func _ready() -> void:
	_t = offset
	if style == "belt":
		return
	streaks = CPUParticles3D.new()
	streaks.amount = int(36 * Game.particles_mult()) + 4
	streaks.lifetime = 1.0
	streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	streaks.emission_box_extents = Vector3(half.x, half.y * 0.5, half.z)
	streaks.position.y = half.y * 0.5
	streaks.gravity = Vector3.ZERO
	streaks.local_coords = false
	var q := BoxMesh.new()
	if style == "updraft":
		q.size = Vector3(0.05, 0.6, 0.05)
		streaks.direction = Vector3.UP
		streaks.initial_velocity_min = 4.0
		streaks.initial_velocity_max = 7.0
	else:
		q.size = Vector3(0.7, 0.04, 0.04)
		var d := push.normalized() if push.length() > 0.01 else Vector3.RIGHT
		streaks.direction = d
		streaks.initial_velocity_min = 7.0
		streaks.initial_velocity_max = 11.0
		streaks.particle_flag_align_y = false
	streaks.spread = 6.0
	streaks.mesh = q
	streaks.material_override = Art.glow_material(Color(0.85, 0.92, 1.0), 1.2)
	add_child(streaks)


func active() -> bool:
	if cycle <= 0.0:
		return true
	var t := fmod(_t, cycle)
	return t >= cycle - on_time


func warning() -> bool:
	if cycle <= 0.0:
		return false
	var t := fmod(_t, cycle)
	return t >= cycle - on_time - warn and t < cycle - on_time


func _process(delta: float) -> void:
	_t += delta
	_on = active()
	if streaks:
		streaks.emitting = _on or warning() or cycle <= 0.0
		streaks.speed_scale = 1.0 if _on else 0.35
	if _on and not _was_on and style == "wind":
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p != null and p.global_position.distance_to(global_position) < 16.0:
			Audio.play_at("gust", global_position, 0.0)
			Game.show_hint("gust", "돌풍! 바람 반대쪽으로 버티거나 기둥 뒤에 숨자")
	_was_on = _on


func _physics_process(_delta: float) -> void:
	if not _on:
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	var l := to_local(p.global_position)
	if absf(l.x) <= half.x and absf(l.z) <= half.z and l.y > -0.5 and l.y < half.y * 2.0:
		if push != Vector3.ZERO:
			p.call("add_push", push)
		if lift > 0.0:
			p.call("add_lift", lift)
