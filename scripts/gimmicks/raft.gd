extends AnimatableBody3D
## 뜨는 발판: 연결된 물(Tide)의 수면을 따라 오르내린다. 물이 바닥보다 낮으면 바닥(min_y)에 얹혀 있다.
## 위에 선 플레이어를 함께 실어 올린다 (물의 신전의 수위 퍼즐).

var tide: Node3D
var size := Vector3(3, 0.5, 3)
var min_y := -10.0
var max_y := 10.0
var mat: Material


func _ready() -> void:
	sync_to_physics = true
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	add_child(cs)
	var rim := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(size.x + 0.06, 0.06, size.z + 0.06)
	rim.mesh = rm
	rim.position.y = size.y * 0.5 - 0.02
	rim.material_override = Art.glow_material(Color(0.6, 0.9, 1.0), 0.5)
	add_child(rim)
	global_position.y = _target()


func _enter_tree() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON


func _target() -> float:
	if tide == null or not is_instance_valid(tide):
		return min_y
	var surf: float = tide.global_position.y + float(tide.get("level"))
	return clampf(surf - size.y * 0.3, min_y, max_y)


func _physics_process(_delta: float) -> void:
	global_position.y = _target()
