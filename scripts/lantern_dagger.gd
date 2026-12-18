class_name LanternDagger
extends Node3D
## 랜턴 단검: 칼날 자체가 길쭉한 유리 랜턴이다.
## 유리 칼날(반투명) 안에 광원 코어가 있고, 금속 뼈대(칼끝 캡·받침·살대 둘)와 고리형 손잡이가 붙는다.
## 평소에는 완전히 꺼져 있다(코어는 꺼진 심지처럼 검고 유리는 탁하다).
## 무언가를 맞히거나 패리한 순간에만 코어에서 빛이 터져 유리 전체가 환해졌다가 곧 다시 꺼진다.
## 크기는 플레이어 도트 크기(PIXEL)에 비례하고, 칼날 길이는 사거리 배율(Game.weapon_reach)을 따라 자란다.
## 손 피벗은 PartRig의 몸통 관절 아래에 붙어 몸 기울임을 같이 탄다.

const GLASS_DARK := Color(0.16, 0.2, 0.26, 0.42)
const METAL := Color(0.28, 0.27, 0.3)
const METAL_HI := Color(0.55, 0.53, 0.5)
const CORE_OFF := Color(0.05, 0.045, 0.04)

var pix := 0.046
var glass: MeshInstance3D
var core_root: Node3D
var frame_root: Node3D
var handle: Node3D
var glass_mat: StandardMaterial3D
var core_mat: StandardMaterial3D
var metal_mat: StandardMaterial3D
var length := 0.0            # 현재 칼날 길이(m)
var core_kind := -1          # 지금 만들어 둔 광원 모양 (무기 단계)

# 발광: peak(0~1.4) → 지속 dur 동안 ease-out으로 0까지
var glow := 0.0
var _peak := 0.0
var _t := 0.0
var _dur := 0.1
var _white := 0.0            # 패리 때 흰 섬광 비율


func _init(pixel := 0.046) -> void:
	pix = pixel


func _ready() -> void:
	glass_mat = StandardMaterial3D.new()
	glass_mat.albedo_color = GLASS_DARK
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass_mat.emission_enabled = true
	glass_mat.emission = Color(0, 0, 0)
	glass_mat.emission_energy_multiplier = 0.0
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	core_mat = Art.glow_material(CORE_OFF, 0.0)
	core_mat.albedo_color = CORE_OFF
	metal_mat = StandardMaterial3D.new()
	metal_mat.albedo_color = METAL
	metal_mat.roughness = 0.6
	metal_mat.metallic = 0.4
	glass = MeshInstance3D.new()
	glass.material_override = glass_mat
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glass)
	core_root = Node3D.new()
	add_child(core_root)
	frame_root = Node3D.new()
	add_child(frame_root)
	handle = Node3D.new()
	add_child(handle)
	_build_handle()
	rebuild()


## 칼날 길이·광원 모양을 현재 단계에 맞춰 다시 짓는다 (발전소 가동 후 / 처음)
func rebuild() -> void:
	var reach := Game.weapon_reach()
	length = pix * 9.0 * reach
	var w := pix * 2.4
	var bm := BoxMesh.new()
	bm.size = Vector3(w, length, w * 0.55)
	glass.mesh = bm
	glass.position = Vector3(0, length * 0.5 + pix * 1.2, 0)
	for c in frame_root.get_children():
		c.queue_free()
	# 금속 뼈대: 칼끝 캡(뾰족) · 아래 받침 · 세로 살대 둘
	var cap := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(w * 1.15, pix * 2.2, w * 0.7)
	cap.mesh = pm
	cap.material_override = metal_mat
	cap.position = Vector3(0, pix * 1.2 + length + pix * 1.1, 0)
	frame_root.add_child(cap)
	var guard := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(w * 1.9, pix * 1.1, w * 0.8)
	guard.mesh = gm
	guard.material_override = metal_mat
	guard.position = Vector3(0, pix * 0.75, 0)
	frame_root.add_child(guard)
	for sx in [-1.0, 1.0]:
		var bar := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(pix * 0.35, length, w * 0.62)
		bar.mesh = b
		bar.material_override = metal_mat
		bar.position = Vector3(sx * w * 0.5, length * 0.5 + pix * 1.2, 0)
		frame_root.add_child(bar)
	_build_core(Game.weapon_index())


func _build_handle() -> void:
	var grip := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(pix * 1.0, pix * 2.6, pix * 1.0)
	grip.mesh = gm
	grip.material_override = metal_mat
	grip.position = Vector3(0, -pix * 1.0, 0)
	handle.add_child(grip)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = pix * 0.55
	tm.outer_radius = pix * 1.05
	tm.rings = 10
	tm.ring_segments = 6
	ring.mesh = tm
	ring.rotation.x = PI * 0.5
	var rm := StandardMaterial3D.new()
	rm.albedo_color = METAL_HI
	rm.metallic = 0.5
	ring.material_override = rm
	ring.position = Vector3(0, -pix * 2.9, 0)
	handle.add_child(ring)


