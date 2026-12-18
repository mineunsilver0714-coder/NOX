class_name TileTex
extends RefCounted
## 바닥·벽 타일 6종(금 간 돌, 철판, 파이프 흔적, 얼룩, 닳은 면, 이끼·녹)을 구역 테마마다 시드로 만든다.
## 타일은 64×64이고, 서로 이어 붙여도 티가 나지 않게 가장자리가 순환한다.
## 각 타일은 (밝기 배율 RGB, 반사 마스크)와 (노멀 RG, 높이 B) 두 장의 아틀라스에 담겨 월드 셰이더가 고른다.
## 밝기 배율의 평균은 1.0으로 맞춰서, 타일을 입혀도 장면의 밝기는 변하지 않는다.

const T := 64
const COLS := 3
const ROWS := 2
const VARIANTS := 6

static var _cache := {}
## 끄면(테스트·비교용) 월드가 이전 모습으로 돌아간다.
static var enabled: bool = true

## 테마(0 = 허브, 1~8 = 구역 1~8): 균열 수, 이끼, 얼룩, 리벳 밀도, 색 기운(RGB 배율), 배선 스타일
const THEMES := [
	{"crack": 3, "moss": 0.20, "stain": 0.30, "rivet": 1.0, "tint": Color(1.0, 1.0, 1.02), "style": "pipe"},
	{"crack": 2, "moss": 0.60, "stain": 0.55, "rivet": 0.8, "tint": Color(0.94, 1.0, 1.06), "style": "pipe"},     # 수력: 젖은 이끼
	{"crack": 5, "moss": 0.00, "stain": 0.65, "rivet": 1.2, "tint": Color(1.08, 0.97, 0.90), "style": "pipe"},    # 화력: 그을음
	{"crack": 2, "moss": 0.15, "stain": 0.20, "rivet": 0.6, "tint": Color(0.98, 1.04, 0.98), "style": "pipe"},    # 풍력
	{"crack": 1, "moss": 0.00, "stain": 0.15, "rivet": 1.6, "tint": Color(1.05, 1.02, 0.94), "style": "circuit"}, # 태양광
	{"crack": 2, "moss": 0.05, "stain": 0.35, "rivet": 1.4, "tint": Color(0.96, 1.05, 0.98), "style": "pipe"},    # 원자력
	{"crack": 6, "moss": 0.00, "stain": 0.50, "rivet": 0.5, "tint": Color(1.08, 0.96, 0.90), "style": "pipe"},    # 지열: 균열 많음
	{"crack": 2, "moss": 0.45, "stain": 0.60, "rivet": 1.0, "tint": Color(0.92, 1.0, 1.08), "style": "pipe"},     # 조력: 물때
	{"crack": 1, "moss": 0.00, "stain": 0.10, "rivet": 1.1, "tint": Color(1.02, 0.96, 1.08), "style": "circuit"}, # 핵융합
]


static func atlas(theme: int) -> Dictionary:
	theme = clampi(theme, 0, THEMES.size() - 1)
	if _cache.has(theme):
		return _cache[theme]
	var th: Dictionary = THEMES[theme]
	var aw: int = T * COLS
	var ah: int = T * ROWS
	var alb := Image.create(aw, ah, false, Image.FORMAT_RGBA8)
	var nrm := Image.create(aw, ah, false, Image.FORMAT_RGBA8)
	for v in VARIANTS:
		var tile: Dictionary = _make(v, theme, th)
		var ox: int = (v % COLS) * T
		var oy: int = (v / COLS) * T
		_store(tile, alb, nrm, ox, oy, th["tint"])
	alb.generate_mipmaps()
	nrm.generate_mipmaps()
	var out := {
		"albedo": ImageTexture.create_from_image(alb),
		"normal": ImageTexture.create_from_image(nrm),
	}
	_cache[theme] = out
	return out


# ------------------------------------------------------------ 값 노이즈 (타일 가장자리가 이어지도록 순환)

static func _h(x: int, y: int, salt: int) -> float:
	var v: int = x * 374761393 + y * 668265263 + salt * 1442695041
	v = (v ^ (v >> 13)) * 1274126177
	v = v ^ (v >> 16)
	return float(v & 0xFFFF) / 65535.0


