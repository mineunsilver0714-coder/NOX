class_name PartRig
extends Node3D
## 파츠 리그: 통짜 스프라이트를 머리 / 몸통 / 다리(양발) 관절로 나눠서 따로 움직인다.
## 같은 텍스처를 region_rect로 잘라 쓰므로 외부 이미지가 필요 없고, 원본 스프라이트(논리 앵커)는
## 그대로 두되 화면에는 보이지 않게(layers = 0) 한다. 원본의 텍스처·좌우 반전·색·보임·스케일·회전을
## 매 프레임 읽어 오기 때문에 기존 코드(자세 프레임 교체, 피격 번쩍임, 가림 실루엣)는 건드리지 않는다.
##
## 모션 종류 (kind)
##   walker : 두 발 교차 보행 + 상하 바운스 + 진행 방향 기울기
##   blob   : 통통 튀는 신축 (슬라임·벌레·껍질)
##   float  : 둥둥 뜨며 아래 파츠가 늦게 따라오는 부유 (유령·드론·보스)
##   still  : 호흡과 맥동만 (포탑·식물)

const OVERLAP := 1

var src_base: Sprite3D
var src_fixed: Sprite3D
var src_eyes: Sprite3D
var src_glow: Sprite3D

var kind := "walker"
var pix := 0.05
var tw := 1
var th := 1
var hm := 1.0          # 캐릭터 높이(m)
var enabled := true
var split_legs := true

var joints: Dictionary = {}
var _rest: Dictionary = {}
var _layers: Dictionary = {}      # part -> Array[[Sprite3D, "base"|"fixed"]]
var _eyes: Sprite3D
var _glow: Sprite3D
var _tex_cache: Dictionary = {}
var _phase := 0.0

# 매 프레임 상태 (소유자가 _animate에서 넣어 준다)
var speed := 0.0       # 0~1 이동 속도 비율
var dirx := 0.0        # 화면 오른쪽 성분(-1~1)
var state := "idle"    # idle | move | windup | strike | recover | hurt | stun | air | dead
var k := 0.0           # 상태 진행도 0~1
var red := false       # 보스 패리 불가 전조
var variant := 0       # 공격 동작 종류: 0 횡베기 · 1 찌르기 · 2 회전 내려베기
var hit_x := 0.0       # 맞은 방향(화면 x, 맞은 쪽 반대로 밀린다)
var intensity := 1.0   # 전체 모션 크기 (그래픽 설정에서 줄일 수 있다)

var gait := 0.0
var _spd := 0.0
var _lean := 0.0
var _lean_v := 0.0
var _lag := 0.0
var _lag_v := 0.0
var _prev_dirx := 0.0
var bob_y := 0.0       # 부유 높이(그림자 연동용, m)


## 원본 스프라이트들을 받아 리그를 만든다. frame은 Art 프레임(size 사용).
static func attach(host: Node3D, frame: Dictionary, base: Sprite3D, fixed: Sprite3D, eyes: Sprite3D, glow: Sprite3D, motion := "walker", cut_a := 0.36, cut_b := 0.78, split := true) -> PartRig:
	var r := PartRig.new()
	r.kind = motion
	r.split_legs = split and motion == "walker"
	r.src_base = base
	r.src_fixed = fixed
	r.src_eyes = eyes
	r.src_glow = glow
	var size: Vector2i = frame["size"]
	r.tw = size.x
	r.th = size.y
	r.pix = base.pixel_size
	r.hm = r.th * r.pix
	r._phase = randf() * TAU
	r.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	host.add_child(r)
	r._build(cut_a, cut_b)
	return r