## 광원 코어 모양: 횃불 불꽃 → 등잔 심지 → 가스 맨틀 → 카바이드 → 아크 → 필라멘트 → 네온관 → 형광관 → LED 칩
func _build_core(kind: int) -> void:
	core_kind = kind
	for c in core_root.get_children():
		c.queue_free()
	var base_y := pix * 1.2
	var L := length
	var parts: Array = []      # [mesh, 위치]
	match kind:
		0:
			var p := PrismMesh.new()
			p.size = Vector3(pix * 1.4, L * 0.45, pix * 0.8)
			parts.append([p, Vector3(0, base_y + L * 0.3, 0)])
		1:
			var b := BoxMesh.new()
			b.size = Vector3(pix * 0.45, L * 0.32, pix * 0.45)
			parts.append([b, Vector3(0, base_y + L * 0.2, 0)])
			var s := SphereMesh.new()
			s.radius = pix * 0.55
			s.height = pix * 1.4
			parts.append([s, Vector3(0, base_y + L * 0.4, 0)])
		2:
			var s2 := SphereMesh.new()
			s2.radius = pix * 0.85
			s2.height = pix * 2.2
			s2.radial_segments = 8
			s2.rings = 4
			parts.append([s2, Vector3(0, base_y + L * 0.45, 0)])
		3:
			var c := CylinderMesh.new()
			c.top_radius = pix * 0.5
			c.bottom_radius = pix * 0.7
			c.height = L * 0.35
			c.radial_segments = 6
			parts.append([c, Vector3(0, base_y + L * 0.25, 0)])
		4:
			for yy in [0.3, 0.62]:
				var b2 := BoxMesh.new()
				b2.size = Vector3(pix * 0.5, L * 0.22, pix * 0.5)
				parts.append([b2, Vector3(0, base_y + L * yy, 0)])
		5:
			var t := TorusMesh.new()
			t.inner_radius = pix * 0.35
			t.outer_radius = pix * 0.6
			t.rings = 8
			t.ring_segments = 4
			for yy2 in [0.35, 0.5, 0.65]:
				parts.append([t, Vector3(0, base_y + L * yy2, 0)])
		6:
			var b3 := BoxMesh.new()
			b3.size = Vector3(pix * 0.4, L * 0.78, pix * 0.4)
			parts.append([b3, Vector3(-pix * 0.35, base_y + L * 0.5, 0)])
			parts.append([b3, Vector3(pix * 0.35, base_y + L * 0.5, 0)])
		7:
			var c2 := CylinderMesh.new()
			c2.top_radius = pix * 0.6
			c2.bottom_radius = pix * 0.6
			c2.height = L * 0.88
			c2.radial_segments = 6
			parts.append([c2, Vector3(0, base_y + L * 0.5, 0)])
		_:
			var chip := BoxMesh.new()
			chip.size = Vector3(pix * 0.9, pix * 0.9, pix * 0.5)
			for yy3 in [0.2, 0.4, 0.6, 0.8]:
				parts.append([chip, Vector3(0, base_y + L * yy3, 0)])
	for pr in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = pr[0]
		mi.material_override = core_mat
		mi.position = pr[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core_root.add_child(mi)


## 번쩍임. level 1.0 = 맞힘, 0.25 = 허공, 1.4 = 3타. white = 패리 섬광(흰빛 섞기)
func flash(level: float, white := 0.0) -> void:
	if Game.weapon_index() != core_kind or absf(pix * 9.0 * Game.weapon_reach() - length) > 0.001:
		rebuild()
	_peak = maxf(level, glow)
	_white = white
	_t = 0.0
	_dur = 0.10 + 0.012 * Game.weapon_index()
	glow = _peak
	_apply()


func is_lit() -> bool:
	return glow > 0.01


func _process(delta: float) -> void:
	if _peak <= 0.0:
		return
	_t += delta
	var u := clampf(_t / _dur, 0.0, 1.0)
	glow = _peak * (1.0 - u) * (1.0 - u)
	if u >= 1.0:
		glow = 0.0
		_peak = 0.0
	_apply()


func _apply() -> void:
	var w := Game.weapon_index()
	var col := Game.weapon_color().lerp(Color(1, 1, 1), _white)
	if glow <= 0.0:
		core_mat.albedo_color = CORE_OFF
		core_mat.emission = Color(0, 0, 0)
		core_mat.emission_energy_multiplier = 0.0
		glass_mat.albedo_color = GLASS_DARK
		glass_mat.emission = Color(0, 0, 0)
		glass_mat.emission_energy_multiplier = 0.0
		return
	var e := (2.5 + 0.9 * w) * glow
	core_mat.albedo_color = CORE_OFF.lerp(col, clampf(glow, 0.0, 1.0))
	core_mat.emission = col
	core_mat.emission_energy_multiplier = e
	# 유리는 코어 빛이 비쳐 은은하게 따라 밝아진다 (코어의 약 30%)
	glass_mat.albedo_color = GLASS_DARK.lerp(Color(col.r, col.g, col.b, 0.6), clampf(glow, 0.0, 1.0))
	glass_mat.emission = col
	glass_mat.emission_energy_multiplier = e * 0.3


## 칼끝(월드 좌표): 스파크·찌르기 선 효과에 쓴다
func tip_global() -> Vector3:
	return to_global(Vector3(0, pix * 1.2 + length + pix * 1.5, 0))
