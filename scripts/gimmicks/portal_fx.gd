extends Node3D
## 포탈의 생명감: 면이 일렁이고, 바깥 고리가 숨 쉬듯 커졌다 작아지며, 안쪽 고리 둘이 엇갈려 돈다.
## 빛 알갱이가 천천히 빨려 들어간다. (밝기 평균은 예전과 같다)

var ring: MeshInstance3D
var disc: MeshInstance3D
var inner: Array[MeshInstance3D] = []
var _t := 0.0
var _phase := 0.0


func setup(r: MeshInstance3D, d: MeshInstance3D, col: Color) -> void:
	ring = r
	disc = d
	_phase = randf() * TAU
	for i in 2:
		var m := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.62 - i * 0.18
		tm.outer_radius = 0.67 - i * 0.18
		m.mesh = tm
		m.rotation_degrees = Vector3(90, 0, 0)
		m.position = Vector3(0, 1.4, 0.0)
		m.material_override = Art.glow_material(col.lightened(0.5), 1.0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		inner.append(m)
	# 안으로 빨려 드는 빛 알갱이
	var p := CPUParticles3D.new()
	p.amount = maxi(4, int(10 * Game.particles_mult()))
	p.lifetime = 1.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.5
	p.gravity = Vector3.ZERO
	p.radial_accel_min = -1.4
	p.radial_accel_max = -0.8
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var sm := SphereMesh.new()
	sm.radius = 0.04
	sm.height = 0.08
	sm.radial_segments = 4
	sm.rings = 2
	p.mesh = sm
	p.material_override = Art.glow_material(col.lightened(0.5), 3.0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = Vector3(0, 1.4, 0)
	p.visibility_range_end = 52.0
	add_child(p)


func _process(delta: float) -> void:
	_t += delta
	var b := sin(_t * 2.2 + _phase)
	if ring != null:
		ring.scale = Vector3(1.0 + 0.035 * b, 1.0 + 0.035 * b, 1.0 - 0.1 * b)
	if disc != null:
		disc.scale = Vector3(1.0 + 0.04 * sin(_t * 3.1), 1.0, 1.0 + 0.04 * sin(_t * 3.1 + 1.6))
	for i in inner.size():
		inner[i].rotation.z += delta * (1.4 if i == 0 else -2.1)
		inner[i].rotation.x = PI * 0.5 + sin(_t * 1.6 + i * 2.0) * 0.12
