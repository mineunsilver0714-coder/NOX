extends Node3D
## 주기적으로 터지는 지점: 불기둥(fire)·증기(steam)·낙석(rock)은 피해(빨간 예고),
## 간헐천(geyser)은 주인공을 높이 쏘아 올린다(하늘색 예고).

const Telegraph := preload("res://scripts/telegraph.gd")
const RED := Color(1.0, 0.16, 0.1)
const BOOST := Color(0.4, 0.95, 1.0)

var kind := "fire"
var radius := 1.2
var cycle := 4.0
var warn := 1.0
var active := 0.8
var offset := 0.0
var dmg := 1
var area_half := Vector2.ZERO   # 낙석: 이 범위 안 아무 곳 (주인공이 안에 있으면 주로 주인공 자리)
var launch_speed := 16.0

var tele: Node3D
var fx: CPUParticles3D
var rock: MeshInstance3D
var _t := 0.0
var _state := -1
var _hit := false


func _ready() -> void:
	_t = offset
	tele = Telegraph.new()
	add_child(tele)
	tele.call("circle", radius)
	if kind != "rock":
		var grate := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius * 0.55
		cm.bottom_radius = radius * 0.6
		cm.height = 0.12
		grate.mesh = cm
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.18, 0.18, 0.2)
		if kind == "geyser":
			gm.emission_enabled = true
			gm.emission = BOOST
			gm.emission_energy_multiplier = 0.5
		grate.material_override = gm
		grate.position.y = 0.04
		add_child(grate)
	else:
		rock = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.6
		sm.height = 1.0
		sm.radial_segments = 6
		sm.rings = 3
		rock.mesh = sm
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.32, 0.28, 0.27)
		rock.material_override = rm
		rock.visible = false
		add_child(rock)
	fx = CPUParticles3D.new()
	fx.emitting = false
	fx.amount = int(40 * Game.particles_mult()) + 4
	fx.lifetime = 0.7
	fx.direction = Vector3.UP
	fx.spread = 12.0
	fx.gravity = Vector3(0, 2, 0)
	fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fx.emission_sphere_radius = radius * 0.4
	var pm := SphereMesh.new()
	pm.radius = 0.12
	pm.height = 0.24
	pm.radial_segments = 4
	pm.rings = 2
	fx.mesh = pm
	match kind:
		"fire":
			fx.initial_velocity_min = 5.0
			fx.initial_velocity_max = 8.0
			fx.material_override = Art.glow_material(Color(1.0, 0.55, 0.15), 4.0)
		"geyser", "steam":
			fx.initial_velocity_min = 7.0
			fx.initial_velocity_max = 11.0
			fx.material_override = Art.glow_material(Color(0.85, 0.92, 1.0), 1.5)
		_:
			fx.amount = 2
	add_child(fx)


func _process(delta: float) -> void:
	_t += delta
	var t := fmod(_t, cycle)
	var st := 0
	if t >= cycle - active:
		st = 2
	elif t >= cycle - active - warn:
		st = 1
	if st != _state:
		_enter(st)
		_state = st
	if st == 1:
		tele.call("set_progress", clampf((t - (cycle - active - warn)) / warn, 0.0, 1.0))
	elif st == 2:
		_active_tick()


func _enter(st: int) -> void:
	match st:
		0:
			tele.visible = false
			fx.emitting = false
			if rock:
				rock.visible = false
		1:
			_hit = false
			if kind == "rock":
				tele.global_position = _pick_spot()
			tele.call("show_at", BOOST if kind == "geyser" else RED)
		2:
			tele.call("flash_out", 0.3)
			fx.global_position = tele.global_position
			fx.restart()
			fx.emitting = true
			var p := _player()
			var near := p != null and p.global_position.distance_to(tele.global_position) < 14.0
			if near:
				match kind:
					"fire": Audio.play_at("fire", tele.global_position)
					"geyser": Audio.play_at("geyser", tele.global_position)
					"steam": Audio.play_at("steam", tele.global_position)
					"rock": Audio.play_at("rock", tele.global_position)
			if kind == "rock":
				rock.visible = true
				rock.global_position = tele.global_position + Vector3(0, 9, 0)
				var tw := create_tween()
				tw.tween_property(rock, "global_position", tele.global_position + Vector3(0, 0.4, 0), 0.22).set_ease(Tween.EASE_IN)
				tw.tween_callback(func(): Game.shake(0.15) if near else null)


func _pick_spot() -> Vector3:
	var p := _player()
	if p != null and randf() < 0.6:
		var off := p.global_position - global_position
		if absf(off.x) < area_half.x and absf(off.z) < area_half.y:
			return Vector3(p.global_position.x, global_position.y, p.global_position.z)
	return global_position + Vector3(randf_range(-area_half.x, area_half.x), 0, randf_range(-area_half.y, area_half.y))


func _active_tick() -> void:
	if _hit:
		return
	var p := _player()
	if p == null or p.get("state") == 6:
		return
	var c := tele.global_position
	var flat := Vector2(p.global_position.x - c.x, p.global_position.z - c.z).length()
	var dy := p.global_position.y - c.y
	if flat < radius and dy > -0.6 and dy < 3.0:
		_hit = true
		if kind == "geyser":
			p.call("launch", launch_speed)
		else:
			p.call("receive_attack", self, dmg, true)


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D
