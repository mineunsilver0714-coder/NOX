extends Node3D
## 시청각 단서 (할로우 나이트식): 수집품·비밀 통로 근처에서 전류 스파크가 튀고,
## 낮은 파동 고리가 벽 너머로 번지며, 기존 효과음(zap 등)이 작게 들린다. 새 오디오는 만들지 않는다.
## 플레이어가 가까울 때만 소리를 내고, 멀면 입자만 남는다.

var color := Color(0.75, 0.92, 1.0)
var sound := "zap"
var period := 2.6
var hear := 16.0
var _t := 0.0


func _ready() -> void:
	_t = randf() * period
	var p := CPUParticles3D.new()
	p.amount = maxi(3, int(8 * Game.particles_mult()))
	p.lifetime = 0.5
	p.explosiveness = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.5
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.4
	p.gravity = Vector3(0, -3.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.05, 0.12)
	p.mesh = bm
	p.material_override = Art.glow_material(color, 3.0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 60.0
	p.position.y = 0.6
	add_child(p)


func _process(delta: float) -> void:
	_t += delta
	if _t < period:
		return
	_t = 0.0
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	var d := 999.0 if pl == null else pl.global_position.distance_to(global_position)
	if d > 40.0:
		return
	Fx.ring(get_parent(), global_position + Vector3(0, 0.05, 0), Color(color.r, color.g, color.b, 0.5), 3.5, 0.9)
	if d < hear:
		Audio.play_at(sound, global_position, -18.0 + 8.0 * (1.0 - d / hear))