func _build(cut_a: float, cut_b: float) -> void:
	var ra: int = clampi(int(th * cut_a), 2, th - 4)
	var rb: int = clampi(int(th * cut_b), ra + 2, th - 1)
	var parts: Array = []
	parts.append(["head", Rect2(0, 0, tw, ra + OVERLAP), th - ra])
	parts.append(["torso", Rect2(0, ra, tw, rb - ra + OVERLAP), th - rb])
	if split_legs:
		var half: int = tw / 2
		parts.append(["legL", Rect2(0, rb, half + OVERLAP, th - rb), th - rb])
		parts.append(["legR", Rect2(half - OVERLAP, rb, tw - half + OVERLAP, th - rb), th - rb])
	else:
		parts.append(["legs", Rect2(0, rb, tw, th - rb), th - rb])
	for p in parts:
		var name: String = p[0]
		var rect: Rect2 = p[1]
		var pivot: float = p[2]
		var cx: float = rect.position.x + rect.size.x * 0.5
		var cy: float = rect.position.y + rect.size.y * 0.5
		var j := Node3D.new()
		var rx: float = (cx - tw * 0.5) * pix
		j.position = Vector3(rx, pivot * pix, 0)
		add_child(j)
		joints[name] = j
		_rest[name] = Vector3(rx, pivot * pix, 0)
		var arr: Array = []
		for layer in ["base", "fixed"]:
			var src: Sprite3D = src_base if layer == "base" else src_fixed
			if src == null:
				continue
			var s := src.duplicate(0) as Sprite3D
			s.layers = 1
			s.region_enabled = true
			s.region_rect = rect
			s.position = Vector3(0, 0, src.position.z)
			s.offset = Vector2(0, (th - cy) - pivot)
			j.add_child(s)
			arr.append([s, layer])
		_layers[name] = arr
	if src_eyes != null:
		_eyes = src_eyes.duplicate(0) as Sprite3D
		_eyes.layers = 1
		var head_pivot: float = th - ra
		_eyes.offset = Vector2(0, th * 0.5 - head_pivot)
		_eyes.position = Vector3(0, 0, src_eyes.position.z)
		(joints["head"] as Node3D).add_child(_eyes)
	if src_glow != null:
		_glow = src_glow.duplicate(0) as Sprite3D
		_glow.layers = 1
		_glow.position = Vector3(0, 0, src_glow.position.z)
		add_child(_glow)
	_set_sources_hidden(true)


func _set_sources_hidden(hide: bool) -> void:
	for s in [src_base, src_fixed, src_eyes, src_glow]:
		if s != null and is_instance_valid(s):
			(s as Sprite3D).layers = 0 if hide else 1


## 리그를 끄면 원본 스프라이트가 다시 보인다 (특수 연출용)
func set_enabled(on: bool) -> void:
	if on == enabled:
		return
	enabled = on
	visible = on
	_set_sources_hidden(on)


func _exit_tree() -> void:
	_set_sources_hidden(false)


func _process(delta: float) -> void:
	if not enabled or src_base == null or not is_instance_valid(src_base):
		return
	_sync_sources()
	_animate(delta)


# ---------------------------------------------------------------- 원본 상태 복사

func _sync_sources() -> void:
	var flip := src_base.flip_h
	visible = enabled and src_base.visible
	position = Vector3(src_base.position.x, src_base.position.y + bob_y, 0)
	scale = src_base.scale
	rotation = src_base.rotation
	var tb: Texture2D = src_base.texture
	var tf: Texture2D = src_fixed.texture if src_fixed != null else null
	for name in _layers:
		for pair in _layers[name]:
			var s: Sprite3D = pair[0]
			var layer: String = pair[1]
			var t: Texture2D = tb if layer == "base" else tf
			if s.texture != t:
				s.texture = t
			s.flip_h = flip
			s.modulate = src_base.modulate if layer == "base" else src_fixed.modulate
			s.transparent = src_base.transparent
	if _eyes != null:
		if _eyes.texture != src_eyes.texture:
			_eyes.texture = src_eyes.texture
		_eyes.flip_h = flip
		_eyes.modulate = src_eyes.modulate
		_eyes.visible = src_eyes.visible
	if _glow != null:
		if _glow.texture != src_glow.texture:
			_glow.texture = src_glow.texture
		_glow.flip_h = flip
		_glow.modulate = src_glow.modulate
		_glow.visible = src_glow.visible
		_glow.offset = src_glow.offset
	# 다리 좌우 반전 시 위치도 거울처럼
	var sgn := -1.0 if flip else 1.0
	for n in ["legL", "legR"]:
		if joints.has(n):
			var r: Vector3 = _rest[n]
			(joints[n] as Node3D).position.x = r.x * sgn


