class_name LightProp
extends Node3D
## 빛나는 소품 (젤다의 항아리·풀처럼 곳곳에 놓인다)
##   bulb  전구   — 들어서 던지거나 베어서 깬다. 은은한 불빛을 낸다.
##   tube  형광등 — 들어서 던지거나 베어서 깬다. 길쭉하고 차가운 빛.
##   led   LED등  — 풀숲처럼 무더기로 자란 LED 줄기. 베면 한꺼번에 잘린다(들 수 없다).
## 깨지면 유리 조각·불꽃이 튀고 잠깐 번쩍이며, 가끔 광자를 떨군다(저장되지 않는 임시 광자).
## 던진 전구·형광등은 몹을 맞히면 피해를 주고 빛으로 잠깐 눈부시게(기절) 한다. 퍼즐 장치(스위치)도 칠 수 있다.
## 몸을 막지 않는다(충돌 없음): 길을 막아 퍼즐 풀이를 방해하지 않게.

const Pickup := preload("res://scripts/pickup.gd")
const GRAVITY := 22.0

var kind := "bulb"
var lit_light := false        # 실제 광원(OmniLight)을 달지 (너무 많으면 느려서 일부만)
var tint := Color(1.0, 0.86, 0.6)
var is_prop := true           # 조준 보정에서 제외
var radius := 1.25            # 들기 상호작용 거리
var broken := false
var carried := false
var flying := false
var vel := Vector3.ZERO
var _thrower: Node3D = null
var _glow_mats: Array[StandardMaterial3D] = []
var _light: OmniLight3D
var _t := 0.0
var _seed := 0.0


func _ready() -> void:
	add_to_group("hittables")
	if kind != "led":
		add_to_group("interact")
	_seed = randf() * TAU
	match kind:
		"bulb":
			_build_bulb()
		"tube":
			_build_tube()
		_:
			_build_led()
	if lit_light:
		_light = OmniLight3D.new()
		_light.light_color = tint
		_light.light_energy = 0.9 if kind == "bulb" else 0.75
		_light.omni_range = 3.4 if kind == "bulb" else 3.8
		_light.shadow_enabled = false
		_light.position.y = 0.4
		add_child(_light)


func _mat(c: Color, e: float) -> StandardMaterial3D:
	var m := Art.glow_material(c, e)
	_glow_mats.append(m)
	return m


func _box(size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _metal() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.42, 0.4, 0.38)
	m.metallic = 0.5
	m.roughness = 0.5
	return m


func _build_bulb() -> void:
	# 나사 받침 + 둥근 유리 + 안쪽 필라멘트
	var base := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.09
	cm.bottom_radius = 0.07
	cm.height = 0.14
	cm.radial_segments = 8
	base.mesh = cm
	base.material_override = _metal()
	base.position.y = 0.07
	add_child(base)
	var glass := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.42
	sm.radial_segments = 12
	sm.rings = 6
	glass.mesh = sm
	var gm := _mat(tint.lerp(Color(1, 1, 1), 0.35), 1.1)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color.a = 0.55
	glass.material_override = gm
	glass.position.y = 0.33
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glass)
	_box(Vector3(0.12, 0.03, 0.03), Vector3(0, 0.34, 0), _mat(tint, 3.2))


func _build_tube() -> void:
	# 바닥에 기대 세운 형광등: 긴 유리관 + 양 끝 금속 캡
	var tube := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.065
	cm.bottom_radius = 0.065
	cm.height = 0.9
	cm.radial_segments = 8
	tube.mesh = cm
	tube.material_override = _mat(tint, 1.8)
	tube.position.y = 0.48
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tube)
	var metal := _metal()
	for yy in [0.05, 0.92]:
		var cap := MeshInstance3D.new()
		var c2 := CylinderMesh.new()
		c2.top_radius = 0.08
		c2.bottom_radius = 0.08
		c2.height = 0.08
		c2.radial_segments = 8
		cap.mesh = c2
		cap.material_override = metal
		cap.position.y = yy
		add_child(cap)
	rotation.z = randf_range(-0.25, 0.25)


func _build_led() -> void:
	# LED 풀숲: 가는 줄기 끝마다 작은 LED 칩
	var n := randi_range(5, 8)
	var stalk := StandardMaterial3D.new()
	stalk.albedo_color = Color(0.25, 0.3, 0.32)
	for i in n:
		var a := TAU * i / n + randf_range(-0.3, 0.3)
		var r := randf_range(0.05, 0.28)
		var h := randf_range(0.22, 0.5)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var st := _box(Vector3(0.025, h, 0.025), p + Vector3(0, h * 0.5, 0), stalk)
		st.rotation.z = randf_range(-0.25, 0.25)
		_box(Vector3(0.07, 0.05, 0.07), p + Vector3(0, h + 0.02, 0), _mat(tint.lerp(Color(1, 1, 1), randf() * 0.3), 2.6))