static var _lat_cache := {}


## 격자 꼭짓점 값 표 (셀 크기·시드별로 한 번만 만든다)
static func _lat(cell: int, salt: int) -> PackedFloat32Array:
	var key: int = cell * 100003 + salt
	if _lat_cache.has(key):
		return _lat_cache[key]
	var g: int = T / cell
	var a := PackedFloat32Array()
	a.resize(g * g)
	for y in g:
		for x in g:
			a[y * g + x] = _h(x, y, salt)
	_lat_cache[key] = a
	return a


static func _pn(x: float, y: float, cell: int, salt: int) -> float:
	var g: int = T / cell
	var t := _lat(cell, salt)
	var fx: float = x / cell
	var fy: float = y / cell
	var ix: int = floori(fx)
	var iy: int = floori(fy)
	var tx: float = fx - ix
	var ty: float = fy - iy
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var x0: int = posmod(ix, g)
	var x1: int = posmod(ix + 1, g)
	var y0: int = posmod(iy, g) * g
	var y1: int = posmod(iy + 1, g) * g
	return lerpf(lerpf(t[y0 + x0], t[y0 + x1], tx), lerpf(t[y1 + x0], t[y1 + x1], tx), ty)


static func _fbm(x: float, y: float, salt: int) -> float:
	return _pn(x, y, 32, salt) * 0.55 + _pn(x, y, 8, salt + 2) * 0.45


static func _bayer(x: int, y: int) -> float:
	return float(PixelTex.BAYER[(y & 3) * 4 + (x & 3)]) / 16.0 - 0.5


# ------------------------------------------------------------ 타일 한 장: {lum, tr, tg, tb, hgt, spec} (각 T*T)

static func _blank() -> Dictionary:
	var d := {}
	for k in ["lum", "hgt", "spec", "tr", "tg", "tb"]:
		var a := PackedFloat32Array()
		a.resize(T * T)
		d[k] = a
	d["lum"].fill(1.0)
	d["tr"].fill(1.0)
	d["tg"].fill(1.0)
	d["tb"].fill(1.0)
	d["spec"].fill(0.3)
	return d


static func _crack_walk(d: Dictionary, rng: RandomNumberGenerator, steps: int, depth: float) -> void:
	var p := Vector2(rng.randf_range(0, T), rng.randf_range(0, T))
	var a: float = rng.randf() * TAU
	for s in steps:
		a += rng.randf_range(-0.45, 0.45)
		p += Vector2(cos(a), sin(a))
		var i: int = posmod(int(p.y), T) * T + posmod(int(p.x), T)
		d["lum"][i] *= 0.55
		d["hgt"][i] -= depth
		# 금 옆쪽 하이라이트 (모서리가 빛을 받는 느낌)
		var j: int = posmod(int(p.y), T) * T + posmod(int(p.x) - 1, T)
		d["lum"][j] *= 1.12
		if rng.randf() < 0.05:
			var b: float = a + (PI * 0.5 if rng.randf() < 0.5 else -PI * 0.5)
			var q := p
			for t in 12:
				q += Vector2(cos(b), sin(b))
				var k: int = posmod(int(q.y), T) * T + posmod(int(q.x), T)
				d["lum"][k] *= 0.65
				d["hgt"][k] -= depth * 0.7


