extends AnimatableBody3D
## 셰터·솟는 다리 (같은 id의 장치 상태에 따라 열고 닫힌다).
## parity: 0이면 상태 짝수(0)일 때 열림, 1이면 홀수(1)일 때 열림 → 제어반 하나로 홀짝 셔터를 엇갈려 연다.
## solid_when_open = false: 셔터(열리면 땅속으로 내려가 길이 난다)
## solid_when_open = true : 솟는 다리(열리면 아래에서 올라와 발판이 된다)
## 닫히는(단단해지는) 순간 플레이어가 그 자리에 있으면 비킬 때까지 기다린다 (끼임 방지).

var id := ""
var parity := 1
var solid_when_open := false
var size := Vector3(4, 3, 0.6)
var mat: Material
var sink := 0.0              # 숨을 때 내려가는 깊이 (0이면 size.y + 0.4)
var home := Vector3.ZERO     # 단단할 때의 위치 (월드)
var _solid := true
var _want := true
var _tw: Tween
var cs: CollisionShape3D


func _ready() -> void:
	sync_to_physics = true
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	add_child(mi)
	cs = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	add_child(cs)
	# 가장자리 빛 (윗면 네 변만): 움직이는 구조물 표시
	var edge_col := Color(0.3, 0.95, 0.9) if solid_when_open else Color(1.0, 0.74, 0.25)
	for e in [[Vector3(size.x, 0.08, 0.1), Vector3(0, 0, size.z * 0.5 - 0.05)], [Vector3(size.x, 0.08, 0.1), Vector3(0, 0, -size.z * 0.5 + 0.05)],
			[Vector3(0.1, 0.08, size.z), Vector3(size.x * 0.5 - 0.05, 0, 0)], [Vector3(0.1, 0.08, size.z), Vector3(-size.x * 0.5 + 0.05, 0, 0)]]:
		var strip := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = e[0]
		strip.mesh = sm
		strip.position = (e[1] as Vector3) + Vector3(0, size.y * 0.5 - 0.02, 0)
		strip.material_override = Art.glow_material(edge_col, 0.9)
		add_child(strip)
	home = global_position
	if sink <= 0.0:
		sink = size.y + 0.4
	PuzzleLink.listen(id, _on_link)


func _on_link(state: int, instant: bool) -> void:
	var is_open := (state % 2) == parity
	_want = is_open == solid_when_open
	if instant or not is_inside_tree():
		_apply(_want, true)


func _physics_process(_delta: float) -> void:
	if _want == _solid:
		return
	if _want and _player_inside():
		return
	_apply(_want, false)


func _apply(solid: bool, instant: bool) -> void:
	_solid = solid
	var target := home if solid else home - Vector3(0, sink, 0)
	if _tw != null and _tw.is_valid():
		_tw.kill()
	if instant:
		global_position = target
		visible = solid
		cs.disabled = not solid
		return
	visible = true
	cs.disabled = false
	Audio.play_at("gate", global_position, -2.0)
	_tw = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tw.tween_property(self, "global_position", target, 1.0).set_trans(Tween.TRANS_QUAD)
	if not solid:
		_tw.tween_callback(func():
			if is_instance_valid(self) and not _solid:
				visible = false
				cs.disabled = true)


func _player_inside() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	var l: Vector3 = global_transform.basis.inverse() * (p.global_position - home)
	return absf(l.x) < size.x * 0.5 + 0.4 and absf(l.z) < size.z * 0.5 + 0.4 and l.y > -size.y * 0.5 - 1.0 and l.y < size.y * 0.5 + 0.2