# ---------------------------------------------------------------- 절차적 모션

func _animate(delta: float) -> void:
	_phase += delta
	var tt := _phase
	var inten := intensity
	_spd = lerpf(_spd, speed, clampf(delta * 10.0, 0.0, 1.0))
	if _spd > 0.02:
		gait += delta * (5.0 + 9.0 * _spd)
	# 스프링: 몸통이 가속할 때 머리는 늦게 따라온다
	var target_lean: float = -dirx * 0.14 * _spd
	_lean_v += ((target_lean - _lean) * 90.0 - _lean_v * 11.0) * delta
	_lean += _lean_v * delta
	var accel: float = (dirx - _prev_dirx) / maxf(delta, 0.001)
	_prev_dirx = dirx
	_lag_v += ((-accel * 0.002 - _lag) * 70.0 - _lag_v * 8.0) * delta
	_lag += _lag_v * delta
	var h := hm
	var breath: float = sin(tt * 2.4 + _phase * 0.0)
	var pose := {}
	for n in joints:
		pose[n] = {"p": Vector2.ZERO, "r": 0.0, "s": Vector2.ONE}

	match kind:
		"walker":
			var s := sin(gait)
			var c := cos(gait)
			var bob := absf(s)
			pose["head"]["p"] = Vector2(0, bob * 0.030 * h * _spd + breath * 0.008 * h)
			pose["head"]["r"] = _lean * 0.6 + _lag + s * 0.035 * _spd
			pose["torso"]["p"] = Vector2(0, bob * 0.024 * h * _spd)
			pose["torso"]["r"] = _lean
			pose["torso"]["s"] = Vector2(1.0 - breath * 0.010, 1.0 + breath * 0.020)
			if split_legs:
				pose["legL"]["p"] = Vector2(s * 0.060 * h * _spd, maxf(0.0, c) * 0.045 * h * _spd)
				pose["legL"]["r"] = s * 0.30 * _spd
				pose["legR"]["p"] = Vector2(-s * 0.060 * h * _spd, maxf(0.0, -c) * 0.045 * h * _spd)
				pose["legR"]["r"] = -s * 0.30 * _spd
			else:
				pose["legs"]["s"] = Vector2(1.0 + s * 0.10 * _spd, 1.0 - bob * 0.05 * _spd)
		"blob":
			var hop := maxf(0.0, sin(gait))
			var idle := sin(tt * 3.0)
			var sq: float = 0.07 * idle * (1.0 - _spd) + 0.20 * _spd * (hop - 0.35)
			pose["torso"]["s"] = Vector2(1.0 - sq * 0.6, 1.0 + sq)
			pose["torso"]["p"] = Vector2(0, hop * 0.07 * h * _spd)
			pose["head"]["s"] = Vector2(1.0 + sq * 0.3, 1.0 + sq * 0.4)
			pose["head"]["p"] = Vector2(_lag * h, hop * 0.07 * h * _spd)
			pose["head"]["r"] = _lag + _lean
			pose["legs"]["s"] = Vector2(1.0 + sq * 0.8, 1.0 - sq * 0.6)
		"float":
			var w := tt * 2.2
			pose["head"]["p"] = Vector2(sin(w * 0.7) * 0.014 * h, sin(w) * 0.026 * h)
			pose["head"]["r"] = sin(w * 0.8) * 0.04 + _lean * 0.5
			pose["torso"]["p"] = Vector2(sin(w * 0.7 - 0.5) * 0.020 * h, sin(w - 0.6) * 0.030 * h)
			pose["torso"]["r"] = sin(w * 0.8 - 0.4) * 0.03 + _lean * 0.8
			pose["legs"]["p"] = Vector2(sin(w * 0.9 - 1.2) * 0.040 * h, sin(w - 1.3) * 0.034 * h)
			pose["legs"]["r"] = sin(w * 1.1 - 1.4) * 0.09
			pose["legs"]["s"] = Vector2(1.0 + sin(w * 1.3 - 1.0) * 0.05, 1.0)
			bob_y = sin(w) * 0.09 * h
		_:
			pose["head"]["s"] = Vector2(1.0 - breath * 0.012, 1.0 + breath * 0.022)
			pose["torso"]["s"] = Vector2(1.0 + breath * 0.008, 1.0 - breath * 0.012)

	# 상태별 덧칠: 선딜(웅크림) → 타격(휘두름) → 후딜(복귀)
	var kk := clampf(k, 0.0, 1.0)
	match state:
		"windup":
			var e := kk * kk
			if variant == 1:
				e *= 0.6     # 찌르기: 짧게 당긴다
			elif variant == 2:
				e = minf(1.0, e * 1.3)    # 회전: 크게 웅크린다
			var back := -dirx * 0.30 * e
			_add(pose, "torso", Vector2(-dirx * 0.06 * h * e, -0.030 * h * e), -back * 0.0 + dirx * 0.20 * e, Vector2(1.0 + 0.05 * e, 1.0 - 0.09 * e))
			_add(pose, "head", Vector2(-dirx * 0.08 * h * e, 0.010 * h * e), dirx * 0.34 * e, Vector2.ONE)
			_add(pose, "legs", Vector2(0, 0), 0.0, Vector2(1.0 + 0.10 * e, 1.0 - 0.10 * e))
			if split_legs:
				_add(pose, "legL", Vector2(-0.04 * h * e, 0), 0.0, Vector2(1.0, 1.0 - 0.12 * e))
				_add(pose, "legR", Vector2(0.04 * h * e, 0), 0.0, Vector2(1.0, 1.0 - 0.12 * e))
			if red:
				# 패리 불가 전조: 부풀고 격렬하게 떤다
				var sh: float = sin(tt * 85.0) * (0.012 + 0.03 * e) * h
				var bulge := 1.0 + 0.16 * e
				for n in pose:
					_add(pose, n, Vector2(sh * (1.0 if n != "legs" else -1.0), 0), sin(tt * 61.0) * 0.05 * e, Vector2(bulge, bulge))
		"strike":
			var e2 := 1.0 - kk
			match variant:
				1:
					# 찌르기: 몸을 앞으로 길게 뻗는다 (기울임은 적고 앞으로 미는 거리가 크다)
					_add(pose, "torso", Vector2(dirx * 0.26 * h * e2, -0.01 * h * e2), -dirx * 0.12 * e2, Vector2(1.0 + 0.24 * e2, 1.0 - 0.10 * e2))
					_add(pose, "head", Vector2(dirx * 0.30 * h * e2, -0.01 * h * e2), -dirx * 0.08 * e2, Vector2.ONE)
					_add(pose, "legs", Vector2(dirx * 0.08 * h * e2, 0), 0.0, Vector2(1.0 + 0.18 * e2, 1.0 - 0.04 * e2))
				2:
					# 회전 내려베기: 한 바퀴 돌며 뛰어올랐다 내려찍는다
					var spin := sin(kk * TAU)
					var hop := sin(kk * PI)
					_add(pose, "torso", Vector2(spin * 0.10 * h, hop * 0.08 * h), spin * 0.45, Vector2(1.0 + 0.12 * (1.0 - hop), 1.0 - 0.12 * (1.0 - hop)))
					_add(pose, "head", Vector2(-spin * 0.08 * h, hop * 0.08 * h), -spin * 0.35, Vector2.ONE)
					_add(pose, "legs", Vector2(0, hop * 0.04 * h), 0.0, Vector2(1.0 + 0.14 * (1.0 - hop), 1.0 - 0.06))
				_:
					_add(pose, "torso", Vector2(dirx * 0.16 * h * e2, 0.012 * h * e2), -dirx * 0.34 * e2, Vector2(1.0 + 0.16 * e2, 1.0 - 0.07 * e2))
					_add(pose, "head", Vector2(dirx * 0.20 * h * e2, 0), -dirx * 0.22 * e2, Vector2.ONE)
					_add(pose, "legs", Vector2(dirx * 0.05 * h * e2, 0), 0.0, Vector2(1.0 + 0.12 * e2, 1.0))
		"recover":
			var e3 := (1.0 - kk) * 0.5
			_add(pose, "torso", Vector2(dirx * 0.05 * h * e3, -0.012 * h * e3), -dirx * 0.1 * e3, Vector2.ONE)
			_add(pose, "head", Vector2(dirx * 0.04 * h * e3, 0), -dirx * 0.08 * e3, Vector2.ONE)
		"hurt":
			var e4 := 1.0 - kk
			_add(pose, "torso", Vector2(hit_x * 0.10 * h * e4, 0), hit_x * 0.22 * e4, Vector2(1.0 - hit_x * 0.0, 1.0 - 0.10 * e4))
			_add(pose, "head", Vector2(hit_x * 0.03 * h * e4, 0), hit_x * 0.42 * e4, Vector2.ONE)
			_add(pose, "legs", Vector2(-hit_x * 0.04 * h * e4, 0), 0.0, Vector2(1.0 + 0.10 * e4, 1.0))
		"stun":
			_add(pose, "head", Vector2(sin(tt * 14.0) * 0.03 * h, 0), sin(tt * 14.0) * 0.16, Vector2.ONE)
			_add(pose, "torso", Vector2(0, 0), sin(tt * 14.0 + 1.0) * 0.05, Vector2.ONE)
		"air":
			var up: float = clampf(kk, -1.0, 1.0)
			_add(pose, "legs", Vector2(0, 0.02 * h * up), 0.0, Vector2(1.0 - 0.10 * absf(up), 1.0 + 0.16 * up))
			if split_legs:
				_add(pose, "legL", Vector2(-0.03 * h, 0.03 * h * up), 0.25 * up, Vector2.ONE)
				_add(pose, "legR", Vector2(0.03 * h, 0.03 * h * up), -0.25 * up, Vector2.ONE)

	# 위 파츠가 눌리거나 늘어나면 그 위에 얹힌 머리도 같이 오르내린다
	var torso_h := (hm * 0.42)
	var dts: float = (pose["torso"]["s"].y - 1.0) * torso_h
	pose["head"]["p"].y += dts

	for n in joints:
		var j: Node3D = joints[n]
		var base: Vector3 = _rest[n]
		var pp: Dictionary = pose[n]
		var sgn := -1.0 if (src_base != null and src_base.flip_h and (n == "legL" or n == "legR")) else 1.0
		var off: Vector2 = pp["p"]
		var px: float = base.x if (n != "legL" and n != "legR") else base.x * sgn
		j.position = Vector3(px + off.x * inten, base.y + off.y * inten, 0)
		j.rotation.z = float(pp["r"]) * inten
		var sc: Vector2 = pp["s"]
		j.scale = Vector3(lerpf(1.0, sc.x, inten), lerpf(1.0, sc.y, inten), 1.0)


func _add(pose: Dictionary, n: String, p: Vector2, r: float, s: Vector2) -> void:
	if not pose.has(n):
		return
	var d: Dictionary = pose[n]
	d["p"] = (d["p"] as Vector2) + p
	d["r"] = float(d["r"]) + r
	d["s"] = Vector2((d["s"] as Vector2).x * s.x, (d["s"] as Vector2).y * s.y)