static func _make(v: int, theme: int, th: Dictionary) -> Dictionary:
	var d := _blank()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7000 + theme * 131 + v * 17
	var salt: int = theme * 97 + v * 13
	for y in T:
		for x in T:
			var i: int = y * T + x
			var n: float = _fbm(x, y, salt)
			# 3~4단계로 양자화 + 디더링 → 도트 느낌의 얼룩
			var q: float = floorf((n + _bayer(x, y) * 0.22) * 4.0) / 4.0
			d["lum"][i] = 0.91 + q * 0.18
			d["hgt"][i] = n * 0.9
	match v:
		0:
			# 금 간 돌바닥
			for c in int(th["crack"]) + 1:
				_crack_walk(d, rng, 70, 0.7)
			for k in 26:
				var px: int = rng.randi_range(0, T - 2)
				var py: int = rng.randi_range(0, T - 2)
				var i: int = py * T + px
				d["lum"][i] *= 0.7
				d["hgt"][i] -= 0.5
				d["lum"][i + 1] *= 1.08
		1:
			# 철판: 32px 패널, 이음선, 모서리 리벳, 결 방향 솔질
			for y in T:
				for x in T:
					var i: int = y * T + x
					d["spec"][i] = 0.85
					d["lum"][i] = d["lum"][i] * 0.6 + 0.4 + (_h(x >> 3, y, salt) - 0.5) * 0.06
					var mx: int = x & 31
					var my: int = y & 31
					if mx == 0 or my == 0:
						d["lum"][i] *= 0.55
						d["hgt"][i] -= 1.1
					elif mx == 1 or my == 1:
						d["lum"][i] *= 1.15
						d["hgt"][i] += 0.2
			var rv: float = float(th["rivet"])
			for oy in [0, 32]:
				for ox in [0, 32]:
					for c in [Vector2i(5, 5), Vector2i(26, 5), Vector2i(5, 26), Vector2i(26, 26)]:
						if rng.randf() > 0.5 + rv * 0.4:
							continue
						_rivet(d, ox + c.x, oy + c.y)
		2:
			if th["style"] == "circuit":
				# 회로 배선 흔적: 직각으로 꺾이는 홈 + 접점
				for k in 5:
					var x: int = rng.randi_range(4, T - 5)
					var y: int = rng.randi_range(4, T - 5)
					var dir: int = rng.randi_range(0, 1)
					for s in 22:
						if rng.randf() < 0.18:
							dir = 1 - dir
						if dir == 0:
							x += 1
						else:
							y += 1
						var i: int = posmod(y, T) * T + posmod(x, T)
						d["lum"][i] *= 0.62
						d["hgt"][i] -= 0.8
						d["spec"][i] = 0.9
					_rivet(d, posmod(x, T - 3), posmod(y, T - 3))
			else:
				# 파이프 흔적: 가로 관 (원통 단면 명암) + 이음 고정쇠 + 가는 세로 관
				for y in range(18, 36):
					var u: float = (y - 18) / 17.0
					var prof: float = sin(u * PI)
					for x in T:
						var i: int = y * T + x
						d["hgt"][i] += prof * 2.2
						var tone: float = floorf((1.0 - u * 0.9 + _bayer(x, y) * 0.2) * 3.0) / 3.0
						d["lum"][i] = 0.62 + tone * 0.55
						d["spec"][i] = 0.8
				for x in range(10, 14):
					for y in range(15, 39):
						var i: int = y * T + x
						d["lum"][i] *= 0.6
						d["hgt"][i] += 0.6
				for x in range(44, 48):
					for y in range(15, 39):
						var i: int = y * T + x
						d["lum"][i] *= 0.6
						d["hgt"][i] += 0.6
				for x in range(54, 58):
					for y in T:
						var i: int = y * T + x
						d["hgt"][i] += sin((x - 54) / 3.0 * PI) * 1.4
						d["lum"][i] *= 0.82 + 0.3 * sin((x - 54) / 3.0 * PI)
		3:
			# 얼룩: 저주파 번짐 + 세로로 흘러내린 자국
			var st: float = float(th["stain"])
			for y in T:
				for x in T:
					var i: int = y * T + x
					var b: float = _pn(x, y, 32, salt + 40)
					if b > 0.62 - st * 0.18:
						var k: float = clampf((b - (0.62 - st * 0.18)) * 5.0, 0.0, 1.0)
						d["lum"][i] *= 1.0 - 0.36 * k
						d["tr"][i] *= 1.0 + 0.10 * k
						d["tg"][i] *= 1.0 - 0.02 * k
						d["tb"][i] *= 1.0 - 0.16 * k
					var streak: float = _pn(x * 4.0, y, 8, salt + 50)
					if streak > 0.72 and _pn(x, y, 16, salt + 60) > 0.5:
						d["lum"][i] *= 0.84
						d["hgt"][i] -= 0.3
		4:
			# 닳은 면: 짧은 긁힘
			for k in 18:
				var x0: int = rng.randi_range(0, T - 1)
				var y0: int = rng.randi_range(0, T - 1)
				var dx: int = rng.randi_range(-1, 1)
				for s in rng.randi_range(5, 12):
					var i: int = posmod(y0 + s, T) * T + posmod(x0 + dx * s / 3, T)
					d["lum"][i] *= 1.16
					d["hgt"][i] += 0.15
					d["spec"][i] = 0.7
		5:
			# 이끼·녹
			var ms: float = float(th["moss"])
			for y in T:
				for x in T:
					var i: int = y * T + x
					var b: float = _pn(x, y, 16, salt + 70) * 0.7 + _pn(x, y, 8, salt + 71) * 0.3
					var thr: float = 0.60 - ms * 0.25
					if b > thr + _bayer(x, y) * 0.10:
						d["lum"][i] *= 0.9
						d["tr"][i] *= 0.88 if ms > 0.1 else 1.12
						d["tg"][i] *= 1.10 if ms > 0.1 else 0.96
						d["tb"][i] *= 0.88 if ms > 0.1 else 0.82
						d["hgt"][i] += 0.35
	return d


