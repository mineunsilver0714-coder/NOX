extends Node3D
## 전기 아크: 두 기둥 사이에 주기적으로 전류가 흐른다. 발목 높이라 점프로 넘거나 굴러서 피한다.

const LINE := preload("res://scripts/glow_line.gdshader")

var a := Vector3.ZERO
var b := Vector3.ZERO
var cycle := 3.2
var on_time := 1.3
var warn := 0.7
var offset := 0.0
var height := 0.45
var beam: MeshInstance3D
var mat: ShaderMaterial
var _t := 0.0
var _state := -1


func _ready() -> void:
	_t = offset
	for p in [a, b]:
		var sb := StaticBody3D.new()
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.5, 1.6, 0.5)
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.3, 0.3, 0.36)
		mi.material_override = m
		sb.add_child(mi)
		var tip := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.44
		tip.mesh = sm
		tip.position.y = 0.95
		tip.material_override = Art.glow_material(Color(0.6, 0.95, 1.0), 2.5)
		sb.add_child(tip)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = bm.size
		cs.shape = bs
		sb.add_child(cs)
		add_child(sb)
		sb.global_position = p + Vector3(0, 0.8, 0)
	beam = MeshInstance3D.new()
	var q := QuadMesh.new()
	var length := a.distance_to(b)
	q.size = Vector2(length, 0.5)
	beam.mesh = q
	mat = ShaderMaterial.new()
	mat.shader = LINE
	mat.set_shader_parameter("tint", Color(0.55, 0.95, 1.0, 1.0))
	beam.material_override = mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	var mid := (a + b) * 0.5
	beam.global_position = mid + Vector3(0, height, 0)
	var d := (b - a).normalized()
	beam.global_basis = Basis(d, Vector3.UP, d.cross(Vector3.UP)).orthonormalized()
	beam.visible = false


func _process(delta: float) -> void:
	_t += delta
	var t := fmod(_t, cycle)
	var st := 0
	if t >= cycle - on_time:
		st = 2
	elif t >= cycle - on_time - warn:
		st = 1
	if st != _state:
		_state = st
		beam.visible = st > 0
		mat.set_shader_parameter("flicker", 0.7 if st == 1 else 0.0)
		mat.set_shader_parameter("energy", 1.2 if st == 1 else 4.0)
		mat.set_shader_parameter("tint", Color(0.55, 0.95, 1.0, 0.35 if st == 1 else 1.0))
		if st == 2:
			var p := get_tree().get_first_node_in_group("player") as Node3D
			if p != null and p.global_position.distance_to(beam.global_position) < 12.0:
				Audio.play_at("zap", beam.global_position, -4.0)
	if st == 2:
		_check()


func _check() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or p.get("state") == 6:
		return
	var pp := p.global_position
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ap := Vector2(pp.x - a.x, pp.z - a.z)
	var k := clampf(ap.dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	var closest := Vector2(a.x, a.z) + ab * k
	var feet := pp.y - a.y
	if closest.distance_to(Vector2(pp.x, pp.z)) < 0.55 and feet < height + 0.35 and feet > -0.8:
		p.call("receive_attack", self, 1, true)
