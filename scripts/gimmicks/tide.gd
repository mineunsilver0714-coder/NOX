extends Node3D
## 밀물과 썰물: 물높이가 주기적으로 오르내린다. 물에 잠기면 느려지고 체력이 깎인다.

const WATER := preload("res://scripts/water.gdshader")

var size := Vector2(20, 20)
var low := -2.2
var high := 0.5
var period := 16.0
var offset := 0.0
var water: MeshInstance3D
var level := 0.0
var _t := 0.0
var _rising := false
var _tick := 0.0
# 퍼즐 연동: 수위 고정·배수 (기본은 예전처럼 주기 수위)
var id := ""                 # 이 id의 장치가 켜지면(state 1) drain_level로 배수된다
var drain_level := -20.0
var locked := false
var locked_level := 0.0
var drain_speed := 2.5       # m/s
var clean := false           # 맑은 물: 해치지 않고 헤엄칠 수 있다 (던전 수위)


func _ready() -> void:
	_t = offset
	water = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	water.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = WATER
	water.material_override = m
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	level = low
	if id != "":
		PuzzleLink.listen(id, _on_link)


## 수위를 이 높이에 고정한다 (instant면 바로)
func lock_level(v: float, instant := false) -> void:
	locked = true
	locked_level = v
	if instant:
		level = v
		if water != null:
			water.position.y = v


## 배수: 물이 빠지면서 수위가 내려가 고정된다
func drain(instant := false) -> void:
	lock_level(drain_level, instant)
	if not instant:
		Audio.play("water_rise", -2.0, 0.6)
		Game.shake(0.25)


func _on_link(state: int, instant: bool) -> void:
	if state % 2 == 1:
		drain(instant)
	else:
		locked = false


## 0 = 썰물(낮음), 1 = 밀물(높음). 썰물 45% → 오름 10% → 밀물 35% → 내림 10%
func _wave(t: float) -> float:
	var k := fmod(t, period) / period
	if k < 0.45:
		return 0.0
	if k < 0.55:
		return smoothstep(0.45, 0.55, k)
	if k < 0.9:
		return 1.0
	return 1.0 - smoothstep(0.9, 1.0, k)


func _process(delta: float) -> void:
	_t += delta
	if locked:
		level = move_toward(level, locked_level, drain_speed * delta)
		water.position.y = level
		water.visible = level > locked_level + 0.05 or locked_level > low - 1.0
		return
	var w := _wave(_t)
	level = lerpf(low, high, w)
	water.position.y = level
	var rising := w > 0.01 and w < 0.99 and _wave(_t + 0.1) > w
	if rising and not _rising:
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p != null and _inside(p.global_position, 4.0):
			Audio.play("water_rise", -2.0)
			Game.show_hint("tide", "밀물이 들어온다 — 높은 곳으로 피하자")
	_rising = rising


func _inside(pos: Vector3, margin := 0.0) -> bool:
	var l := to_local(pos)
	return absf(l.x) <= size.x * 0.5 + margin and absf(l.z) <= size.y * 0.5 + margin


func _physics_process(delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or p.get("state") == 6 or not _inside(p.global_position):
		return
	var surface := global_position.y + level
	if clean:
		p.set("water_y", surface)
		p.set("water_frame", Engine.get_physics_frames())
		return
	if p.global_position.y < surface - 0.3:
		p.call("add_slow", 0.55)
		_tick -= delta
		if _tick <= 0.0:
			_tick = 1.3
			p.call("hazard_damage", 1, "물이 차갑다")
	else:
		_tick = 0.5
