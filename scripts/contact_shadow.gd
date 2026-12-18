class_name ContactShadow
extends MeshInstance3D
## 접지 그림자: 발밑 바닥에 깔리는 반투명 타원. 조명·밝기 설정과 무관한 순수 시각 요소다.
## 부모 아래 바닥을 아래로 쏜 광선으로 찾아 따라가며, 높이 떠 있을수록 작고 옅어진다.

static var _tex: GradientTexture2D

var radius := 0.5
var extra_h := 0.0     # 부유 연출로 몸이 더 떠 있는 높이 (m)
var parent_body: Node3D
var _offset := 0
var _ray_t := 0
var _ground_y := 0.0
var _have_ground := false


static func attach(owner_node: Node3D, r: float) -> ContactShadow:
	var s := ContactShadow.new()
	s.radius = r
	s.parent_body = owner_node
	owner_node.add_child(s)
	return s


func _ready() -> void:
	if _tex == null:
		_tex = GradientTexture2D.new()
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0.62))
		g.set_color(1, Color(0, 0, 0, 0.0))
		g.set_offset(0, 0.2)
		_tex.gradient = g
		_tex.fill = GradientTexture2D.FILL_RADIAL
		_tex.fill_from = Vector2(0.5, 0.5)
		_tex.fill_to = Vector2(1.0, 0.5)
		_tex.width = 64
		_tex.height = 64
	var qm := QuadMesh.new()
	qm.size = Vector2(radius * 2.0, radius * 1.3)
	mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _tex
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = -1
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	rotation_degrees = Vector3(-90, 0, 0)
	_offset = randi() % 3


func _physics_process(_d: float) -> void:
	if parent_body == null or not is_instance_valid(parent_body):
		queue_free()
		return
	var pos := parent_body.global_position
	_ray_t += 1
	if _ray_t % 3 == _offset or not _have_ground:
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.6, 0), pos + Vector3(0, -14.0, 0), 1)
		if parent_body is CollisionObject3D:
			q.exclude = [(parent_body as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(q)
		_have_ground = not hit.is_empty()
		if _have_ground:
			_ground_y = hit.position.y
	visible = _have_ground and parent_body.visible
	if not visible:
		return
	var h := maxf(pos.y - _ground_y + extra_h, 0.0)
	var k := clampf(1.0 - h * 0.09, 0.35, 1.0)
	global_position = Vector3(pos.x, _ground_y + 0.035, pos.z)
	scale = Vector3(k, k, k)
	(material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, clampf(1.0 - h * 0.07, 0.3, 1.0))