func _process(delta: float) -> void:
	if broken:
		return
	_t += delta
	# 살짝 깜빡이며 숨 쉬는 빛
	var f := 0.85 + 0.15 * sin(_t * 2.2 + _seed) + (0.25 if kind == "tube" and fmod(_t + _seed, 5.0) < 0.06 else 0.0)
	if _light != null:
		_light.light_energy = (0.9 if kind == "bulb" else 0.75) * f


func _physics_process(delta: float) -> void:
	if not flying:
		return
	var from := global_position
	vel.y -= GRAVITY * delta
	var to := from + vel * delta
	# 몹·장치를 맞히면 깨진다
	for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("hittables"):
		var n := e as Node3D
		if n == null or n == self or n.get("is_prop") or not n.has_method("take_hit"):
			continue
		if n.has_method("is_alive") and not n.call("is_alive"):
			continue
		var c := n.global_position + Vector3(0, 0.5, 0)
		if _seg_dist(from, to, c) < 0.75:
			var d := Vector3(vel.x, 0, vel.z).normalized()
			n.call("take_hit", 1.5 * Game.weapon_mult(), d * 1.5)
			if n.has_method("stun") and n.call("is_alive"):
				n.call("stun", 1.0)
			shatter(true)
			return
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	if _thrower != null and _thrower is CollisionObject3D:
		q.exclude = [(_thrower as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		global_position = hit["position"]
		shatter(true)
		return
	global_position = to
	rotation.x += delta * 9.0
	if global_position.y < -40.0:
		queue_free()


static func _seg_dist(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return (a + ab * t).distance_to(p)


# ---------------------------------------------------------------- 상호작용 (들기)

func get_prompt() -> String:
	if broken or carried or flying or kind == "led":
		return ""
	var p := get_tree().get_first_node_in_group("player")
	if p == null or p.get("carrying") != null:
		return ""
	return ("전구 들기 (E)" if kind == "bulb" else "형광등 들기 (E)")


func activate() -> void:
	var p := get_tree().get_first_node_in_group("player")
	if p != null and p.has_method("carry_prop"):
		p.call("carry_prop", self)


func set_carried(on: bool) -> void:
	carried = on
	if on:
		rotation = Vector3.ZERO
		Audio.play("blink", -6.0, 1.3)


## 던지기: 바라보는 쪽으로 포물선
func throw(dir: Vector3, thrower: Node3D) -> void:
	carried = false
	flying = true
	_thrower = thrower
	vel = dir.normalized() * 9.0 + Vector3(0, 3.2, 0)
	remove_from_group("interact")
	Audio.play("swing1", -4.0, 0.8)


# ---------------------------------------------------------------- 깨지기

func take_hit(_amount: float, _dir: Vector3 = Vector3.ZERO) -> void:
	if broken or carried:
		return
	shatter(false)


func shatter(thrown: bool) -> void:
	if broken:
		return
	broken = true
	flying = false
	remove_from_group("hittables")
	remove_from_group("interact")
	var at := global_position + Vector3(0, 0.3, 0)
	var parent := get_parent()
	if parent == null:
		return
	var col := tint.lerp(Color(1, 1, 1), 0.3)
	Fx.sparks(parent, at, Vector3.UP, col, 12 if kind != "led" else 8)
	Fx.sparks(parent, at, Vector3.UP, Color(0.75, 0.85, 0.95), 6)
	Fx.ring(parent, global_position, Color(col.r, col.g, col.b, 0.7), 1.2 if kind != "led" else 0.8, 0.25)
	if kind == "led":
		Audio.play_at("blink", at, -6.0, 1.6)
	else:
		Audio.play_at("mirror", at, -2.0, 1.7)
		Audio.play_at("break", at, -6.0, 1.4)
		if thrown:
			Game.shake(0.08)
	# 잠깐 번쩍이는 빛 (깨지는 순간 주변이 환해진다)
	var fl := OmniLight3D.new()
	fl.light_color = col
	fl.light_energy = 2.4 if kind != "led" else 1.2
	fl.omni_range = 4.5 if thrown else 3.2
	fl.shadow_enabled = false
	parent.add_child(fl)
	fl.global_position = at
	var tw := fl.create_tween()
	tw.tween_property(fl, "light_energy", 0.0, 0.35)
	tw.tween_callback(fl.queue_free)
	# 가끔 광자 (임시, 저장 안 됨)
	var r := randf()
	var drop := 0
	if kind == "led":
		drop = 1 if r < 0.3 else 0
	else:
		drop = 2 if r < 0.12 else (1 if r < 0.5 else 0)
	for i in drop:
		var pk := Pickup.new()
		pk.setup(Pickup.Kind.PHOTON, 1)
		pk.temporary = true
		parent.add_child(pk)
		pk.global_position = Vector3(global_position.x + randf_range(-0.4, 0.4), global_position.y, global_position.z + randf_range(-0.4, 0.4))
	queue_free()
