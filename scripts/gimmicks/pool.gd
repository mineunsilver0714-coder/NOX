extends Node3D
## 바닥 위험 지대: burn(불·용암 웅덩이, 체력), drain(방사능, 광자 누출), 일정 시간 뒤 사라질 수 있다.
## id가 있으면 Game.opened[id]가 켜지는 순간(제어봉 레버 등) 꺼진다.

const Telegraph := preload("res://scripts/telegraph.gd")

var kind := "burn"
var radius := 1.5
var duration := 0.0      # 0 = 영구
var id := ""
var tele: Node3D
var fx: CPUParticles3D
var _tick := 0.0
var _life := 0.0
var _off := false


func _ready() -> void:
	add_to_group("pools")
	tele = Telegraph.new()
	add_child(tele)
	tele.call("circle", radius)
	var col := Color(1.0, 0.55, 0.15) if kind == "burn" else Color(0.5, 1.0, 0.4)
	tele.call("show_at", col)
	tele.call("set_base_alpha", 0.28)
	tele.call("set_progress", 0.0)
	fx = CPUParticles3D.new()
	fx.amount = int(14 * Game.particles_mult()) + 2
	fx.lifetime = 1.4
	fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fx.emission_sphere_radius = radius * 0.8
	fx.direction = Vector3.UP
	fx.initial_velocity_min = 0.4
	fx.initial_velocity_max = 1.2
	fx.gravity = Vector3(0, 0.6, 0)
	var m := SphereMesh.new()
	m.radius = 0.06
	m.height = 0.12
	m.radial_segments = 4
	m.rings = 2
	fx.mesh = m
	fx.material_override = Art.glow_material(col, 3.0)
	add_child(fx)
	if id != "" and Game.opened.has(id):
		_disable_now()


func _disable_now() -> void:
	_off = true
	visible = false


func _process(delta: float) -> void:
	if _off:
		return
	if id != "" and Game.opened.has(id):
		_off = true
		var tw := create_tween()
		tw.tween_method(func(v): tele.call("set_alpha", v), 1.0, 0.0, 1.0)
		tw.tween_callback(hide)
		return
	if duration > 0.0:
		_life += delta
		if _life > duration - 0.6:
			tele.call("set_alpha", clampf((duration - _life) / 0.6, 0.0, 1.0))
		if _life >= duration:
			queue_free()
			return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or p.get("state") == 6:
		return
	var off := p.global_position - global_position
	if Vector2(off.x, off.z).length() > radius or off.y < -0.8 or off.y > 1.5:
		_tick = 0.15
		return
	_tick -= delta
	if _tick > 0.0:
		return
	if kind == "burn":
		_tick = 0.9
		p.call("hazard_damage", 1, "")
	else:
		_tick = 0.45
		if Game.photons > 0:
			Game.photons -= 1
			Game.changed.emit()
			Audio.play("rad", -6.0)
			Fx.number(get_parent(), p.global_position + Vector3(0, 2.0, 0), "광자 -1", Color(0.6, 1.0, 0.5), 34)
			Game.show_hint("rad", "초록 바닥에서는 광자가 새어 나간다 — 레버로 제어봉을 내리자")
