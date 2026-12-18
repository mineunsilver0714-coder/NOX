class_name PixelTex
extends RefCounted
## 스프라이트 후처리: 도트 그림을 2배 해상도로 키우고, 입체 명암(3~4단계 + 디더링), 천 주름·리벳 같은
## 표면 디테일, 1px 어두운 외곽선을 입힌다. 밝기는 원본 평균과 같도록 맞춰서 조명 설정은 그대로 둔다.
## 단계마다 함수가 따로 있어서(거리 → 명암 → 디테일 → 외곽선) 부위별 애니메이션 단계에서도 재사용할 수 있다.

static var S: int = 2  # 해상도 배율 (24px 도트 → 48px, 32px → 64px)
const OUT := Color(0.05, 0.05, 0.07)
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const LIGHT := Vector3(-0.45, -0.55, 0.70)
# 명암 4단계 (그림자 / 중간 그림자 / 기본 / 하이라이트)
const TONES := [0.66, 0.84, 1.0, 1.1]


const MAXD := 160
static var _fold_tab := PackedFloat32Array()
static var _speck_tab := PackedByteArray()


## 위치 기준 주름·점 무늬 표 (한 번만 계산해서 모든 프레임이 공유한다)
static func _tables() -> void:
	if _fold_tab.size() > 0:
		return
	_fold_tab.resize(MAXD * MAXD)
	_speck_tab.resize(MAXD * MAXD)
	for y in MAXD:
		for x in MAXD:
			_fold_tab[y * MAXD + x] = _vnoise(x * 0.20 + y * 0.09, y * 0.42, 11)
			var m: int = 0
			if _hash(x >> 2, y >> 2, 5) < 0.022:
				if (x & 3) == 1 and (y & 3) == 1:
					m = 1
				elif (x & 3) == 2 and (y & 3) == 2:
					m = 2
			_speck_tab[y * MAXD + x] = m


static func _hash(x: int, y: int, salt: int) -> float:
	var h: int = x * 374761393 + y * 668265263 + salt * 1442695041
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xFFFF) / 65535.0


static func _vnoise(fx: float, fy: float, salt: int) -> float:
	var ix: int = floori(fx)
	var iy: int = floori(fy)
	var tx: float = fx - ix
	var ty: float = fy - iy
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a: float = _hash(ix, iy, salt)
	var b: float = _hash(ix + 1, iy, salt)
	var c: float = _hash(ix, iy + 1, salt)
	var d: float = _hash(ix + 1, iy + 1, salt)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)


## 1단계: 투명한 곳까지의 거리 (몸통의 둥근 정도) — 가장자리는 낮고 안쪽은 높다
static func _distance(alpha: PackedByteArray, w: int, h: int) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(w * h)
	for y in h:
		for x in w:
			var i: int = y * w + x
			if alpha[i] == 0:
				d[i] = 0.0
			elif x == 0 or y == 0 or x == w - 1 or y == h - 1:
				d[i] = 1.0
			else:
				d[i] = 99.0
	for y in range(1, h):
		for x in range(1, w):
			var i: int = y * w + x
			if d[i] > 0.0:
				d[i] = minf(d[i], minf(d[i - 1], d[i - w]) + 1.0)
	for y in range(h - 2, -1, -1):
		for x in range(w - 2, -1, -1):
			var i: int = y * w + x
			if d[i] > 0.0:
				d[i] = minf(d[i], minf(d[i + 1], d[i + w]) + 1.0)
	return d


