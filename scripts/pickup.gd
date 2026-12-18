extends Node3D
## 광자·아이템·일지 줍기. 광자는 빛나 보이지만(블룸) 주변을 비추는 광원이 아니다.
## id가 있으면 한 번 주우면 저장되어 다시 나타나지 않는다. temporary는 몹이 떨군 것(잠시 뒤 사라짐).

enum Kind { PHOTON, FLASK, MAX_HP, PAGE, FILAMENT, PRISM, CAPACITOR }

var kind := Kind.PHOTON
var value := 1
var id := ""
var page := -1
var temporary := false
var _t := 0.0
var _life := 0.0
var _mesh: MeshInstance3D
var _base_y := 0.0
var _pop := 0.0
var _glow0 := 1.5
var _magnet := 0.0
var _gear_mat: StandardMaterial3D
var _halo: MeshInstance3D


func setup(k: Kind, v: int) -> void:
	kind = k
	value = v


func _ready() -> void:
	add_to_group("pickups")
	if id != "" and (Game.collected.has(id) or Game.gear.has(id)):
		set_process(false)
		queue_free()
		return
	_t = randf() * TAU
	_base_y = position.y
	_mesh = MeshInstance3D.new()
	match kind:
		Kind.PHOTON:
			var m := SphereMesh.new()
			var r := 0.12 + 0.03 * sqrt(float(value))
			m.radius = r
			m.height = r * 2.0
			m.radial_segments = 8
			m.rings = 4
			_mesh.mesh = m
			_glow0 = 1.5 + minf(value * 0.1, 0.8)
			_mesh.material_override = Art.glow_material(Color(0.85, 0.95, 1.0), _glow0)
		Kind.PAGE:
			var q := BoxMesh.new()
			q.size = Vector3(0.5, 0.65, 0.05)
			_mesh.mesh = q
			_mesh.material_override = Art.glow_material(Color(1.0, 0.95, 0.8), 1.6)
		Kind.FILAMENT, Kind.PRISM, Kind.CAPACITOR:
			_build_gear()
		_:
			var b := BoxMesh.new()
			b.size = Vector3(0.45, 0.45, 0.45)
			_mesh.mesh = b
			var col := Color(0.6, 1.0, 0.7) if kind == Kind.FLASK else Color(1.0, 0.85, 0.4)
			_mesh.material_override = Art.glow_material(col, 2.0)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	if temporary:
		_pop = 0.35


func _process(delta: float) -> void:
	_t += delta
	if _pop > 0.0:
		_pop -= delta
		position.y = _base_y + 0.6 + sin((0.35 - _pop) / 0.35 * PI) * 0.8
	else:
		position.y = _base_y + 0.6 + sin(_t * 2.5) * 0.12
	_mesh.rotation.y += delta * 1.5
	if _gear_mat != null:
		_pulse_gear()
	if kind == Kind.PHOTON:
		# 반짝임: 크기와 밝기가 엇박자로 깜빡인다 (평균은 그대로)
		var tw := sin(_t * 7.0 + _base_y)
		_mesh.scale = Vector3.ONE * (1.0 + 0.12 * tw)
		var gm := _mesh.material_override as StandardMaterial3D
		if gm != null:
			gm.emission_energy_multiplier = _glow0 * (1.0 + 0.25 * sin(_t * 9.0 + 1.3))
	if temporary:
		_life += delta
		if _life > 20.0:
			_mesh.visible = int(_life * 8) % 2 == 0
		if _life > 25.0:
			queue_free()
			return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or p.get("state") == 6:
		return
	var d := p.global_position.distance_to(global_position + Vector3(0, -0.4, 0))
	# 가까우면 끌려온다
	if _magnet > 0.0:
		_magnet -= delta
	if kind == Kind.PHOTON and (d < 2.2 or _magnet > 0.0) and _pop <= 0.0:
		var to := (p.global_position + Vector3(0, 0.6, 0)) - global_position
		global_position += to.normalized() * minf(to.length(), delta * (9.0 if _magnet <= 0.0 else 16.0))
		_base_y = position.y - 0.6
	if d < 1.0:
		_collect()


