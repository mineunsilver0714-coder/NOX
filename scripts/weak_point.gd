extends Node3D
## 보스의 약점: 흡수한 광자가 뭉친 구. 드러났을 때만 터뜨릴 수 있다.
## 1페이즈: 터뜨리면 검게 꺼진 채 보스 둘레를 계속 돈다(go_dark). 모두 검어지면 2페이즈.
## 2페이즈: 검은 구가 다시 맞을 수 있게 되고(revive_dark), 터뜨리면 부서져 사라진다.

signal popped

var hp := 2.0
var exposed := false
var mesh: MeshInstance3D
var mat: StandardMaterial3D
var dark := false         # 1페이즈에서 꺼진 구 (맞지 않는다)
var phase2 := false       # 2페이즈의 검은 구 (맞으면 부서진다)


func _ready() -> void:
	mesh = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.28
	s.height = 0.56
	s.radial_segments = 10
	s.rings = 6
	mesh.mesh = s
	mat = Art.glow_material(Color(0.85, 0.95, 1.0), 1.0)
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	set_exposed(false)


func set_exposed(on: bool) -> void:
	if dark:
		on = false
	exposed = on
	if on:
		add_to_group("weak_points")
		mat.emission_energy_multiplier = 6.0 if not phase2 else 2.2
		mesh.scale = Vector3.ONE * 1.35
	else:
		if is_in_group("weak_points"):
			remove_from_group("weak_points")
		mat.emission_energy_multiplier = 0.8 if not dark else 0.0
		mesh.scale = Vector3.ONE


func take_hit(amount: float) -> void:
	if not exposed or dark:
		return
	hp -= amount
	mesh.scale = Vector3.ONE * 1.7
	var world := get_parent().get_parent()
	Fx.number(world, global_position + Vector3(0, 0.6, 0), str(snappedf(amount, 0.1)).trim_suffix(".0"), Color(1, 1, 1), 56)
	Fx.sparks(world, global_position, Vector3.UP, Color(0.85, 0.95, 1.0), 12)
	Audio.play_at("hit", global_position, 0.0, 1.3)
	if hp <= 0.0:
		remove_from_group("weak_points")
		if phase2:
			Fx.sparks(world, global_position, Vector3.UP, Color(0.6, 0.6, 0.7), 20)
			popped.emit()
			queue_free()
		else:
			go_dark()
			popped.emit()


## 1페이즈에서 터진 구: 빛을 잃고 검게 남는다
func go_dark() -> void:
	dark = true
	exposed = false
	mat.albedo_color = Color(0.04, 0.04, 0.05)
	mat.emission = Color(0.0, 0.0, 0.0)
	mat.emission_energy_multiplier = 0.0
	mesh.scale = Vector3.ONE * 0.9


## 2페이즈: 검은 구가 다시 맞을 수 있게 된다 (테두리만 희미하게 빛난다)
func revive_dark(new_hp: float) -> void:
	dark = false
	phase2 = true
	hp = new_hp
	mat.albedo_color = Color(0.05, 0.05, 0.07)
	mat.emission = Color(0.55, 0.55, 0.7)
	mat.emission_energy_multiplier = 0.4
	mesh.scale = Vector3.ONE