## 2단계: 표면 높이 = 둥근 몸통 + 천 주름 + 얼룩. 노멀(기울기)로 빛 방향 명암을 계산한다.
static func _height(dist: PackedFloat32Array, alpha: PackedByteArray, w: int, h: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(w * h)
	for y in h:
		for x in w:
			var i: int = y * w + x
			if alpha[i] == 0:
				continue
			var dome: float = sqrt(minf(dist[i], 11.0) / 11.0)
			# 천 주름: 비스듬히 늘어진 잔물결의 골
			var fold: float = _fold_tab[mini(y, MAXD - 1) * MAXD + mini(x, MAXD - 1)]
			var ridge: float = 1.0 - absf(fold - 0.5) * 2.0
			out[i] = dome * 5.0 + ridge * 0.35 * minf(dist[i] / 3.0, 1.0)
	return out


## 3단계: 명암 단계 + 디더링 + 표면 점(리벳·반짝임) → 픽셀별 밝기 배율
static func _tones(height: PackedFloat32Array, dist: PackedFloat32Array, alpha: PackedByteArray, w: int, h: int) -> PackedFloat32Array:
	var mult := PackedFloat32Array()
	mult.resize(w * h)
	var l := LIGHT.normalized()
	for y in h:
		for x in w:
			var i: int = y * w + x
			if alpha[i] == 0:
				continue
			var xl: int = maxi(x - 1, 0)
			var xr: int = mini(x + 1, w - 1)
			var yu: int = maxi(y - 1, 0)
			var yd: int = mini(y + 1, h - 1)
			var gx: float = (height[y * w + xr] - height[y * w + xl]) * 0.5
			var gy: float = (height[yd * w + x] - height[yu * w + x]) * 0.5
			var n := Vector3(-gx, -gy, 1.0).normalized()
			var s: float = n.dot(l)
			# 아래쪽일수록 살짝 어둡게 (바닥에 가까운 접지감)
			s -= 0.18 * (float(y) / float(h) - 0.5)
			var bay: float = float(BAYER[(y & 3) * 4 + (x & 3)]) / 16.0 - 0.5
			var t: float = s * 1.25 + bay * 0.16
			var m: float
			if t < 0.18:
				m = TONES[0]
			elif t < 0.46:
				m = TONES[1]
			elif t < 0.80:
				m = TONES[2]
			else:
				m = TONES[3]
			# 표면 점: 흰 점 + 아래-오른쪽 그림자 (리벳, 금속 광택, 천 올)
			var tab: int = mini(y, MAXD - 1) * MAXD + mini(x, MAXD - 1)
			if dist[i] >= 3.0:
				var sk: int = _speck_tab[tab]
				if sk == 1:
					m *= 1.22
				elif sk == 2:
					m *= 0.78
			# 주름 골 선
			var f: float = _fold_tab[tab]
			if absf(f - 0.5) < 0.02 and dist[i] >= 2.0:
				m *= 0.82
			mult[i] = m
	return mult


## 4단계: 1px 어두운 외곽선
static func _outline(data: PackedByteArray, w: int, h: int) -> void:
	var marks := PackedInt32Array()
	for y in h:
		for x in w:
			var i: int = (y * w + x) * 4
			if data[i + 3] != 0:
				continue
			var near: bool = false
			if x > 0 and data[(y * w + x - 1) * 4 + 3] != 0 and not _is_out(data, (y * w + x - 1) * 4):
				near = true
			elif x < w - 1 and data[(y * w + x + 1) * 4 + 3] != 0 and not _is_out(data, (y * w + x + 1) * 4):
				near = true
			elif y > 0 and data[((y - 1) * w + x) * 4 + 3] != 0 and not _is_out(data, ((y - 1) * w + x) * 4):
				near = true
			elif y < h - 1 and data[((y + 1) * w + x) * 4 + 3] != 0 and not _is_out(data, ((y + 1) * w + x) * 4):
				near = true
			if near:
				marks.append(i)
	var o := OUT.to_rgba32()
	for i in marks:
		data[i] = (o >> 24) & 0xFF
		data[i + 1] = (o >> 16) & 0xFF
		data[i + 2] = (o >> 8) & 0xFF
		data[i + 3] = 255


static func _is_out(data: PackedByteArray, i: int) -> bool:
	return data[i] == 13 and data[i + 1] == 13 and data[i + 2] == 18


static func _up(img: Image) -> Image:
	var c := img.duplicate() as Image
	c.resize(img.get_width() * S, img.get_height() * S, Image.INTERPOLATE_NEAREST)
	return c


## 한 프레임(base/eyes/lamp/fixed 레이어)을 고해상도로 만든다. 반환: {base, eyes, lamp, fixed: Image, w, h}
static func enhance(base: Image, eyes: Image, lamp: Image, fixed: Image) -> Dictionary:
	_tables()
	var hb := _up(base)
	var w: int = hb.get_width()
	var h: int = hb.get_height()
	var data: PackedByteArray = hb.get_data()
	var alpha := PackedByteArray()
	alpha.resize(w * h)
	var lum_before: float = 0.0
	var count: int = 0
	for i in w * h:
		var a: int = data[i * 4 + 3]
		alpha[i] = 255 if a > 127 else 0
		if a > 127:
			lum_before += 0.299 * data[i * 4] + 0.587 * data[i * 4 + 1] + 0.114 * data[i * 4 + 2]
			count += 1
	var dist := _distance(alpha, w, h)
	var height := _height(dist, alpha, w, h)
	var mult := _tones(height, dist, alpha, w, h)
	# 평균 밝기를 원본과 같게 맞춘다 (조명 설정 보존)
	var lum_after: float = 0.0
	for i in w * h:
		if alpha[i] != 0:
			lum_after += (0.299 * data[i * 4] + 0.587 * data[i * 4 + 1] + 0.114 * data[i * 4 + 2]) * mult[i]
	# 반만 보정해서 그림자 단계가 흰 옷에서도 보이게 한다 (평균 밝기 차이는 ±5% 안쪽)
	var norm: float = clampf(lerpf(1.0, lum_before / maxf(lum_after, 1.0), 0.5), 0.95, 1.05)
	var hf := _up(fixed)
	var fdata: PackedByteArray = hf.get_data()
	for i in w * h:
		if alpha[i] == 0:
			continue
		var m: float = mult[i] * norm
		for k in 3:
			var v: float = data[i * 4 + k] * m * (1.0 + (0.05 if k == 2 else -0.02) * clampf((1.0 - m) * 4.0, 0.0, 1.0))
			if m > 1.0:
				v = data[i * 4 + k] + (255.0 - data[i * 4 + k]) * (m - 1.0) * 0.9
			data[i * 4 + k] = clampi(int(v), 0, 255)
			if fdata[i * 4 + 3] != 0:
				var fv: float = fdata[i * 4 + k] * m
				fdata[i * 4 + k] = clampi(int(fv), 0, 255)
		data[i * 4 + 3] = 255
	_outline(data, w, h)
	return {
		"base": Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data),
		"eyes": _up(eyes),
		"lamp": _up(lamp),
		"fixed": Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, fdata),
		"w": w, "h": h,
	}