func _collect() -> void:
	if id != "":
		Game.collected[id] = true
	match kind:
		Kind.PHOTON:
			Game.add_photons(value)
			Audio.photon(value)
			Game.show_hint("photon", "광자를 모을수록 밝아지고 멀리 보인다. 허브의 전구 저장소에 맡기면 잃지 않는다")
		Kind.FLASK:
			Game.flask_max += 1
			Game.flasks += 1
			Game.say("회복 플라스크 +1")
			Audio.play("chest")
		Kind.MAX_HP:
			Game.max_hp += 1
			Game.hp = Game.eff_max_hp()
			Game.say("최대 체력 +1")
			Audio.play("upgrade")
		Kind.FILAMENT, Kind.PRISM, Kind.CAPACITOR:
			if id != "":
				Game.gear[id] = true
			var info: Array = Game.GEAR.get(id, ["", "수집품", ""])
			Game.say("%s을(를) 얻었다" % info[1], 3.5)
			if kind == Kind.CAPACITOR:
				Game.show_hint("tool", "보조 축전기: %s 키로 쓴다" % Game.key_label("tool"))
			Audio.play("upgrade")
		Kind.PAGE:
			if page >= 0 and page < Game.pages.size():
				Game.pages[page] = true
			Audio.play("page")
			Game.say("일지를 찾았다: %s\n(%s → 일지에서 읽기)" % [WorldData.PAGES[page][0], Game.key_label("pause")], 4.0)
	Game.changed.emit()
	queue_free()


## 보조 축전기의 광자 자석: 잠시 거리와 상관없이 끌려온다
func magnet(sec: float) -> void:
	_magnet = maxf(_magnet, sec)


# ---------------------------------------------------------------- 수집품 3종
## 모양과 깜빡임 리듬으로 몹 등급색과 구분한다.
## 필라멘트: 호박색 코일, 느린 두 번 깜빡임 / 프리즘: 청록↔보라로 색이 돈다 / 축전기: 청백색 원통, 빠른 맥동

func _build_gear() -> void:
	var col: Color = Game.GEAR_COLOR["capacitor"]
	match kind:
		Kind.FILAMENT:
			var t := TorusMesh.new()
			t.inner_radius = 0.14
			t.outer_radius = 0.22
			t.rings = 12
			t.ring_segments = 6
			_mesh.mesh = t
			_mesh.rotation.x = PI * 0.5
			col = Game.GEAR_COLOR["filament"]
		Kind.PRISM:
			var pm := PrismMesh.new()
			pm.size = Vector3(0.42, 0.5, 0.42)
			_mesh.mesh = pm
			col = Game.GEAR_COLOR["prism"]
		_:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.14
			cm.bottom_radius = 0.14
			cm.height = 0.46
			cm.radial_segments = 8
			_mesh.mesh = cm
	_gear_mat = Art.glow_material(col, 2.2)
	_mesh.material_override = _gear_mat
	# 둘레의 얇은 고리: 멀리서도 "줍는 물건"임을 알린다
	_halo = MeshInstance3D.new()
	var hm := TorusMesh.new()
	hm.inner_radius = 0.42
	hm.outer_radius = 0.46
	hm.rings = 16
	hm.ring_segments = 4
	_halo.mesh = hm
	_halo.material_override = Art.glow_material(col, 1.2)
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)


func _pulse_gear() -> void:
	var e := 2.2
	match kind:
		Kind.FILAMENT:
			var k := fmod(_t, 2.4)
			e = 1.4 + (2.6 if k < 0.12 or (k > 0.3 and k < 0.42) else 0.0)
		Kind.PRISM:
			var w := 0.5 + 0.5 * sin(_t * 1.6)
			var c: Color = (Game.GEAR_COLOR["prism"] as Color).lerp(Game.GEAR_COLOR["prism_alt"], w)
			_gear_mat.emission = c
			_gear_mat.albedo_color = c
			e = 2.0 + 0.4 * sin(_t * 3.2)
		_:
			e = 1.8 + 1.2 * maxf(0.0, sin(_t * 9.0))
	_gear_mat.emission_energy_multiplier = e
	if _halo != null:
		_halo.rotation = Vector3(PI * 0.5 + sin(_t * 0.8) * 0.4, _t * 0.9, 0.0)
