class_name Kit
extends RefCounted
## 스테이지 하나를 짓는 도구. 단계 좌표: x = 허브 가장자리(반지름 10)에서 바깥쪽 거리,
## z = 옆(오른쪽 +), y = 높이. 모든 스테이지는 45° 부채꼴 안에 들어가야 한다 (서로 겹치지 않게).

const Enemy := preload("res://scripts/enemy.gd")
const Pickup := preload("res://scripts/pickup.gd")
const Interactable := preload("res://scripts/interactable.gd")
const Lift := preload("res://scripts/gimmicks/lift.gd")
const Vent := preload("res://scripts/gimmicks/vent.gd")
const Zone := preload("res://scripts/gimmicks/zone.gd")
const Tide := preload("res://scripts/gimmicks/tide.gd")
const PoolZ := preload("res://scripts/gimmicks/pool.gd")
const Arc := preload("res://scripts/gimmicks/arc.gd")
const Beam := preload("res://scripts/gimmicks/mirror_beam.gd")
const Device := preload("res://scripts/gimmicks/device.gd")
const Gate := preload("res://scripts/gimmicks/gate.gd")
const Spinner := preload("res://scripts/gimmicks/spinner.gd")
const RotBridge := preload("res://scripts/gimmicks/rot_bridge.gd")
const Shutter := preload("res://scripts/gimmicks/shutter.gd")
const Cue := preload("res://scripts/gimmicks/cue.gd")
const LightPropS := preload("res://scripts/gimmicks/light_prop.gd")
## 암도 한 칸의 높이 차 (기본). 구역별 값은 Stages.layout(i)["depth_step"]이 정하고 depth_step_for()로 읽는다.
const DEPTH_STEP := 1.5
const LAVA := preload("res://scripts/lava.gdshader")

var main: Node
var world: Node3D
var stage := 0
var a := 0.0
var ex := Vector3.RIGHT
var ez := Vector3.BACK
var color := Color(0.6, 0.6, 0.6)
var lights: Array = []
var pid := 0
var mobs := 0
var origin_r := 10.0
var bodies: Array = []
var tier_pos: Array = []
var marks_count := 0
var _rf := 1.0          # 들판 길 폭 배수 (길가 장식·기믹 거리)
var bump_amp := 0.0     # 들판 지형의 굴곡 세기 (0 = 평평)
var bump_flats: Array[Vector3] = []   # (x, z, 반경): 평평해야 하는 자리 (기믹·곁길 입구·쉼터·양 끝)
var _bump_ph := Vector3.ZERO
var _branch_rects: Array[Rect2] = []
var prop_lights := 0           # 실제 광원을 단 빛 소품 수 (성능 한도)
# 구역 레이아웃 (Stages.layout). 기본값은 예전 그대로다.
var layout := {}
var depth_step := DEPTH_STEP
var arena_x := 48.0
var arena_size := 15.0
var arena_z := 0.0             # 보스 구역 중심의 z (던전에서 쓴다)
var arena_gaps: Array = []     # 보스 구역 출입구 [x, z, sx, sz, top] (보스전 중 봉쇄)
var dungeon := false           # 던전(발전소 내부) 씬: 축은 월드 그대로, id는 "d" 접두
var rooms: Array = []          # 던전 방 [Rect2(xz), 바닥 y, 이름, id] (지도용)
var wild_pts: Array[Vector2] = []


func _init(m: Node, w: Node3D, stage_index: int, in_dungeon := false) -> void:
	main = m
	world = w
	stage = stage_index
	dungeon = in_dungeon
	a = 0.0 if in_dungeon else TAU * stage_index / 8.0
	ex = Vector3(cos(a), 0, sin(a))
	ez = Vector3(-sin(a), 0, cos(a))
	if stage_index >= 0:
		color = WorldData.PLANTS[stage_index]["color"]
		layout = Stages.layout(stage_index)
		depth_step = float(layout["depth_step"])
		arena_x = float(layout["arena_x"])
		arena_size = float(layout["arena_size"])


## 구역의 암도 간격 (허브는 기본값)
static func depth_step_for(area: int) -> float:
	if area < 0:
		return DEPTH_STEP
	return float(Stages.layout(area)["depth_step"])


## 높이 y에서의 암도 (1~8)
static func dark_at(area: int, y: float) -> int:
	return clampi(1 + int(maxf(0.0, -y) / depth_step_for(area) + 0.5), 1, 8)


## 단계 좌표 → 월드 좌표
func P(x: float, z: float, y := 0.0) -> Vector3:
	return ex * (origin_r + x) + ez * z + Vector3(0, y, 0)


func yaw() -> float:
	return -a


func mat(c: Color, rim := true) -> Material:
	return main.call("bg_mat", c, rim)


func shade(k: float) -> Color:
	return color.darkened(k) if k > 0.0 else color.lightened(-k)


# ---------------------------------------------------------------- 지형

## 윗면 높이 top인 상자 (단계 축에 맞춤)
func slab(x: float, z: float, top: float, sx: float, sz: float, depth := 4.0, c = null) -> StaticBody3D:
	var col: Color = color if c == null else c
	var sb := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(sx, depth, sz)
	mi.mesh = bm
	mi.material_override = mat(col)
	mi.visibility_range_end = 91.0
	# 같은 높이로 겹친 발판 윗면이 서로 번쩍이지 않게 보이는 면만 아주 조금씩 다른 높이로 (충돌은 그대로)
	mi.position.y = _zbias(x, z, top)
	sb.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bm.size
	cs.shape = bs
	sb.add_child(cs)
	sb.position = P(x, z, top - depth * 0.5)
	world.add_child(sb)
	sb.rotation.y = yaw()
	bodies.append(sb)
	_floor_detail(sb, sx, sz, depth)
	return sb


static var _crack_mat: StandardMaterial3D
static var _zb_n := 0


## 보이는 윗면 높이 보정 (0~4mm, 발판마다 다르게)
func _zbias(x: float, z: float, top: float) -> float:
	_zb_n += 1
	return float((_zb_n * 7919) % 9) * 0.0005 + absf(sin(x * 0.37 + z * 0.61 + top)) * 0.0004


## 바닥 윗면의 타일 균열·자갈 질감 (조명을 받는 반투명 어두운 무늬라 밝기 설정은 건드리지 않는다)
func _floor_detail(sb: Node3D, sx: float, sz: float, depth: float) -> void:
	if sx < 1.6 or sz < 1.6:
		return
	if _crack_mat == null:
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		var dark := Color(0, 0, 0, 0.34)
		for i in 2:
			var p := Vector2(rng.randf_range(10, 118), rng.randf_range(10, 118))
			var a := rng.randf() * TAU
			for s in 70:
				a += rng.randf_range(-0.35, 0.35)
				p += Vector2(cos(a), sin(a)) * 1.4
				img.set_pixel(posmod(int(p.x), 128), posmod(int(p.y), 128), dark)
				if rng.randf() < 0.04:
					var b := a + (PI * 0.5 if rng.randf() < 0.5 else -PI * 0.5)
					var q := p
					for t in 14:
						q += Vector2(cos(b), sin(b)) * 1.3
						img.set_pixel(posmod(int(q.x), 128), posmod(int(q.y), 128), Color(0, 0, 0, 0.26))
		for i in 18:
			var c := Vector2i(rng.randi_range(2, 125), rng.randi_range(2, 125))
			img.set_pixel(c.x, c.y, Color(0, 0, 0, 0.3))
			img.set_pixel(c.x + 1, c.y, Color(0, 0, 0, 0.2))
			img.set_pixel(c.x, c.y + 1, Color(1, 1, 1, 0.06))
		# 타일 줄눈
		for i in 128:
			img.set_pixel(i, 0, Color(0, 0, 0, 0.14))
			img.set_pixel(0, i, Color(0, 0, 0, 0.14))
		img.generate_mipmaps()
		var tex := ImageTexture.create_from_image(img)
		_crack_mat = StandardMaterial3D.new()
		_crack_mat.albedo_texture = tex
		_crack_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_crack_mat.texture_repeat = true
		_crack_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # 움직일 때 금이 번쩍이지 않게
		_crack_mat.roughness = 1.0
		_crack_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(sx, sz)
	q.mesh = qm
	var m := _crack_mat.duplicate() as StandardMaterial3D
	m.uv1_scale = Vector3(sx / 4.0, sz / 4.0, 1.0)
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.visibility_range_end = 58.5
	q.rotation_degrees = Vector3(-90, 0, 0)
	q.position = Vector3(0, depth * 0.5 + 0.025 + (sb.get_child(0) as Node3D).position.y + absf(sin(sb.position.x * 3.1 + sb.position.z * 1.7)) * 0.012, 0)
	sb.add_child(q)


