class_name PrismOutline
extends MeshInstance3D
## 분광 프리즘으로만 보이는 색 윤곽 (뒤집은 껍데기 방식: 조금 큰 상자의 뒷면만 그린다).
## 무채색 배경 위에서 해당 오브젝트만 청록↔보라로 떠오른다. 배경 셰이더(채도)는 건드리지 않는다.
## tag: "edge"(낙하 위험 경계) / "secret"(균열 벽·숨은 사다리) / "path"(비밀 샛길)

var tag := "secret"
var _mat: StandardMaterial3D
var _t := 0.0


static func attach(host: Node3D, box: Vector3, t: String, offset := Vector3.ZERO) -> PrismOutline:
	var o := PrismOutline.new()
	o.tag = t
	var bm := BoxMesh.new()
	bm.size = box + Vector3(0.12, 0.12, 0.12)
	o.mesh = bm
	o.position = offset
	host.add_child(o)
	host.add_to_group("prism_" + t)
	return o


func _ready() -> void:
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.no_depth_test = true
	_mat.albedo_color = Game.GEAR_COLOR["prism"]
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Game.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	visible = Game.prism_sees(tag)
	set_process(visible)


func _process(delta: float) -> void:
	_t += delta
	var w := 0.5 + 0.5 * sin(_t * 1.6)
	var c: Color = (Game.GEAR_COLOR["prism"] as Color).lerp(Game.GEAR_COLOR["prism_alt"], w)
	c.a = 0.45 + 0.2 * sin(_t * 3.2)
	_mat.albedo_color = c
