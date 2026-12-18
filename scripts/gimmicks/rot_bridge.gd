extends AnimatableBody3D
## 회전 교각: 같은 id의 장치(rotor 등)를 때리면 축(Y)을 중심으로 90° 돈다.
## 위에 선 플레이어도 같이 실어 나른다(sync_to_physics + 물리 보간). 상태는 PuzzleLink(Game.opened)로 저장된다.

var id := ""
var size := Vector3(12, 0.6, 3)
var mat: Material
var base_yaw := 0.0          # 상태 0일 때의 회전
var turn := PI * 0.5         # 상태 1일 때 더할 각
var _tw: Tween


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
	# 가장자리 빛: 움직이는 구조물 표시 (발판과 같은 청백색)
	for sx in [-1.0, 1.0]:
		var strip := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(size.x, 0.08, 0.1)
		strip.mesh = sm
		strip.position = Vector3(0, size.y * 0.5 - 0.03, sx * (size.z * 0.5 - 0.05))
		strip.material_override = Art.glow_material(Color(0.75, 0.92, 1.0), 1.0)
		add_child(strip)
	PuzzleLink.listen(id, _on_link)


func _enter_tree() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON


func _on_link(state: int, instant: bool) -> void:
	var target := base_yaw + (turn if state % 2 == 1 else 0.0)
	if _tw != null and _tw.is_valid():
		_tw.kill()
	if instant or not is_inside_tree():
		rotation.y = target
		return
	Audio.play_at("gate", global_position, 0.0)
	Game.shake(0.2)
	_tw = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tw.tween_property(self, "rotation:y", target, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