static func _rivet(d: Dictionary, cx: int, cy: int) -> void:
	for dy in 4:
		for dx in 4:
			var i: int = posmod(cy + dy, T) * T + posmod(cx + dx, T)
			var r: float = Vector2(dx - 1.5, dy - 1.5).length()
			if r < 2.0:
				d["hgt"][i] += (2.0 - r) * 0.8
				d["spec"][i] = 0.95
				d["lum"][i] *= 1.0 + (0.25 if (dx + dy) < 3 else -0.22)


## 타일을 아틀라스에 옮기며 평균 밝기를 1.0으로 정규화하고, 높이에서 노멀을 계산한다.
static func _store(d: Dictionary, alb: Image, nrm: Image, ox: int, oy: int, tint: Color) -> void:
	var sum: float = 0.0
	for i in T * T:
		var l: float = d["lum"][i] * (0.299 * d["tr"][i] * tint.r + 0.587 * d["tg"][i] * tint.g + 0.114 * d["tb"][i] * tint.b)
		sum += l
	var norm: float = float(T * T) / maxf(sum, 0.001)
	var ab := alb.get_data()
	var nb := nrm.get_data()
	var aw: int = alb.get_width()
	var lum: PackedFloat32Array = d["lum"]
	var tr: PackedFloat32Array = d["tr"]
	var tg: PackedFloat32Array = d["tg"]
	var tb: PackedFloat32Array = d["tb"]
	var sp: PackedFloat32Array = d["spec"]
	var hg: PackedFloat32Array = d["hgt"]
	for y in T:
		var ym: int = posmod(y - 1, T) * T
		var yp: int = posmod(y + 1, T) * T
		var yc: int = y * T
		for x in T:
			var i: int = yc + x
			var l: float = lum[i] * norm
			var o: int = ((oy + y) * aw + ox + x) * 4
			ab[o] = clampi(int(l * tr[i] * tint.r * 127.5), 0, 255)
			ab[o + 1] = clampi(int(l * tg[i] * tint.g * 127.5), 0, 255)
			ab[o + 2] = clampi(int(l * tb[i] * tint.b * 127.5), 0, 255)
			ab[o + 3] = clampi(int(sp[i] * 255.0), 0, 255)
			var nx: float = clampf((hg[yc + posmod(x - 1, T)] - hg[yc + posmod(x + 1, T)]) * 0.9, -1.0, 1.0)
			var ny: float = clampf((hg[ym + x] - hg[yp + x]) * 0.9, -1.0, 1.0)
			nb[o] = int((nx * 0.5 + 0.5) * 255.0)
			nb[o + 1] = int((ny * 0.5 + 0.5) * 255.0)
			nb[o + 2] = clampi(int((hg[i] * 0.2 + 0.5) * 255.0), 0, 255)
			nb[o + 3] = 255
	alb.set_data(alb.get_width(), alb.get_height(), false, Image.FORMAT_RGBA8, ab)
	nrm.set_data(nrm.get_width(), nrm.get_height(), false, Image.FORMAT_RGBA8, nb)
