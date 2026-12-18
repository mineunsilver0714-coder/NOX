extends Node3D
## 발전소 코어의 생명감. 복구 전: 멈춘 채 가끔 튀는 스파크. 복구 후: 코어가 돌며 맥동하고 고리가 궤도를 돈다.
## (복구 후 발광의 평균은 main._light_stage가 정한 값 그대로다)

var core: MeshInstance3D
var mat: StandardMaterial3D
var active := false
var rings: Array[MeshInstance3D] = []
var _t := 0.0
var _spark := 2.0
var _on_energy := 7.0


func setup(c: MeshInstance3D, m: StandardMaterial3D, col: Color) -> void:
	core = c
	mat = m
	for i in 2:
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.2 + i * 0.35
		tm.outer_radius = 1.26 + i * 0.35
		r.mesh = tm
		r.material_override = Art.glow_material(col.lightened(0.5), 1.4)
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.visible = false
		r.top_level = false
		core.add_child(r)
		rings.append(r)
	_spark = randf_range(1.0, 3.0)


func set_active(on: bool) -> void:
	active = on
	for r in rings:
		r.visible = on
	if core != null and not on:
		core.scale = Vector3.ONE
		core.rotation = Vector3.ZERO


func _process(delta: float) -> void:
	if core == null or not is_instance_valid(core) or not core.is_visible_in_tree():
		return
	_t += delta
	if active:
		core.rotation.y += delta * 1.8
		core.rotation.x = sin(_t * 0.9) * 0.2
		var pulse := sin(_t * 4.0)
		core.scale = Vector3.ONE * (1.0 + 0.07 * pulse)
		mat.emission_energy_multiplier = _on_energy + 0.9 * pulse
		for i in rings.size():
			rings[i].rotation = Vector3(_t * (0.8 + i * 0.5) + i, _t * (1.1 - i * 0.6), i * 1.3)
	else:
		_spark -= delta
		if _spark <= 0.0:
			_spark = randf_range(1.2, 3.2)
			Fx.sparks(core.get_parent(), core.global_position + Vector3(randf_range(-0.4, 0.4), 0.2, randf_range(-0.4, 0.4)), Vector3.UP, Color(0.8, 0.9, 1.0), 6)
			mat.emission_energy_multiplier = 1.2
			get_tree().create_timer(0.06, false).timeout.connect(func():
				if is_instance_valid(self) and not active and mat != null:
					mat.emission_energy_multiplier = 0.05)
