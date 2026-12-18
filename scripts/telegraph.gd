extends Node3D
## 바닥 표시 하나: 부채꼴(근접 공격), 직사각형(돌진·탄), 원(내려찍기)

const SHADER := preload("res://scripts/telegraph.gdshader")

var mesh: MeshInstance3D
var mat: ShaderMaterial
var flashing := false


func _init() -> void:
	mesh = MeshInstance3D.new()
	mesh.mesh = PlaneMesh.new()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	mesh.material_override = mat
	mesh.position.y = 0.05
	add_child(mesh)
	visible = false


func sector(radius: float, half_angle: float, inner := 0.0) -> void:
	(mesh.mesh as PlaneMesh).size = Vector2(radius * 2.0, radius * 2.0)
	mesh.position = Vector3(0, 0.05, 0)
	mat.set_shader_parameter("shape", 0)
	mat.set_shader_parameter("half_angle", half_angle)
	mat.set_shader_parameter("inner", inner)


func rect(width: float, length: float) -> void:
	(mesh.mesh as PlaneMesh).size = Vector2(width, length)
	mesh.position = Vector3(0, 0.05, -length * 0.5)
	mat.set_shader_parameter("shape", 1)


func circle(radius: float) -> void:
	(mesh.mesh as PlaneMesh).size = Vector2(radius * 2.0, radius * 2.0)
	mesh.position = Vector3(0, 0.05, 0)
	mat.set_shader_parameter("shape", 2)


## 앞쪽(-Z)이 dir을 보도록 돌린다.
func aim(dir: Vector3) -> void:
	if Vector2(dir.x, dir.z).length() > 0.001:
		rotation = Vector3(0, atan2(-dir.x, -dir.z), 0)


func set_color(c: Color) -> void:
	mat.set_shader_parameter("tint", c)


func set_progress(v: float) -> void:
	mat.set_shader_parameter("progress", v)


func set_sweep(v: float) -> void:
	mat.set_shader_parameter("sweep", v)


func set_sweep_sign(v: float) -> void:
	mat.set_shader_parameter("sweep_sign", v)


func set_alpha(v: float) -> void:
	mat.set_shader_parameter("alpha_mult", v)


func set_base_alpha(v: float) -> void:
	mat.set_shader_parameter("base_alpha", v)


func show_at(c: Color) -> void:
	flashing = false
	set_color(c)
	set_progress(0.0)
	set_alpha(1.0)
	set_sweep(10.0)
	set_sweep_sign(1.0)
	visible = true


## 공격이 들어오는 순간: 가득 채워 번쩍이고 사라진다.
func flash_out(time := 0.15) -> void:
	flashing = true
	set_progress(1.0)
	set_alpha(1.6)
	var tw := create_tween()
	tw.tween_method(set_alpha, 1.6, 0.0, time)
	tw.tween_callback(func():
		flashing = false
		hide())
