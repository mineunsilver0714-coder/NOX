extends StaticBody3D
## 때릴 수 있는 장치 하나로 여러 가지를 만든다:
## mirror(거울, 때리면 돌아감) / lever(레버, 한 번 당기면 끝) / breakable(부서지는 벽) / receiver(빛 수신기)
## 퍼즐 박스용 (PuzzleLink로 같은 id의 교각·셔터·수위·승강기를 움직인다):
## valve(밸브, 한 번) / pump(펌프, 한 번) / rotor(풍향 로터, 때릴 때마다 0↔1) / panel(제어반, 0↔1) / core(코어 극성, 0↔1)

signal triggered

var kind := "lever"
var id := ""
var size := Vector3(1, 1.6, 1)
var ex := Vector3.RIGHT          # 단계 기준 축 (거울 방향 계산용)
var ez := Vector3.BACK
var state := 0
var hp := 3
var mat: Material
var mesh: MeshInstance3D
var head: MeshInstance3D
var _cd := 0.0
var shine: MeshInstance3D          # 타격 순간의 짧은 발광 ("때렸다"가 보이게)
var _shine_tw: Tween
const ONE_SHOT := ["valve", "pump"]
const TOGGLE := ["rotor", "panel", "core"]
const C_HIT := Color(0.75, 0.92, 1.0)    # 타격 발광 (청백)
const C_ON := Color(0.3, 0.95, 0.9)      # 켜짐 (청록)
const C_OFF := Color(1.0, 0.74, 0.25)    # 꺼짐 (호박)


func _ready() -> void:
	add_to_group("hittables")
	if kind == "mirror":
		add_to_group("mirrors")
	if kind == "receiver":
		add_to_group("receivers")
	mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = mat
	mesh.position.y = size.y * 0.5
	add_child(mesh)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position.y = size.y * 0.5
	add_child(cs)
	match kind:
		"mirror":
			mesh.material_override = Art.glow_material(Color(0.75, 0.92, 1.0), 0.6)
			(bm as BoxMesh).size = Vector3(1.4, 1.6, 0.15)
			mesh.position.y = 1.0
			var base := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.35
			cm.bottom_radius = 0.45
			cm.height = 0.3
			base.mesh = cm
			base.position.y = 0.15
			base.material_override = mat
			add_child(base)
			_apply_mirror()
		"lever":
			head = MeshInstance3D.new()
			var hm := BoxMesh.new()
			hm.size = Vector3(0.18, 0.9, 0.18)
			head.mesh = hm
			head.position = Vector3(0, size.y + 0.3, 0)
			head.rotation.z = 0.6
			head.material_override = Art.glow_material(Color(1.0, 0.8, 0.3), 1.5)
			add_child(head)
			if id != "" and Game.opened.has(id):
				state = 1
				head.rotation.z = -0.6
				(head.material_override as StandardMaterial3D).emission = Color(0.4, 1.0, 0.5)
		"receiver":
			head = MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(0.9, 1.1, 0.9)
			head.mesh = pm
			head.position.y = size.y + 0.6
			head.material_override = Art.glow_material(Color(1.0, 0.92, 0.55), 0.3)
			add_child(head)
			if id != "" and Game.opened.has(id):
				state = 1
				(head.material_override as StandardMaterial3D).emission_energy_multiplier = 5.0
		"breakable":
			if id != "" and Game.opened.has(id):
				queue_free()
				return
			# 균열 윤곽: 평소엔 어둑한 금, 분광 프리즘(secret)이 있으면 색 윤곽으로 보인다
			var crack := MeshInstance3D.new()
			var ck := BoxMesh.new()
			ck.size = Vector3(size.x * 0.7, 0.06, size.z + 0.04)
			crack.mesh = ck
			crack.rotation.z = 0.5
			crack.position = Vector3(0, size.y * 0.55, 0)
			crack.material_override = Art.glow_material(Color(0.55, 0.6, 0.7), 0.4)
			add_child(crack)
			add_to_group("prism_secret")
			PrismOutline.attach(self, size, "secret", Vector3(0, size.y * 0.5, 0))
		"valve", "pump", "rotor", "panel", "core":
			_build_switch()
		"crest":
			# 문장(크레스트): 때릴 때마다 신호만 보낸다 (물의 신전 수위 문장 등). 받는 쪽이 상태를 정한다
			head = MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.55
			cm.bottom_radius = 0.55
			cm.height = 0.12
			cm.radial_segments = 6
			head.mesh = cm
			head.rotation.x = PI * 0.5
			head.position = Vector3(0, size.y + 0.2, 0)
			head.material_override = Art.glow_material(C_ON, 1.4)
			add_child(head)
	shine = MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = size * 1.08
	shine.mesh = sbm
	shine.position.y = size.y * 0.5
	var smat := Art.glow_material(C_HIT, 3.0)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(C_HIT.r, C_HIT.g, C_HIT.b, 0.35)
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.material_override = smat
	shine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shine.visible = false
	add_child(shine)


func _process(delta: float) -> void:
	_cd = maxf(_cd - delta, 0.0)
	if head and kind == "receiver":
		head.rotation.y += delta * (2.0 if state == 1 else 0.4)


func is_alive() -> bool:
	return true


## 거울 면의 법선 (월드 기준): / 와 \ 두 가지
func normal() -> Vector3:
	var n := (ex - ez) if state % 2 == 0 else (ex + ez)
	return Vector3(n.x, 0, n.z).normalized()


