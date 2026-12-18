extends StaticBody3D
## 문: 열리면 땅속으로 내려간다. 한 번 열린 문은 저장된다.

var id := ""
var size := Vector3(4, 3, 0.6)
var mat: Material
var mesh: MeshInstance3D
var cs: CollisionShape3D


func _ready() -> void:
	mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = mat
	mesh.position.y = size.y * 0.5
	add_child(mesh)
	# 빗장 무늬
	for i in 3:
		var bar := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(size.x * 0.9, 0.12, size.z + 0.06)
		bar.mesh = b
		bar.position.y = 0.6 + i * (size.y - 0.8) / 2.0
		bar.material_override = Art.glow_material(Color(1.0, 0.85, 0.45), 0.8)
		mesh.add_child(bar)
	cs = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position.y = size.y * 0.5
	add_child(cs)
	if id != "" and Game.opened.has(id):
		_set_open()


func _set_open() -> void:
	mesh.position.y = -size.y * 0.5
	cs.disabled = true
	visible = false


func open() -> void:
	if cs.disabled:
		return
	if id != "":
		Game.opened[id] = true
	Audio.play_at("gate", global_position, 2.0)
	Game.shake(0.15)
	cs.set_deferred("disabled", true)
	var tw := create_tween()
	tw.tween_property(mesh, "position:y", -size.y * 0.5, 1.0).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(hide)
