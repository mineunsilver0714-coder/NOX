extends Node3D
## 거울 정원 퍼즐: 광원에서 나온 빛줄기가 거울에 반사되어 수신기에 닿으면 문이 열린다.
## 거울은 때리면 / 와 \ 사이로 돌아간다. 빛줄기는 지나가는 몹에게 피해를 준다.

const LINE := preload("res://scripts/glow_line.gdshader")

var dir := Vector3.RIGHT          # 월드 방향 (수평)
var mirrors: Array[Node3D] = []
var receivers: Array[Node3D] = []
var max_len := 14.0
var height := 1.0
var segs: Array[MeshInstance3D] = []
var mat: ShaderMaterial
var _t := 0.0
var _dmg_t := 0.0
var path: Array[Vector3] = []


func _ready() -> void:
	mat = ShaderMaterial.new()
	mat.shader = LINE
	mat.set_shader_parameter("tint", Color(1.0, 0.92, 0.55, 1.0))
	mat.set_shader_parameter("energy", 2.2)
	for i in 8:
		var m := MeshInstance3D.new()
		m.mesh = QuadMesh.new()
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)
		segs.append(m)
	# 광원 받침
	var src := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	src.mesh = sm
	src.position.y = height
	src.material_override = Art.glow_material(Color(1.0, 0.92, 0.55), 4.0)
	add_child(src)


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.1
		_trace()
	_dmg_t -= delta
	if _dmg_t <= 0.0:
		_dmg_t = 0.4
		_hurt_enemies()


func _trace() -> void:
	path.clear()
	var pos := global_position + Vector3(0, height, 0)
	var d := Vector3(dir.x, 0, dir.z).normalized()
	path.append(pos)
	var used: Array = []
	for bounce in 8:
		var best_t := max_len
		var best: Node3D = null
		var best_kind := ""
		for m in mirrors + receivers:
			if m in used or not is_instance_valid(m):
				continue
			var to := m.global_position - pos
			to.y = 0
			var t := to.dot(d)
			if t <= 0.05 or t >= best_t:
				continue
			var perp := (to - d * t).length()
			if perp < 0.6:
				best_t = t
				best = m
				best_kind = "mirror" if m in mirrors else "receiver"
		# 벽에 막히는지
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(pos, pos + d * best_t, 1)
		var ex_rids: Array[RID] = []
		for m in mirrors + receivers:
			if is_instance_valid(m) and m is CollisionObject3D:
				ex_rids.append((m as CollisionObject3D).get_rid())
		q.exclude = ex_rids
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			path.append(hit.position)
			break
		if best == null:
			path.append(pos + d * best_t)
			break
		var hitp := Vector3(best.global_position.x, pos.y, best.global_position.z)
		path.append(hitp)
		used.append(best)
		if best_kind == "receiver":
			best.call("energize")
			break
		var n: Vector3 = best.call("normal")
		d = (d - 2.0 * d.dot(n) * n).normalized()
		pos = hitp
	_draw_path()


func _draw_path() -> void:
	for i in segs.size():
		var s := segs[i]
		if i >= path.size() - 1:
			s.visible = false
			continue
		var p0 := path[i]
		var p1 := path[i + 1]
		var length := p0.distance_to(p1)
		if length < 0.05:
			s.visible = false
			continue
		(s.mesh as QuadMesh).size = Vector2(length, 0.35)
		s.global_position = (p0 + p1) * 0.5
		var d := (p1 - p0).normalized()
		s.global_basis = Basis(d, Vector3.UP, d.cross(Vector3.UP)).orthonormalized()
		s.visible = true


func _hurt_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		var n := e as Node3D
		if n == null or not n.call("is_alive"):
			continue
		for i in path.size() - 1:
			var a := path[i]
			var b := path[i + 1]
			var ab := Vector2(b.x - a.x, b.z - a.z)
			var ap := Vector2(n.global_position.x - a.x, n.global_position.z - a.z)
			var k := clampf(ap.dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
			if (Vector2(a.x, a.z) + ab * k).distance_to(Vector2(n.global_position.x, n.global_position.z)) < 0.6:
				n.call("take_hit", 1.0, Vector3.ZERO)
				break