## 두 점 사이의 길 (대각선 가능)
func path(x0: float, z0: float, x1: float, z1: float, top: float, width := 4.0, c = null, depth := 4.0) -> StaticBody3D:
	var p0 := P(x0, z0)
	var p1 := P(x1, z1)
	var d := p1 - p0
	var length := d.length()
	var col: Color = color if c == null else c
	var sb := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(length, depth, width)
	mi.mesh = bm
	mi.material_override = mat(col)
	mi.visibility_range_end = 91.0
	mi.position.y = _zbias(x0 + x1, z0 + z1, top)
	sb.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bm.size
	cs.shape = bs
	sb.add_child(cs)
	sb.position = (p0 + p1) * 0.5 + Vector3(0, top - depth * 0.5, 0)
	world.add_child(sb)
	sb.rotation.y = -atan2(d.z, d.x)
	bodies.append(sb)
	return sb


## 충돌 없는 장식 메시
func deco(mesh: Mesh, x: float, z: float, y: float, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.visibility_range_end = 78.0
	mi.position = P(x, z, y)
	world.add_child(mi)
	mi.rotation = Vector3(rot.x, yaw() + rot.y, rot.z)
	return mi


func box_mesh(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


func cyl(top_r: float, bot_r: float, h: float, seg := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


# ---------------------------------------------------------------- 장식 소품

func pillar(x: float, z: float, top: float, h := 3.0, w := 0.7, c = null) -> void:
	var col: Color = shade(0.3) if c == null else c
	slab(x, z, top + h, w, w, h + 4.0, col)


func pipe(x0: float, z0: float, x1: float, z1: float, y: float, r := 0.25, c := Color(0.45, 0.45, 0.5)) -> void:
	var p0 := P(x0, z0, y)
	var p1 := P(x1, z1, y)
	var mi := MeshInstance3D.new()
	mi.mesh = cyl(r, r, p0.distance_to(p1), 8)
	mi.material_override = mat(c, false)
	mi.visibility_range_end = 78.0
	mi.position = (p0 + p1) * 0.5
	world.add_child(mi)
	var d := (p1 - p0).normalized()
	mi.global_basis = Basis(d.cross(Vector3.UP).normalized() if absf(d.y) < 0.99 else Vector3.RIGHT, d, d.cross(d.cross(Vector3.UP)).normalized() if absf(d.y) < 0.99 else Vector3.BACK).orthonormalized()


func tank(x: float, z: float, y: float, r := 1.2, h := 3.0, c := Color(0.55, 0.56, 0.6)) -> void:
	deco(cyl(r, r, h), x, z, y + h * 0.5, mat(c, false))
	deco(cyl(r * 1.05, r * 1.05, 0.2), x, z, y + h, mat(c.darkened(0.3), false))


func cooling_tower(x: float, z: float, y: float, r := 3.0, h := 9.0) -> void:
	deco(cyl(r * 0.7, r, h, 16), x, z, y + h * 0.5, mat(Color(0.72, 0.72, 0.7), false))
	smoke(x, z, y + h, Color(0.85, 0.9, 0.95), 1.5)


func chimney(x: float, z: float, y: float, h := 6.0) -> void:
	deco(cyl(0.6, 0.8, h, 8), x, z, y + h * 0.5, mat(Color(0.5, 0.3, 0.25), false))
	smoke(x, z, y + h, Color(0.35, 0.33, 0.33), 1.0)


func smoke(x: float, z: float, y: float, c: Color, size: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = int(10 * Game.particles_mult()) + 2
	p.lifetime = 4.0
	p.direction = Vector3.UP
	p.spread = 15.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.5
	p.gravity = Vector3(0.3, 0.2, 0)
	p.scale_amount_min = size
	p.scale_amount_max = size * 2.0
	var m := SphereMesh.new()
	m.radius = 0.35
	m.height = 0.7
	m.radial_segments = 6
	m.rings = 3
	p.mesh = m
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(c.r, c.g, c.b, 0.35)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = sm
	p.visibility_range_end = 78.0
	p.position = P(x, z, y)
	world.add_child(p)


## 회전하는 날개 (풍차·터빈·물레방아)
func windmill(x: float, z: float, y: float, h := 6.0, blades := 4, length := 2.6, spin := 0.8, c := Color(0.85, 0.82, 0.72)) -> void:
	deco(cyl(0.25, 0.4, h, 8), x, z, y + h * 0.5, mat(Color(0.75, 0.75, 0.75), false))
	var hub := Spinner.new()
	hub.axis = Vector3.BACK
	hub.speed = spin
	hub.position = P(x, z, y + h) + ez * 0.35
	world.add_child(hub)
	hub.rotation.y = yaw() + PI * 0.5
	for i in blades:
		var b := MeshInstance3D.new()
		b.mesh = box_mesh(Vector3(0.35, length, 0.06))
		b.material_override = mat(c, false)
		b.position = Vector3(cos(TAU * i / blades), sin(TAU * i / blades), 0) * length * 0.5
		b.rotation.z = TAU * i / blades - PI * 0.5
		hub.add_child(b)


func waterwheel(x: float, z: float, y: float, r := 2.0) -> void:
	var hub := Spinner.new()
	hub.axis = Vector3.BACK
	hub.speed = 0.6
	hub.position = P(x, z, y)
	world.add_child(hub)
	hub.rotation.y = yaw()
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.2
	tm.outer_radius = r
	ring.mesh = tm
	ring.rotation.x = PI * 0.5
	ring.material_override = mat(Color(0.5, 0.38, 0.26), false)
	hub.add_child(ring)
	for i in 8:
		var b := MeshInstance3D.new()
		b.mesh = box_mesh(Vector3(0.2, r * 0.9, 0.8))
		b.material_override = mat(Color(0.55, 0.42, 0.3), false)
		b.position = Vector3(cos(TAU * i / 8.0), sin(TAU * i / 8.0), 0) * r * 0.55
		b.rotation.z = TAU * i / 8.0 - PI * 0.5
		hub.add_child(b)


func solar_panel(x: float, z: float, y: float, rot := 0.0) -> void:
	deco(box_mesh(Vector3(0.2, 1.0, 0.2)), x, z, y + 0.5, mat(Color(0.5, 0.5, 0.52), false))
	var p := deco(box_mesh(Vector3(2.2, 0.08, 1.4)), x, z, y + 1.1, Art.glow_material(Color(0.2, 0.35, 0.8), 0.25), Vector3(-0.5, rot, 0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func crystal(x: float, z: float, y: float, h := 1.6, c := Color(0.6, 0.95, 1.0)) -> void:
	var pm := PrismMesh.new()
	pm.size = Vector3(0.6, h, 0.6)
	deco(pm, x, z, y + h * 0.5, Art.glow_material(c, 1.2), Vector3(0, randf() * TAU, randf_range(-0.3, 0.3)))


func rocks(x: float, z: float, y: float, n := 3, c := Color(0.35, 0.33, 0.33)) -> void:
	for i in n:
		var s := SphereMesh.new()
		var r := randf_range(0.3, 0.8)
		s.radius = r
		s.height = r * 1.4
		s.radial_segments = 6
		s.rings = 3
		deco(s, x + randf_range(-1.2, 1.2), z + randf_range(-1.2, 1.2), y + r * 0.4, mat(c, false))


func grass(x: float, z: float, y: float, n := 6, c := Color(0.4, 0.65, 0.35)) -> void:
	for i in n:
		var pm := PrismMesh.new()
		pm.size = Vector3(0.15, randf_range(0.3, 0.7), 0.05)
		deco(pm, x + randf_range(-1.5, 1.5), z + randf_range(-1.5, 1.5), y + 0.2, mat(c, false), Vector3(0, randf() * TAU, 0))


func signpost(x: float, z: float, y: float, text: String, c := Color(1, 0.95, 0.8)) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = Fx.font()
	l.font_size = 44
	l.outline_size = 10
	l.pixel_size = 0.012
	l.modulate = c
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.visibility_range_end = 39.0
	l.position = P(x, z, y)
	world.add_child(l)


# ---------------------------------------------------------------- 줍는 것·몹·조명

func _id() -> String:
	pid += 1
	return "%s%d_%d" % ["d" if dungeon else "s", stage, pid]


func photon(x: float, z: float, y: float, value := 1) -> void:
	var p := Pickup.new()
	p.setup(Pickup.Kind.PHOTON, value)
	p.id = _id()
	p.position = P(x, z, y)
	world.add_child(p)


func photons(x: float, z: float, y: float, n: int, value: int, spread := 1.4) -> void:
	for i in n:
		photon(x + randf_range(-spread, spread), z + randf_range(-spread, spread), y, value)


func item(kind: int, x: float, z: float, y: float, page := -1) -> void:
	var p := Pickup.new()
	p.setup(kind, 1)
	p.id = _id()
	p.page = page
	p.position = P(x, z, y)
	world.add_child(p)


func mob(role: int, x: float, z: float, y: float, bounty := 0) -> Node3D:
	var e := Enemy.new()
	e.setup(Species.BY_STAGE[stage][role], stage, P(x, z, y + 0.1))
	e.bounty = bounty
	world.add_child(e)
	mobs += 1
	return e


## 발전소를 켜면 들어오는 주 경로 조명
func path_light(x: float, z: float, y: float, rng := 8.0) -> void:
	var l := OmniLight3D.new()
	l.omni_range = rng
	l.light_energy = 1.1
	l.light_color = Color(1.0, 0.92, 0.78)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 40.0
	l.visible = false
	l.position = P(x, z, y + 3.0)
	world.add_child(l)
	lights.append(l)
	# 꺼진 가로등 기둥
	deco(cyl(0.08, 0.1, 2.6, 6), x, z, y + 1.3, mat(Color(0.35, 0.35, 0.4), false))


## reward: photons / flask / hp / key(작은 열쇠) / bosskey / map
## need: 이 id의 스위치가 켜져야 나타난다 (영혼의 신전의 태양 스위치처럼)
func chest(x: float, z: float, y: float, reward: String, amount := 0, need := "") -> void:
	var cid := _id()
	if need != "" and not Game.opened.has(cid) and not Game.opened.has(need):
		var holder := Node3D.new()
		world.add_child(holder)
		PuzzleLink.listen(need, func(st: int, inst: bool):
			if st % 2 == 1 and is_instance_valid(holder) and holder.get_child_count() == 0:
				holder.add_child(Node3D.new())
				_chest_now(cid, x, z, y, reward, amount)
				if not inst:
					Fx.ring(world, P(x, z, y), Color(1.0, 0.9, 0.6), 2.0, 0.5)
					Audio.play("chest", -4.0))
		return
	_chest_now(cid, x, z, y, reward, amount)


func _chest_now(cid: String, x: float, z: float, y: float, reward: String, amount: int) -> void:
	var body := deco(box_mesh(Vector3(1.0, 0.7, 0.7)), x, z, y + 0.35, mat(Color(0.55, 0.4, 0.25), false))
	var lid := deco(box_mesh(Vector3(1.05, 0.2, 0.75)), x, z, y + 0.8, Art.glow_material(Color(1.0, 0.8, 0.35), 0.6))
	if Game.opened.has(cid):
		lid.rotation.x = -1.2
		lid.position.y += 0.2
		return
	var it := Interactable.new()
	it.radius = 1.6
	it.prompt = func(): return "" if Game.opened.has(cid) else "상자 열기 (E)"
	it.action = func():
		if Game.opened.has(cid):
			return
		Game.opened[cid] = true
		Audio.play("chest")
		lid.rotation.x = -1.2
		lid.position.y += 0.2
		match reward:
			"photons":
				Game.add_photons(amount)
				Game.say("광자 %d개" % amount, 2.0)
			"flask":
				Game.flask_max += 1
				Game.flasks += 1
				Game.say("회복 플라스크 +1", 2.0)
			"hp":
				Game.max_hp += 1
				Game.hp = Game.eff_max_hp()
				Game.say("최대 체력 +1", 2.0)
			"key":
				Game.dkeys[str(stage)] = Game.dkey(stage) + 1
				Game.say("작은 열쇠를 얻었다", 2.0)
				Audio.play("upgrade")
			"bosskey":
				Game.bkeys[str(stage)] = true
				Game.say("보스 열쇠를 얻었다!", 3.0)
				Audio.play("upgrade")
			"map":
				Game.dmaps[str(stage)] = true
				Game.say("던전 지도를 얻었다 (%s → 지도)" % Game.key_label("pause"), 3.0)
		Game.changed.emit()
		Fx.sparks(world, body.global_position + Vector3(0, 0.6, 0), Vector3.UP, Color(1, 0.9, 0.5), 18)
	it.position = P(x, z, y)
	world.add_child(it)


# ---------------------------------------------------------------- 장치

func lift(x0: float, z0: float, y0: float, x1: float, z1: float, y1: float, size := Vector3(3, 0.5, 3), travel := 3.0, wait := 1.2, phase := 0.0, mode := "loop", id := "", link := "enable") -> Node3D:
	var l := Lift.new()
	l.mode = mode
	l.id = id
	l.link = link
	l.a = P(x0, z0, y0 - size.y * 0.5)
	l.b = P(x1, z1, y1 - size.y * 0.5)
	l.size = size
	l.travel = travel
	l.wait = wait
	l.phase = phase
	l.mat = mat(shade(-0.15))
	world.add_child(l)
	l.rotation.y = yaw()
	return l


func vent(kind: String, x: float, z: float, y: float, cycle := 4.0, offset := 0.0, radius := 1.2) -> Node3D:
	var v := Vent.new()
	v.kind = kind
	v.cycle = cycle
	v.offset = offset
	v.radius = radius
	v.position = P(x, z, y)
	world.add_child(v)
	return v


func rockfall(x: float, z: float, y: float, hx: float, hz: float, cycle := 2.2, offset := 0.0) -> void:
	var v := Vent.new()
	v.kind = "rock"
	v.cycle = cycle
	v.offset = offset
	v.radius = 1.3
	v.area_half = Vector2(hx, hz)
	v.position = P(x, z, y)
	world.add_child(v)


## 바람 구역: push는 단계 축 기준 (px = 바깥쪽, pz = 옆)
func wind(x: float, z: float, y: float, hx: float, hz: float, h: float, px: float, pz: float, cycle := 6.0, on := 2.5, offset := 0.0) -> Node3D:
	var zn := Zone.new()
	zn.half = Vector3(hx, h * 0.5, hz)
	zn.push = ex * px + ez * pz
	zn.cycle = cycle
	zn.on_time = on
	zn.offset = offset
	zn.style = "wind"
	zn.position = P(x, z, y)
	world.add_child(zn)
	zn.rotation.y = yaw()
	return zn


func updraft(x: float, z: float, y: float, r: float, h: float, lift_v := 9.0) -> Node3D:
	var zn := Zone.new()
	zn.half = Vector3(r, h * 0.5, r)
	zn.lift = lift_v
	zn.style = "updraft"
	zn.position = P(x, z, y)
	world.add_child(zn)
	zn.rotation.y = yaw()
	deco(cyl(r, r, 0.15), x, z, y + 0.05, Art.glow_material(Color(0.6, 0.95, 1.0), 0.6))
	return zn


func belt(x: float, z: float, y: float, hx: float, hz: float, px: float, pz: float) -> Node3D:
	var zn := Zone.new()
	zn.half = Vector3(hx, 1.0, hz)
	zn.push = ex * px + ez * pz
	zn.style = "belt"
	zn.position = P(x, z, y)
	world.add_child(zn)
	zn.rotation.y = yaw()
	# 화살표 줄무늬
	var n := int(hx * 2.0 / 1.2)
	var d := Vector2(px, pz).normalized()
	for i in n:
		var xx := x - hx + 0.6 + i * 1.2
		var pm := PrismMesh.new()
		pm.size = Vector3(0.6, 0.5, 0.05)
		deco(pm, xx, z, y + 0.03, Art.glow_material(Color(1.0, 0.7, 0.3), 0.5), Vector3(-PI * 0.5, -atan2(d.y, d.x) - PI * 0.5, 0))
	return zn


func tide(x: float, z: float, y: float, sx: float, sz: float, low: float, high: float, period := 16.0, offset := 0.0, id := "", drain_level := -20.0) -> Node3D:
	var t := Tide.new()
	t.id = id
	t.drain_level = drain_level
	t.size = Vector2(sx, sz)
	t.low = low
	t.high = high
	t.period = period
	t.offset = offset
	t.position = P(x, z, y)
	world.add_child(t)
	t.rotation.y = yaw()
	return t


func pool(kind: String, x: float, z: float, y: float, radius: float, id := "") -> void:
	var p := PoolZ.new()
	p.kind = kind
	p.radius = radius
	p.id = id
	p.position = P(x, z, y)
	world.add_child(p)


func arc(x0: float, z0: float, x1: float, z1: float, y: float, cycle := 3.2, offset := 0.0) -> void:
	var r := Arc.new()
	r.a = P(x0, z0, y)
	r.b = P(x1, z1, y)
	r.cycle = cycle
	r.offset = offset
	world.add_child(r)


## 용암 호수: 이 높이 아래로 빠지면 안전한 곳으로 돌아오고 체력 1을 잃는다
func lava(x: float, z: float, y: float, sx: float, sz: float) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(sx, sz)
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = LAVA
	mi.material_override = m
	mi.visibility_range_end = 104.0
	mi.position = P(x, z, y)
	world.add_child(mi)
	mi.rotation.y = yaw()
	main.call("add_lava", mi, Vector2(sx, sz), y)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.2)
	l.omni_range = maxf(sx, sz) * 0.5
	l.light_energy = 0.6
	l.position = P(x, z, y + 2.0)
	world.add_child(l)


func device(kind: String, id: String, x: float, z: float, y: float, state := 0) -> Node3D:
	var d := Device.new()
	d.kind = kind
	d.id = id
	d.ex = ex
	d.ez = ez
	d.state = state
	d.mat = mat(Color(0.45, 0.45, 0.5), false)
	if kind == "breakable":
		d.size = Vector3(3.6, 3.0, 0.8)
		d.mat = mat(shade(0.25))
	d.position = P(x, z, y)
	d.rotation.y = yaw()
	world.add_child(d)
	return d


func gate(id: String, x: float, z: float, y: float, width := 4.4) -> Node3D:
	var g := Gate.new()
	g.id = id
	g.size = Vector3(0.6, 3.2, width)
	g.mat = mat(Color(0.4, 0.38, 0.42))
	g.position = P(x, z, y)
	world.add_child(g)
	g.rotation.y = yaw()
	return g


func mirror_beam(x: float, z: float, y: float, dir_x: float, dir_z: float, mirrors: Array, receivers: Array) -> Node3D:
	var b := Beam.new()
	b.dir = (ex * dir_x + ez * dir_z).normalized()
	for m in mirrors:
		b.mirrors.append(m)
	for r in receivers:
		b.receivers.append(r)
	b.position = P(x, z, y)
	world.add_child(b)
	return b


# ---------------------------------------------------------------- 계단 · 퍼즐 박스

## 계단: (x0,z0) 높이 top0 가장자리에서 (x1,z1) 높이 top1 가장자리까지.
## 한 단 높이가 1.2m를 넘지 않게 블록을 놓는다 (점프 높이 약 1.84m 안 → 언제나 되돌아올 수 있다).
func stairs(x0: float, z0: float, top0: float, x1: float, z1: float, top1: float, width := 4.0) -> void:
	var dy := top1 - top0
	var n := maxi(1, int(ceil(absf(dy) / 1.2)) - 1)
	var a2 := Vector2(x0, z0)
	var b2 := Vector2(x1, z1)
	var d := b2 - a2
	var seg := d.length()
	var along_x := absf(d.x) >= absf(d.y)
	var blen := seg / float(n) + 0.6
	var low := minf(top0, top1)
	for i in n:
		var c := a2 + d * ((float(i) + 0.5) / float(n))
		var t := top0 + dy * (float(i + 1) / float(n + 1))
		var sx := blen if along_x else width
		var sz := width if along_x else blen
		slab(c.x, c.y, t, sx, sz, t - low + 1.0, shade(0.15))


## 턱 계단: 높은 쪽 가장자리 edge에서 dir 방향(낮은 쪽)으로 블록을 깐다. 한 단 ≤ 1.2m.
func ledge_stairs(edge: Vector2, dir: Vector2, top_hi: float, top_lo: float, width := 4.0, step_len := 1.4) -> void:
	var dy := top_hi - top_lo
	var n := maxi(1, int(ceil(dy / 1.2)) - 1)
	var d := dir.normalized()
	var along_x := absf(d.x) >= absf(d.y)
	for i in n:
		var c := edge + d * (step_len * (float(i) + 0.5))
		var t := top_hi - dy * (float(i + 1) / float(n + 1))
		var sx := step_len if along_x else width
		var sz := width if along_x else step_len
		slab(c.x, c.y, t, sx, sz, t - top_lo + 0.6, shade(0.15))


## 정사각 발판 둘(중심 a·b, 한 변 sa·sb) 사이: 높은 쪽 가장자리에서 낮은 쪽으로 턱 계단을 놓는다
func stairs_between(a2: Vector2, sa: float, top_a: float, b2: Vector2, sb: float, top_b: float, width := 4.0) -> void:
	var hi_c := a2 if top_a >= top_b else b2
	var lo_c := b2 if top_a >= top_b else a2
	var hi_s := sa if top_a >= top_b else sb
	var d := lo_c - hi_c
	var dir := Vector2(signf(d.x), 0.0) if absf(d.x) >= absf(d.y) else Vector2(0.0, signf(d.y))
	var edge := hi_c + dir * (hi_s * 0.5)
	# 옆 방향은 두 발판 중심의 중간에 맞춘다
	if dir.x != 0.0:
		edge.y = (a2.y + b2.y) * 0.5
	else:
		edge.x = (a2.x + b2.x) * 0.5
	ledge_stairs(edge, dir, maxf(top_a, top_b), minf(top_a, top_b), width)


## 회전 교각 (id의 장치를 때리면 90° 돈다)
func rot_bridge(id: String, x: float, z: float, y: float, size: Vector3, yaw0 := 0.0, turn := PI * 0.5) -> Node3D:
	var b := RotBridge.new()
	b.id = id
	b.size = size
	b.mat = mat(shade(0.05))
	b.base_yaw = yaw() + yaw0
	b.turn = turn
	b.position = P(x, z, y - size.y * 0.5)
	b.rotation.y = b.base_yaw
	world.add_child(b)
	return b


## 셔터 / 솟는 다리 (윗면 높이 y). solid_when_open = true면 열릴 때 발판이 된다.
func shutter(id: String, x: float, z: float, y: float, size: Vector3, parity := 1, solid_when_open := false) -> Node3D:
	var sh := Shutter.new()
	sh.id = id
	sh.size = size
	sh.parity = parity
	sh.solid_when_open = solid_when_open
	sh.mat = mat(shade(0.2) if not solid_when_open else shade(0.0))
	sh.position = P(x, z, y - size.y * 0.5)
	sh.rotation.y = yaw()
	world.add_child(sh)
	return sh


## 시청각 단서: 스파크·낮은 파동·작은 소리
func cue(x: float, z: float, y: float, col := Color(0.75, 0.92, 1.0), sound := "zap") -> Node3D:
	var c := Cue.new()
	c.color = col
	c.sound = sound
	c.position = P(x, z, y)
	world.add_child(c)
	return c


## 수집품 3종 (고정 id: Game.GEAR의 키)
func gear(id: String, x: float, z: float, y: float) -> void:
	if not Game.GEAR.has(id):
		push_warning("unknown gear id " + id)
		return
	var k := Pickup.Kind.CAPACITOR
	match str(Game.GEAR[id][0]):
		"filament": k = Pickup.Kind.FILAMENT
		"prism": k = Pickup.Kind.PRISM
	var p := Pickup.new()
	p.setup(k, 1)
	p.id = id
	p.position = P(x, z, y)
	world.add_child(p)


## Tunic식 시점 트릭: 이 지형이 플레이어를 가리면 디더로 뚫린다 (main._check_occlusion이 처리)
func occluder(sb: StaticBody3D) -> void:
	var mi := sb.get_child(0) as MeshInstance3D
	mi.material_override = (mi.material_override as ShaderMaterial).duplicate()
	sb.add_to_group("dither_occluders")


## 분광 프리즘 윤곽 태그 (edge / secret / path)
func prism_tag(node: Node3D, box: Vector3, tag: String, offset := Vector3.ZERO) -> void:
	PrismOutline.attach(node, box, tag, offset)


# ---------------------------------------------------------------- 공통 구조

## 허브에서 이어지는 다리
func entrance(top := 0.0) -> void:
	var w: float = float(layout.get("entrance_w", 4.0))
	var to: float = float(layout.get("entrance_to", 6.0))
	path(-0.5, 0, to, 0, top, w, shade(0.1))
	signpost(5.0, -2.6, top + 2.2, "%s\n%s" % [WorldData.PLANTS[stage]["name"], WorldData.PLANTS[stage]["area"]])


## 곁길: 깊이 내려갈수록 암도가 높다 (2~8). 광자는 암도만큼 많다.
## positions: 암도 2~8 발판의 [x, z] 7개. 첫 발판은 주 경로에서 걸어 내려갈 수 있게 디딤돌을 놓는다.
func tiers(positions: Array, entry: Vector2, entry_top: float, size := 5.0, extras := {}, sizes := {}, skip_steps := []) -> void:
	var prev_top := entry_top
	tier_pos = positions
	var ds := depth_step
	# 디딤돌 (암도 간격이 점프 높이를 넘으면 반 칸 높이의 계단이 된다)
	var stone := 2.2 if ds <= 1.8 else 3.6
	slab(entry.x, entry.y, entry_top - ds * 0.5, stone, stone, 3.0, shade(0.2))
	var prev_pos := entry
	var prev_size := 0.0
	for i in positions.size():
		var k := i + 2
		var pos: Vector2 = positions[i]
		var top := -ds * (k - 1)
		var sz: float = float(sizes.get(k, size))
		var c := shade(0.18 + 0.06 * k)
		slab(pos.x, pos.y, top, sz, sz, 3.0 + k * 0.5, c)
		# 되돌아오는 길: 한 칸이 점프로 못 오르는 높이면 칸 사이에 반 칸 계단을 놓는다
		if ds > 1.8 and i > 0 and not skip_steps.has(k):
			stairs_between(prev_pos, prev_size, prev_top, pos, sz, top, 4.0)
		prev_pos = pos
		prev_size = sz
		photons(pos.x, pos.y, top, 3, k, sz * 0.3)
		prev_top = top
		match k:
			3: mob(0, pos.x + 1.0, pos.y, top)
			4: mob(1, pos.x, pos.y - 1.0, top)
			5:
				mob(0, pos.x - 1.0, pos.y, top)
				chest(pos.x + 1.4, pos.y + 1.4, top, "flask")
			6: mob(1, pos.x, pos.y, top)
			7: mob(2, pos.x, pos.y, top)
			8:
				mob(0, pos.x + 1.5, pos.y - 1.0, top)
				chest(pos.x - 1.4, pos.y + 1.2, top, "hp")
				item(Pickup.Kind.PAGE, pos.x + 1.2, pos.y + 1.4, top, stage)
		if extras.has(k):
			(extras[k] as Callable).call(pos.x, pos.y, top)


## 보스 구역과 발전소 탑. 중심 x와 한 변은 레이아웃(arena_x, arena_size)에서 온다 (기본 48, 15).
func arena(top: float) -> Vector3:
	var ax := arena_x
	var az := arena_z
	var h := arena_size * 0.5
	var c := P(ax, az, top)
	slab(ax, az, top, arena_size, arena_size, 6.0, shade(-0.08))
	var open_front: bool = bool(layout.get("open_front", false))
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var off: Vector2 = (corner as Vector2) * (h - 1.0)
		var ph := 2.6
		# Tunic식: 카메라 쪽(월드 +Z) 기둥은 낮은 턱 높이로 낮춰 전투가 가려지지 않게 한다
		if open_front and (ex * off.x + ez * off.y).z > 0.5:
			ph = 0.6
		pillar(ax + off.x, az + off.y, top, ph, 0.9)
	path_light(ax, az - (h - 2.0), top, 12.0)
	path_light(ax, az + h - 2.0, top, 12.0)
	# 낮은 턱: 보스의 돌풍·넉백으로 밀려 떨어지지 않게 (점프로는 넘을 수 있다). 입구 쪽은 열어 둔다.
	var curb := shade(0.3)
	var door = layout.get("arena_door", null)
	var gap := 2.5                           # 입구 반폭
	var side_len := h - gap                  # 입구 양옆 턱 길이
	slab(ax + h - 0.25, az, top + 0.5, 0.5, arena_size, 0.5, curb)
	slab(ax, az - (h - 0.25), top + 0.5, arena_size, 0.5, 0.5, curb)
	slab(ax - h + 0.25, az - (gap + side_len * 0.5), top + 0.5, 0.5, side_len, 0.5, curb)
	slab(ax - h + 0.25, az + gap + side_len * 0.5, top + 0.5, 0.5, side_len, 0.5, curb)
	var walls := [[ax + h - 0.1, az, 0.6, arena_size + 0.6], [ax, az - (h - 0.1), arena_size + 0.6, 0.6],
		[ax - h + 0.1, az - (gap + side_len * 0.5), 0.6, side_len + 0.2], [ax - h + 0.1, az + gap + side_len * 0.5, 0.6, side_len + 0.2]]
	arena_gaps.append([ax - h + 0.1, az, 0.6, gap * 2.0, top])
	if door == null:
		slab(ax, az + h - 0.25, top + 0.5, arena_size, 0.5, 0.5, curb)
		walls.append([ax, az + h - 0.1, arena_size + 0.6, 0.6])
	else:
		# +z 변에 숏컷 문 자리(폭 4.4)를 비운다
		var dx := float(door)
		var x0 := ax - h
		var x1 := ax + dx - 2.2
		var x2 := ax + dx + 2.2
		var x3 := ax + h
		slab((x0 + x1) * 0.5, az + h - 0.25, top + 0.5, x1 - x0, 0.5, 0.5, curb)
		slab((x2 + x3) * 0.5, az + h - 0.25, top + 0.5, x3 - x2, 0.5, 0.5, curb)
		walls.append([(x0 + x1) * 0.5, az + h - 0.1, x1 - x0 + 0.3, 0.6])
		walls.append([(x2 + x3) * 0.5, az + h - 0.1, x3 - x2 + 0.3, 0.6])
		arena_gaps.append([ax + dx, az + h - 0.1, 4.4, 0.6, top])
	# 보이지 않는 벽: 보스의 돌풍·넉백·돌진에 밀려도 구역 밖으로 떨어지지 않는다 (입구 가운데는 열려 있다)
	for w in walls:
		_invisible_wall(w[0], w[1], top, w[2], w[3])
	return c


func _invisible_wall(x: float, z: float, top: float, sx: float, sz: float) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(sx, 7.0, sz)
	cs.shape = bs
	sb.add_child(cs)
	sb.position = P(x, z, top + 3.5)
	world.add_child(sb)
	sb.rotation.y = yaw()


## 낙사 방지 표지: 실제로 떨어지는 발판 끝자락에 은은한 광자 점을 두고,
## 그 아래 바닥(또는 구렁 깊은 곳)에도 흐린 점을 두어 높이를 짐작하게 한다.
## 빛을 내지 않는 표지일 뿐이라 어둠의 긴장은 그대로 남는다.
func edge_marks() -> void:
	var info := []
	for b in bodies:
		if not is_instance_valid(b):
			continue
		var bs := ((b as Node).get_child(1) as CollisionShape3D).shape as BoxShape3D
		info.append([(b as Node3D).global_transform, bs.size])
	var edge := PackedVector3Array()
	var low := PackedVector3Array()
	var deep := PackedVector3Array()
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in info.size():
		var tr: Transform3D = info[i][0]
		var size: Vector3 = info[i][1]
		var h := size * 0.5
		if size.x < 1.2 or size.z < 1.2:
			continue
		var top := tr.origin.y + h.y
		for side in 4:
			var c0: Vector2 = corners[side]
			var c1: Vector2 = corners[(side + 1) % 4]
			var a := Vector3(c0.x * h.x, h.y, c0.y * h.z)
			var b2 := Vector3(c1.x * h.x, h.y, c1.y * h.z)
			var mid2 := (c0 + c1) * 0.5
			var out := Vector3(mid2.x, 0, mid2.y).normalized()
			var n := maxi(1, int((b2 - a).length() / 1.5))
			for j in n:
				var lp := a.lerp(b2, (j + 0.5) / n)
				var wo := tr * (lp + out * 0.45)
				var below := -INF
				var blocked := false
				for o in info.size():
					if o == i:
						continue
					var tr2: Transform3D = info[o][0]
					var s2: Vector3 = info[o][1]
					var l2 := tr2.affine_inverse() * wo
					if absf(l2.x) <= s2.x * 0.5 and absf(l2.z) <= s2.z * 0.5:
						var top2 := tr2.origin.y + s2.y * 0.5
						if top2 > top - 0.7:
							blocked = true
							break
						below = maxf(below, top2)
				if blocked:
					continue
				var we := tr * (lp - out * 0.2)
				edge.append(Vector3(we.x, top + 0.05, we.z))
				if below > -INF:
					if j % 2 == 0:
						low.append(Vector3(wo.x, below + 0.05, wo.z))
				elif j % 3 == 1:
					deep.append(Vector3(wo.x, top - 7.5, wo.z))
	_mark_mesh(edge, 0.06, Color(0.72, 0.86, 1.0), 1.15)
	_mark_mesh(low, 0.07, Color(0.6, 0.75, 1.0), 0.8)
	_mark_mesh(deep, 0.12, Color(0.5, 0.6, 0.95), 0.7)


func _mark_mesh(pts: PackedVector3Array, r: float, col: Color, energy: float) -> void:
	if pts.is_empty():
		return
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sm
	mm.instance_count = pts.size()
	for i in pts.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pts[i]))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Art.glow_material(col, energy)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.add_to_group("edge_marks")
	world.add_child(mmi)
	marks_count += pts.size()


# ---------------------------------------------------------------- 들판 (절차적 생성)

## 허브와 발전소 사이의 들판 길이. 스테이지는 origin_r = 10 + WILDS 에서 시작한다.
const WILDS := 110.0
const STAGE_R := 10.0 + WILDS


## 허브 가장자리(단계 x = -WILDS)에서 스테이지 입구(x = 0)까지 이어지는 들판을 시드 고정으로 짓는다.
## 주 경로(암도 1)는 막힘없이 이어지고, 양옆으로 내려가는 계단식 곁길(암도 2~5)과
## 몹·광자·장식·가로등·중간 쉼터가 길이에 비례해 놓인다. 같은 스테이지는 언제나 같은 모양이다.
## 구역마다 다른 들판: 시드, 길의 굽이(wobble)·구간 길이(seg), 곁길 간격(every)·깊이(depth)·발판 크기(step),
## 몹 밀도(mobs), 광자 밀도(photons), 길 위 기믹(gim)과 그 간격(gim_every)
const WILD_THEMES := [
	{"wobble": 3.2, "seg": Vector2(9.0, 12.0), "every": 2, "depth": 4, "step": 3.6, "mobs": 0.7, "photons": 2, "gim": "puddle", "gim_every": 3},
	{"wobble": 2.4, "seg": Vector2(10.0, 13.0), "every": 3, "depth": 5, "step": 3.4, "mobs": 1.0, "photons": 2, "gim": "fire", "gim_every": 2},
	{"wobble": 1.4, "seg": Vector2(12.0, 14.5), "every": 1, "depth": 3, "step": 4.2, "mobs": 0.7, "photons": 2, "gim": "headwind", "gim_every": 3},
	{"wobble": 2.8, "seg": Vector2(9.0, 12.0), "every": 2, "depth": 4, "step": 3.6, "mobs": 0.6, "photons": 3, "gim": "crystals", "gim_every": 1},
	{"wobble": 2.6, "seg": Vector2(9.5, 12.5), "every": 2, "depth": 5, "step": 3.4, "mobs": 0.9, "photons": 2, "gim": "radiation", "gim_every": 2},
	{"wobble": 4.0, "seg": Vector2(7.5, 10.0), "every": 3, "depth": 6, "step": 3.0, "mobs": 1.0, "photons": 2, "gim": "lava", "gim_every": 2},
	{"wobble": 3.0, "seg": Vector2(9.0, 12.0), "every": 2, "depth": 3, "step": 3.8, "mobs": 0.8, "photons": 2, "gim": "tide", "gim_every": 3},
	{"wobble": 3.6, "seg": Vector2(8.0, 11.0), "every": 2, "depth": 6, "step": 3.2, "mobs": 1.0, "photons": 2, "gim": "arc", "gim_every": 2},
]


## 허브 쪽 끝(단계 x = -WILDS)에서 스테이지 입구(x = 0)까지 이어지는 들판을 시드 고정으로 짓는다.
## 흐름: 도착 → 탐험(주 경로 광자) → 소규모 전투·곁길(암도 2~6) → 중간 쉼터 → 스테이지 → 보스 → 발전소.
## 같은 구역은 언제나 같은 모양이고, 구역마다 WILD_THEMES로 구조·기믹·적 밀도가 다르다.
func wilds() -> void:
	var th: Dictionary = WILD_THEMES[stage]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 + stage * 104729
	var seg: Vector2 = th["seg"]
	var wob: float = th["wobble"]
	var pts: Array[Vector2] = [Vector2(-WILDS - 0.5, 0.0)]
	var x := -WILDS - 0.5
	var z := 0.0
	while x < -14.0:
		var nx := minf(x + rng.randf_range(seg.x, seg.y), -6.0)
		var lim := clampf((origin_r + nx) * 0.11, 0.0, 7.0)
		var nz := clampf(z + rng.randf_range(-wob, wob), -lim, lim)
		pts.append(Vector2(nx, nz))
		x = nx
		z = nz
	pts.append(Vector2(-0.5, 0.0))
	wild_pts = pts
	var road := shade(0.12)
	var grass_c := color.darkened(0.35).lerp(Color(0.35, 0.5, 0.35), 0.4)
	var side := 1.0 if stage % 2 == 0 else -1.0
	var rest_done := false
	var every: int = th["every"]
	var depth_max: int = th["depth"]
	var step_size: float = th["step"]
	var gim_every: int = th["gim_every"]
	# 구역 레이아웃: 길 폭·곁길 발판 배수·암도 간격 (기본값은 예전 그대로)
	var rw: float = float(layout.get("road_w", 4.2))
	var rw0: float = float(layout.get("road0_w", 7.0))
	_rf = rw / 4.2
	step_size *= float(layout.get("wild_step_mult", 1.0))
	var sector: float = float(layout.get("wild_sector", 0.33))
	var ds := depth_step
	var prng := RandomNumberGenerator.new()      # 빛 소품 전용 (지형 난수 순서를 바꾸지 않게)
	prng.seed = 1301 + stage * 7
	# 굴곡 지형: 기믹·곁길 입구·쉼터·양 끝은 평평하게 두고 그 사이를 부드럽게 오르내린다
	_bump_ph = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
	bump_amp = float(layout.get("field_bump", 0.45))
	bump_flats.clear()
	_branch_rects.clear()
	bump_flats.append(Vector3(pts[0].x, pts[0].y, 5.0))
	bump_flats.append(Vector3(pts[pts.size() - 1].x, pts[pts.size() - 1].y, 6.0))
	var rest_seen := false
	for i in pts.size() - 1:
		var q0: Vector2 = pts[i]
		var q1: Vector2 = pts[i + 1]
		var qm := (q0 + q1) * 0.5
		var qr := origin_r + qm.x
		if i >= 2 and i % gim_every == 0 and qr > 24.0:
			bump_flats.append(Vector3(qm.x, qm.y, 7.0))
		if i >= 1 and i % every == (every - 1) and qr > 26.0:
			bump_flats.append(Vector3(q1.x, q1.y, 4.5))
		if not rest_seen and qm.x > -WILDS * 0.55:
			rest_seen = true
			bump_flats.append(Vector3(q1.x, q1.y, 4.0))
	var widths: Array[float] = []
	for i in pts.size() - 1:
		widths.append(rw0 if i == 0 else rw)
	_road_ribbon(pts, widths, road)
	var mound_spots: Array = []
	for i in pts.size() - 1:
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[i + 1]
		var m := (p0 + p1) * 0.5
		var dirv := (p1 - p0).normalized()
		var nrm := Vector2(-dirv.y, dirv.x)
		var r := origin_r + m.x
		var prog := float(i) / float(pts.size())
		# 탐험: 주 경로 광자와 장식
		photons(m.x, m.y, ground_y(m.x, m.y), int(th["photons"]), 1, 1.0)
		var rk := m + nrm * 2.6 * _rf
		rocks(rk.x, rk.y, ground_y(rk.x, rk.y) - 0.25, rng.randi_range(1, 3), road.darkened(0.3))
		var gr := m - nrm * 2.4 * _rf
		grass(gr.x, gr.y, ground_y(gr.x, gr.y) - 0.15, rng.randi_range(3, 7), grass_c)
		if i % 2 == 0:
			path_light(p0.x, p0.y, ground_y(p0.x, p0.y))
		if i % 3 == 1 and r > 30.0:
			var pl := m + nrm * 2.7 * _rf
			pillar(pl.x, pl.y, ground_y(pl.x, pl.y) - 0.4, rng.randf_range(1.8, 3.4), 0.6, shade(0.3))
		# 빛 소품: 길가에 LED 풀숲과 전구·형광등 (젤다의 풀·항아리처럼). 기믹 자리는 피한다
		if i >= 1 and not (i >= 2 and i % gim_every == 0 and r > 24.0):
			var sd := -1.0 if i % 2 == 0 else 1.0
			if prng.randf() < 0.85:
				for j in prng.randi_range(2, 4):
					var lp2 := m + dirv * prng.randf_range(-2.0, 2.0) + nrm * sd * (rw * 0.5 - 0.35)
					light_prop("led", lp2.x, lp2.y, ground_y(lp2.x, lp2.y) - 0.02)
			if i % 2 == 1:
				var bk := "bulb" if (i / 2) % 2 == 0 else "tube"
				var bp := m - dirv * 1.2 - nrm * sd * (rw * 0.5 - 0.5)
				light_prop(bk, bp.x, bp.y, ground_y(bp.x, bp.y) - 0.02, true)
				var bp2 := bp + dirv * 0.6
				light_prop(bk, bp2.x, bp2.y, ground_y(bp2.x, bp2.y) - 0.02)
		# 길가 언덕 후보 (곁길·기믹과 겹치지 않는 자리만 나중에 세운다)
		if i >= 1 and r > 18.0:
			for sgn in [-1.0, 1.0]:
				if rng.randf() < 0.75:
					var mr := rng.randf_range(1.8, 3.4)
					var off := rw * 0.5 + 0.9 + mr * 0.55
					var along := rng.randf_range(-0.3, 0.3) * p0.distance_to(p1)
					mound_spots.append([m + dirv * along + nrm * sgn * off, mr, rng.randf_range(0.35, 1.7)])
		# 구역 고유 기믹
		if i >= 2 and i % gim_every == 0 and r > 24.0:
			_wild_gimmick(str(th["gim"]), m, dirv, nrm, rng, i)
		# 소규모 전투: 들판 깊이 갈수록 강해진다
		if i >= 1 and rng.randf() < float(th["mobs"]):
			var role := 0 if prog < 0.45 else (1 if rng.randf() < 0.7 else 0)
			var mx := m.x + dirv.x * 1.5
			var mz := m.y + nrm.y * rng.randf_range(-1.0, 1.0)
			mob(role, mx, mz, ground_y(mx, mz) + 0.1)
		# 중간 쉼터: 쉬면 쓰러졌을 때 여기서 다시 시작한다
		if not rest_done and m.x > -WILDS * 0.55:
			rest_done = true
			main.call("add_rest_beacon", P(p1.x, p1.y, 0.0), color)
		# 곁길: 주 경로 옆으로 내려가는 계단식 발판 (깊을수록 어둡고 광자가 많다)
		if i >= 1 and i % every == (every - 1) and r > 26.0:
			var steps := clampi(2 + int(prog * float(depth_max - 1)), 2, depth_max)
			var base := p1
			var made := 0
			for j in steps:
				var k := j + 2
				var tz := base.y + side * (step_size * 0.5 + rw * 0.5 + 0.1 + j * step_size)
				var tx := base.x + j * 1.3
				var top := -ds * (j + 1)
				if absf(tz) + step_size * 0.5 + 0.4 > (origin_r + tx) * sector:
					break
				slab(tx, tz, top, step_size, step_size, 1.4, shade(0.18 + 0.06 * k))
				_branch_rects.append(Rect2(tx - step_size * 0.5, tz - step_size * 0.5, step_size, step_size))
				# 암도 간격이 점프로 못 오르는 높이면 위 칸 가장자리에서 턱 계단을 깐다 (되돌아오는 길)
				if ds > 1.8:
					var edge_z := tz - side * step_size * 0.5
					ledge_stairs(Vector2(tx, edge_z - side * 0.1), Vector2(0, side), top + ds, top, minf(3.0, step_size * 0.5), 1.2)
				photons(tx, tz, top, 2, maxi(1, k - 1), step_size * 0.25)
				if j >= 1 and rng.randf() < float(th["mobs"]) * 0.8:
					mob(1 if j < 3 else 2, tx, tz, top)
				made += 1
			if made >= 3:
				photon(base.x + (made - 1) * 1.3, base.y + side * (step_size * 0.5 + rw * 0.5 + 0.1 + (made - 1) * step_size), -ds * made + 1.0, made + 2)
			side = -side
	# 길가 언덕: 둥근 바위 둔덕이 길 양옆으로 솟아 들판이 울퉁불퉁해 보이게
	var mound_c := road.darkened(0.12).lerp(grass_c, 0.25)
	for ms in mound_spots:
		var c2: Vector2 = ms[0]
		var mr2: float = ms[1]
		var bad := false
		for fl in bump_flats:
			if Vector2(c2.x - fl.x, c2.y - fl.y).length() < fl.z + mr2 + 1.0:
				bad = true
				break
		if not bad:
			var probe := Rect2(c2.x - mr2 - 1.2, c2.y - mr2 - 1.2, (mr2 + 1.2) * 2.0, (mr2 + 1.2) * 2.0)
			for br in _branch_rects:
				if br.intersects(probe):
					bad = true
					break
		if not bad:
			_mound(c2.x, c2.y, mr2, ground_y(c2.x, c2.y) + float(ms[2]), mound_c)


## 들판 지형 높이 (단계 좌표). 평평해야 하는 자리 근처에서는 0으로 가라앉는다.
func ground_y(x: float, z: float) -> float:
	if bump_amp <= 0.0:
		return 0.0
	var f := 1.0
	for fl in bump_flats:
		var d := Vector2(x - fl.x, z - fl.y).length()
		if d < fl.z + 4.0:
			f = minf(f, smoothstep(fl.z, fl.z + 4.0, d))
	if f <= 0.0:
		return 0.0
	var h := 0.6 * sin(0.23 * x + _bump_ph.x) + 0.4 * sin(0.13 * x + 0.31 * z + _bump_ph.y) + 0.25 * sin(0.9 * x + _bump_ph.z) * sin(0.8 * z + 0.6)
	var g := h * bump_amp
	if g < -0.35:
		g = -0.35 + (g + 0.35) * 0.3
	return g * f


func _flat_fade(x: float, z: float) -> float:
	var f := 1.0
	for fl in bump_flats:
		var d := Vector2(x - fl.x, z - fl.y).length()
		if d < fl.z + 4.0:
			f = minf(f, smoothstep(fl.z, fl.z + 4.0, d))
	return f


static func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


## 들판 길: 꺾인 점들을 부드러운 곡선으로 잇고, 땅 높이를 따라 오르내리며, 가장자리는 둥글게 깎인 띠.
## 윗면과 옆면(아래로 4m)을 한 메시로 만들고 같은 모양의 충돌면을 붙인다.
func _road_ribbon(pts: Array[Vector2], widths: Array[float], col: Color) -> void:
	var cs2: Array[Vector2] = []
	var ws: Array[float] = []
	for i in pts.size() - 1:
		var p0 := pts[maxi(i - 1, 0)]
		var p1 := pts[i]
		var p2 := pts[i + 1]
		var p3 := pts[mini(i + 2, pts.size() - 1)]
		var n := maxi(2, int(ceil(p1.distance_to(p2) / 0.6)))
		for s2 in n:
			var t := float(s2) / float(n)
			cs2.append(_catmull(p0, p1, p2, p3, t))
			var w0: float = widths[i]
			var w1: float = widths[mini(i + 1, widths.size() - 1)]
			ws.append(w0 if t < 0.7 else lerpf(w0, w1, (t - 0.7) / 0.3))
	cs2.append(pts[pts.size() - 1])
	ws.append(widths[widths.size() - 1])
	var cols := [-1.0, -0.66, -0.33, 0.0, 0.33, 0.66, 1.0]
	var nc := cols.size() + 2        # 양 끝에 둥근 어깨
	var grid: Array = []             # [줄][칸] = 단계 좌표 Vector3(x, y, z)
	var run := 0.0
	for j in cs2.size():
		var c := cs2[j]
		var dv := (cs2[mini(j + 1, cs2.size() - 1)] - cs2[maxi(j - 1, 0)]).normalized()
		if j > 0:
			run += c.distance_to(cs2[j - 1])
		var nv := Vector2(-dv.y, dv.x)
		var fade := _flat_fade(c.x, c.y)
		var hw := ws[j] * 0.5
		var row: Array = []
		for ci in nc:
			var lat := 0.0
			var drop := 0.0
			if ci == 0 or ci == nc - 1:
				var sgn := -1.0 if ci == 0 else 1.0
				var jit := (0.32 * sin(run * 0.55 + sgn * 1.7 + _bump_ph.x) + 0.16 * sin(run * 1.7 + sgn)) * fade
				lat = sgn * (hw + jit + 0.25 + 0.9 * fade)
				drop = 0.12 + 0.45 * fade
			else:
				var cv: float = cols[ci - 1]
				var jit2 := 0.0
				if absf(cv) > 0.99:
					jit2 = (0.32 * sin(run * 0.55 + cv * 1.7 + _bump_ph.x) + 0.16 * sin(run * 1.7 + cv)) * fade * 0.5
					drop = 0.04 * fade
				lat = cv * hw + signf(cv) * jit2
			var px := c.x + nv.x * lat
			var pz := c.y + nv.y * lat
			row.append(Vector3(px, ground_y(px, pz) - drop, pz))
		grid.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bottom := -4.0
	for j in grid.size() - 1:
		var ra: Array = grid[j]
		var rb: Array = grid[j + 1]
		for ci in nc - 1:
			var A := _pw(ra[ci])
			var B := _pw(ra[ci + 1])
			var C := _pw(rb[ci])
			var D := _pw(rb[ci + 1])
			st.add_vertex(A)
			st.add_vertex(C)
			st.add_vertex(B)
			st.add_vertex(B)
			st.add_vertex(C)
			st.add_vertex(D)
		# 옆면 (어깨에서 아래로)
		for side_i in [0, nc - 1]:
			var Ta := _pw(ra[side_i])
			var Tb := _pw(rb[side_i])
			var Ua := Vector3(Ta.x, bottom, Ta.z)
			var Ub := Vector3(Tb.x, bottom, Tb.z)
			if side_i == 0:
				st.add_vertex(Ta)
				st.add_vertex(Ua)
				st.add_vertex(Tb)
				st.add_vertex(Tb)
				st.add_vertex(Ua)
				st.add_vertex(Ub)
			else:
				st.add_vertex(Ta)
				st.add_vertex(Tb)
				st.add_vertex(Ua)
				st.add_vertex(Tb)
				st.add_vertex(Ub)
				st.add_vertex(Ua)
	st.generate_normals()
	var mesh := st.commit()
	var sb := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(col, false)
	sb.add_child(mi)
	var shape := CollisionShape3D.new()
	var tri := mesh.create_trimesh_shape()
	tri.backface_collision = true
	shape.shape = tri
	sb.add_child(shape)
	world.add_child(sb)
	road_body = sb


var road_body: StaticBody3D = null


func _pw(v: Vector3) -> Vector3:
	return P(v.x, v.z, v.y)


## 길가 둔덕: 아래로 길게 뻗은 둥근 바위 (윗면 높이 top)
func _mound(x: float, z: float, r: float, top: float, col: Color) -> void:
	var hv := (top + 4.5) * 0.5 + 0.6
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = hv * 2.0
	sm.radial_segments = 14
	sm.rings = 8
	var sb := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = mat(col, false)
	mi.visibility_range_end = 91.0
	sb.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = sm.create_convex_shape()
	sb.add_child(cs)
	sb.position = P(x, z, top - hv)
	world.add_child(sb)


func _wild_gimmick(kind: String, m: Vector2, dirv: Vector2, nrm: Vector2, rng: RandomNumberGenerator, i: int) -> void:
	match kind:
		"puddle":
			# 물레방아 계곡: 차오르는 물웅덩이(느려진다)와 물레방아
			tide(m.x, m.y, 0.0, 4.0, 4.0, -0.6, 0.25, 9.0, float(i))
			waterwheel(m.x + nrm.x * 3.4 * _rf, m.y + nrm.y * 3.4 * _rf, 0.4, 1.3)
		"fire":
			# 석탄 용광로: 길가 불기둥
			vent("fire", m.x + nrm.x * 1.0 * _rf, m.y + nrm.y * 1.0 * _rf, 0.0, 3.6, float(i) * 0.7, 1.1)
			chimney(m.x - nrm.x * 3.6 * _rf, m.y - nrm.y * 3.6 * _rf, 0.0, 4.5)
		"headwind":
			# 바람의 고원: 길을 따라 불어오는 맞바람 (옆으로 밀지 않는다)
			wind(m.x, m.y, 0.0, 2.6, 2.1, 3.0, -2.4, 0.0, 6.0, 2.2, float(i))
			windmill(m.x + nrm.x * 4.0 * _rf, m.y + nrm.y * 4.0 * _rf, 0.0, 5.0, 3, 2.0, 1.0)
		"crystals":
			# 거울 정원: 수정과 태양판, 광자가 많다
			crystal(m.x + nrm.x * 2.9 * _rf, m.y + nrm.y * 2.9 * _rf, 0.0, rng.randf_range(1.0, 2.0))
			solar_panel(m.x - nrm.x * 3.2 * _rf, m.y - nrm.y * 3.2 * _rf, 0.0, rng.randf() * TAU)
		"radiation":
			# 냉각탑 지구: 광자를 빨아들이는 방사능 웅덩이 (길 가장자리)
			pool("drain", m.x + nrm.x * 1.3 * _rf, m.y + nrm.y * 1.3 * _rf, 0.0, 0.9)
			tank(m.x - nrm.x * 3.8 * _rf, m.y - nrm.y * 3.8 * _rf, 0.0, 0.9, 2.4)
		"lava":
			# 용암 동굴: 길 옆의 용암 구덩이
			lava(m.x + nrm.x * 4.6 * _rf, m.y + nrm.y * 4.6 * _rf, -0.5, 3.0, 4.0)
			vent("rock", m.x, m.y, 0.0, 4.4, float(i) * 0.5, 1.0)
		"tide":
			# 밀물 항구: 길을 덮는 밀물 (높이 차오를 때는 아프다)
			tide(m.x, m.y, 0.0, 4.2, 4.2, -0.8, 0.9, 14.0, float(i) * 1.7)
		"arc":
			# 플라즈마 회랑: 길을 가로지르는 전기 아크 (점프로 넘는다)
			arc(m.x + nrm.x * 2.2 * _rf, m.y + nrm.y * 2.2 * _rf, m.x - nrm.x * 2.2 * _rf, m.y - nrm.y * 2.2 * _rf, 0.0, 3.2, float(i) * 0.4)




# ---------------------------------------------------------------- 빛 소품 (전구·형광등·LED 풀숲)

const LED_TINTS := [Color(0.45, 1.0, 0.95), Color(0.55, 1.0, 0.55), Color(0.78, 0.62, 1.0), Color(1.0, 0.82, 0.38), Color(0.75, 0.88, 1.0)]


## 광원 한도: 웹·낮은 그래픽에서는 줄인다
func _prop_light_cap() -> int:
	var cap := 14 if dungeon else 8
	if OS.has_feature("web"):
		cap = cap / 2
	return int(cap * clampf(Game.particles_mult(), 0.5, 1.0))


func light_prop(kind: String, x: float, z: float, y: float, want_light := false) -> Node3D:
	var lp := LightPropS.new()
	lp.kind = kind
	match kind:
		"bulb":
			lp.tint = Color(1.0, 0.86, 0.6)
		"tube":
			lp.tint = Color(0.8, 0.94, 1.0)
		_:
			lp.tint = LED_TINTS[randi() % LED_TINTS.size()]
	if want_light and prop_lights < _prop_light_cap():
		lp.lit_light = true
		prop_lights += 1
	lp.position = P(x, z, y)
	world.add_child(lp)
	return lp


## 던전 방마다 구석에 빛 소품을 둔다 (바닥 위, 다른 장치·상자·문과 겹치지 않는 자리만).
## 지형이 물리 공간에 들어간 뒤(한 물리 프레임 뒤)에 불러야 레이캐스트가 맞는다.
func scatter_room_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4271 + stage * 97
	var space := world.get_world_3d().direct_space_state
	var busy: Array[Vector3] = []
	for g in ["interact", "hittables", "enemies", "weak_points"]:
		for n in world.get_tree().get_nodes_in_group(g):
			if n is Node3D:
				busy.append((n as Node3D).global_position)
	for c in world.get_children():
		if c.get_script() == Gate or c.get_script() == Lift or c.get_script() == Vent or c.get_script() == Zone or c.get_script() == Tide:
			busy.append((c as Node3D).global_position)
	var kinds := ["bulb", "led", "tube", "led", "bulb"]
	for rm in rooms:
		if str(rm["name"]) == "보스":
			continue
		var r: Rect2 = rm["rect"]
		var y: float = float(rm["y"])
		var inset := 1.0
		var spots := [Vector2(r.position.x + inset, r.position.y + inset), Vector2(r.end.x - inset, r.position.y + inset),
			Vector2(r.position.x + inset, r.end.y - inset), Vector2(r.end.x - inset, r.end.y - inset)]
		if r.size.x > 16.0:
			spots.append(Vector2(r.get_center().x, r.position.y + inset))
		var placed := 0
		var ki := rng.randi_range(0, kinds.size() - 1)
		for sp in spots:
			if placed >= 3:
				break
			var at := P(sp.x, sp.y, y)
			var near := false
			for b in busy:
				if Vector2(b.x - at.x, b.z - at.z).length() < 1.7 and absf(b.y - at.y) < 3.0:
					near = true
					break
			if near:
				continue
			var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.5, 0), at + Vector3(0, -0.6, 0), 1)
			var hit := space.intersect_ray(q)
			if hit.is_empty() or absf(float(hit["position"].y) - y) > 0.2 or not (hit["collider"] is StaticBody3D) or hit["collider"] is AnimatableBody3D:
				continue
			# 벽 속이 아닌지 (위가 트여 있어야 한다)
			var q2 := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.2, 0), at + Vector3(0, 1.6, 0), 1)
			if not space.intersect_ray(q2).is_empty():
				continue
			var kind: String = kinds[(ki + placed) % kinds.size()]
			if kind == "led":
				# 풀숲처럼 두세 무더기
				for j in rng.randi_range(2, 3):
					light_prop("led", sp.x + rng.randf_range(-0.6, 0.6), sp.y + rng.randf_range(-0.6, 0.6), y)
			else:
				light_prop(kind, sp.x, sp.y, y, true)
				if rng.randf() < 0.5:
					light_prop(kind, sp.x + (0.7 if sp.x < r.get_center().x else -0.7), sp.y, y)
			busy.append(at)
			placed += 1