func _apply_mirror() -> void:
	var along := (ex + ez) if state % 2 == 0 else (ex - ez)
	along = Vector3(along.x, 0, along.z).normalized()
	mesh.global_basis = Basis(along, Vector3.UP, along.cross(Vector3.UP)).orthonormalized()


func take_hit(_amount: float, _dir: Vector3 = Vector3.ZERO) -> void:
	if _cd > 0.0:
		return
	_cd = 0.35
	_flash()
	match kind:
		"valve", "pump", "rotor", "panel", "core":
			_hit_switch()
		"crest":
			Audio.play_at("switch", global_position, 0.0, 0.8)
			Game.shake(0.15)
			Fx.ring(get_parent(), global_position, C_ON, 3.0, 0.4)
			create_tween().tween_property(head, "rotation:y", head.rotation.y + TAU, 0.6)
			triggered.emit()
		"mirror":
			state = (state + 1) % 2
			_apply_mirror()
			Audio.play_at("mirror", global_position)
			Game.show_hint("mirror", "거울을 때리면 방향이 바뀐다 — 빛을 수신기로 보내자")
		"lever":
			if state == 1:
				return
			state = 1
			var tw := create_tween()
			tw.tween_property(head, "rotation:z", -0.6, 0.2)
			(head.material_override as StandardMaterial3D).emission = Color(0.4, 1.0, 0.5)
			Audio.play_at("switch", global_position)
			if id != "":
				Game.opened[id] = true
			triggered.emit()
		"breakable":
			hp -= 1
			Audio.play_at("break" if hp <= 0 else "rock", global_position)
			Fx.sparks(get_parent(), global_position + Vector3(0, 1, 0), Vector3.UP, Color(0.8, 0.75, 0.7), 10)
			mesh.position.x = 0.06
			create_tween().tween_property(mesh, "position:x", 0.0, 0.1)
			if hp <= 0:
				if id != "":
					Game.opened[id] = true
				Fx.ring(get_parent(), global_position, Color(1, 1, 1), 2.0, 0.3)
				triggered.emit()
				queue_free()


## 빛 수신기에 빛이 닿음
func energize() -> void:
	if kind != "receiver" or state == 1:
		return
	state = 1
	(head.material_override as StandardMaterial3D).emission_energy_multiplier = 5.0
	Audio.play_at("beam_on", global_position, 2.0)
	if id != "":
		Game.opened[id] = true
	triggered.emit()


# ---------------------------------------------------------------- 퍼즐 박스 스위치

func _build_switch() -> void:
	if id != "" and Game.opened.has(id):
		state = 1
	head = MeshInstance3D.new()
	match kind:
		"valve", "pump":
			var t := TorusMesh.new()
			t.inner_radius = 0.38 if kind == "valve" else 0.3
			t.outer_radius = 0.55 if kind == "valve" else 0.48
			head.mesh = t
			head.rotation.x = PI * 0.5
		"rotor":
			var b := BoxMesh.new()
			b.size = Vector3(1.6, 0.18, 0.3)
			head.mesh = b
		"panel":
			var b2 := BoxMesh.new()
			b2.size = Vector3(0.9, 0.6, 0.12)
			head.mesh = b2
		_:
			var sm := SphereMesh.new()
			sm.radius = 0.4
			sm.height = 0.8
			head.mesh = sm
	head.position = Vector3(0, size.y + 0.4, 0)
	head.material_override = Art.glow_material(C_ON if state == 1 else C_OFF, 1.6)
	add_child(head)
	_pose_switch(true)


func _hit_switch() -> void:
	if kind in ONE_SHOT:
		if state == 1:
			Audio.play_at("rock", global_position, -6.0)
			return
		state = 1
	else:
		# 같은 id의 스위치가 여럿이면 상태를 함께 쓴다 (양쪽 끝의 로터 등)
		state = ((PuzzleLink.state_of(id) if id != "" else state) + 1) % 2
	Audio.play_at("switch", global_position)
	Game.shake(0.12)
	(head.material_override as StandardMaterial3D).emission = C_ON if state == 1 else C_OFF
	(head.material_override as StandardMaterial3D).albedo_color = C_ON if state == 1 else C_OFF
	_pose_switch(false)
	Fx.ring(get_parent(), global_position, C_ON if state == 1 else C_OFF, 2.2, 0.3)
	PuzzleLink.fire(id, state)
	triggered.emit()


func _pose_switch(instant: bool) -> void:
	if head == null:
		return
	var rot := head.rotation
	match kind:
		"valve", "pump":
			rot.y = PI * 0.5 * state
		"rotor":
			rot.y = PI * 0.5 * state
		"panel":
			rot.x = -0.5 if state == 1 else 0.0
		"core":
			rot.z = PI * state
	if instant:
		head.rotation = rot
	else:
		create_tween().tween_property(head, "rotation", rot, 0.35).set_trans(Tween.TRANS_BACK)


## 타격 순간 짧게 빛난다 (0.25초)
func _flash() -> void:
	if shine == null or not is_instance_valid(shine):
		return
	if _shine_tw != null and _shine_tw.is_valid():
		_shine_tw.kill()
	shine.visible = true
	shine.scale = Vector3.ONE
	_shine_tw = create_tween()
	_shine_tw.tween_property(shine, "scale", Vector3.ONE * 1.12, 0.25)
	_shine_tw.tween_callback(func():
		if is_instance_valid(shine):
			shine.visible = false)
