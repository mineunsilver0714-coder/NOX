class_name BossArt
## 보스 9종의 픽셀 아트. 고유한 색으로 그리고(등급 색 없음), "glow"는 어둠 속에서도 빛난다.
## 동작: idle_0, idle_1, windup, attack, hurt, exposed(약점이 드러난 기절)


const STONE := Color(0.46, 0.5, 0.46)
const STONE_D := Color(0.3, 0.33, 0.31)
const LEATHER := Color(0.5, 0.33, 0.24)
const LEATHER_D := Color(0.34, 0.22, 0.17)
const NAVY := Color(0.16, 0.2, 0.42)
const GOLD := Color(0.95, 0.78, 0.3)
const SCALE := Color(0.22, 0.5, 0.56)
const SCALE_D := Color(0.13, 0.32, 0.38)
const SHADOW := Color(0.1, 0.09, 0.13)
const SHADOW_L := Color(0.2, 0.18, 0.26)

static var _cache := {}


static func frames(key: String) -> Dictionary:
	if _cache.has(key):
		return _cache[key]
	var out := {}
	for pose in ["idle_0", "idle_1", "windup", "attack", "hurt", "exposed"]:
		out[pose] = _draw(key, pose).textures()
	_cache[key] = out
	return out


static func _draw(key: String, pose: String) -> Art.Pnt:
	match key:
		"hydro": return _hydro(pose)
		"thermal": return _thermal(pose)
		"wind": return _wind(pose)
		"solar": return _solar(pose)
		"nuclear": return _nuclear(pose)
		"geo": return _geo(pose)
		"tidal": return _tidal(pose)
		"twin_a": return _twin(pose, MobArt.VIOLET)
		"twin_b": return _twin(pose, MobArt.CYAN)
	return _final(pose)


static func _bob(pose: String) -> int:
	match pose:
		"idle_1": return 1
		"windup": return -1
		"exposed": return 4
	return 0


static func _boss_eyes(p: Art.Pnt, xs: Array, y: int, w: int, h: int, col: Color, pose: String) -> void:
	for x in xs:
		if pose == "hurt" or pose == "exposed":
			p.rect(int(x), y + h / 2, w, 1, col, "glow")
		else:
			p.rect(int(x), y, w, h, col, "glow")


# ---------------------------------------------------------------- 수문거인

static func _hydro(pose: String) -> Art.Pnt:
	var p := Art.Pnt.new(48, 48)
	var b := _bob(pose)
	# 다리
	p.rect(14, 38 + b / 2, 7, 10 - b / 2, STONE_D)
	p.rect(27, 38 + b / 2, 7, 10 - b / 2, STONE_D)
	# 몸통 돌덩이
	p.ellipse(24, 26 + b, 15.0, 13.0, STONE)
	for i in 6:
		p.line(12 + i * 5, 16 + b, 10 + i * 5, 36 + b, STONE_D)
	# 가슴의 수문: 철창 너머로 물빛이 새어 나온다 (기절하면 문이 열린다)
	var open := pose == "exposed"
	p.rect(18, 20 + b, 12, 12, Color(0.3, 0.6, 0.85), "glow")
	if not open:
		for x in range(18, 31, 3):
			p.rect(x, 19 + b, 1, 14, MobArt.METAL_D)
		p.rect(17, 19 + b, 14, 1, MobArt.RUST)
		p.rect(17, 32 + b, 14, 1, MobArt.RUST)
	else:
		p.rect(15, 19 + b, 3, 14, MobArt.METAL_D)
		p.rect(30, 19 + b, 3, 14, MobArt.METAL_D)
	# 머리와 이끼
	p.ellipse(24, 11 + b, 7.0, 6.0, STONE)
	p.ellipse(24, 6 + b, 7.5, 2.5, MobArt.MOSS)
	p.ellipse(11, 16 + b, 5.0, 2.5, MobArt.MOSS)
	p.ellipse(37, 16 + b, 5.0, 2.5, MobArt.MOSS)
	_boss_eyes(p, [20, 26], 10 + b, 2, 2, Color(0.55, 0.95, 1.0), pose)
	# 팔: 예고 = 머리 위로, 공격 = 바닥을 내리침
	var ay := 22 + b
	match pose:
		"windup":
			ay = 2
		"attack":
			ay = 34
		"exposed":
			ay = 34
	p.ellipse(6, ay + 4, 5.0, 6.0, STONE)
	p.ellipse(42, ay + 4, 5.0, 6.0, STONE)
	p.ellipse(6, ay + 8, 3.0, 2.0, MobArt.MOSS)
	p.ellipse(42, ay + 8, 3.0, 2.0, MobArt.MOSS)
	# 흘러내리는 물
	for x in [13, 33]:
		p.line(x, 30 + b, x, 37 + b, MobArt.WATER, "fix")
	return p


# ---------------------------------------------------------------- 풀무왕

static func _thermal(pose: String) -> Art.Pnt:
	var p := Art.Pnt.new(48, 48)
	var b := _bob(pose)
	var puff := 2.0 if pose == "windup" else (-1.5 if pose == "attack" else 0.0)
	p.rect(15, 40, 5, 8, MobArt.METAL_D)
	p.rect(28, 40, 5, 8, MobArt.METAL_D)
	# 풀무 몸통 (가죽 주름)
	p.ellipse(24, 28 + b, 16.0 + puff, 13.0 + puff, LEATHER)
	for i in 5:
		p.ellipse_on(24, 20 + b + i * 4, 15.0 + puff, 0.7, LEATHER_D)
	# 화로 배: 빛나는 불 (공격 때 활짝)
	var fh := 8 if pose != "attack" else 11
	p.rect(16, 26 + b, 16, fh, MobArt.LAVA, "glow")
	p.rect(18, 27 + b, 12, fh - 2, Color(1.0, 0.85, 0.4), "glow")
	for x in range(16, 33, 3):
		p.rect(x, 25 + b, 1, fh + 2, MobArt.DARK)
	# 머리와 굴뚝 왕관
	p.ellipse(24, 12 + b, 8.0, 6.0, MobArt.BRICK)
	for i in 3:
		var x := 17 + i * 6
		var h := 7 + (i % 2) * 3
		p.rect(x, 6 + b - h, 4, h, MobArt.BRICK)
		p.rect(x - 1, 5 + b - h, 6, 2, MobArt.METAL_D)
		p.px(x + 1, 3 + b - h, MobArt.EMBER, "glow")
	_boss_eyes(p, [19, 27], 11 + b, 3, 2, MobArt.EMBER, pose)
	# 풀무 손
	var ay := 26 + b if pose != "windup" else 14
	p.rect(2, ay, 7, 9, MobArt.WOOD)
	p.rect(39, ay, 7, 9, MobArt.WOOD)
	p.rect(2, ay + 4, 7, 1, MobArt.METAL)
	p.rect(39, ay + 4, 7, 1, MobArt.METAL)
	if pose == "exposed":
		p.ellipse(24, 12 + b, 3.0, 2.0, Color(0.4, 0.4, 0.4))
	return p


# ---------------------------------------------------------------- 회오리매

static func _wind(pose: String) -> Art.Pnt:
	var p := Art.Pnt.new(60, 40)
	var b := _bob(pose)
	var wy := 4 if pose in ["windup", "idle_0"] else 18
	if pose == "attack":
		wy = 12
	if pose == "exposed":
		wy = 30
	# 날개: 풍차 날개깃 4장씩
	for s: int in [-1, 1]:
		for i in 4:
			var x0: int = 30 + s * 5
			var x1: int = 30 + s * (12 + i * 5)
			var y1: int = wy + i * 2
			p.line(x0, 20 + b, x1, y1, MobArt.WOOD)
			p.ellipse(x1 - s, y1 + 3, 2.5, 4.0, MobArt.CANVAS)
	# 몸통
	p.ellipse(30, 22 + b, 7.0, 9.0, Color(0.8, 0.8, 0.84))
	p.ellipse_on(30, 27 + b, 5.0, 3.0, Color(0.6, 0.6, 0.66))
	# 머리와 부리
	p.ellipse(30, 11 + b, 5.0, 4.5, Color(0.88, 0.88, 0.92))
	p.rect(29, 14 + b, 3, 3, MobArt.HAZ)
	p.px(30, 17 + b, Color(0.8, 0.6, 0.1))
	_boss_eyes(p, [27, 32], 10 + b, 2, 2, Color(0.8, 1.0, 0.7), pose)
	# 꼬리깃과 발톱
	p.line(30, 31 + b, 26, 38, MobArt.CANVAS)
	p.line(30, 31 + b, 34, 38, MobArt.CANVAS)
	p.rect(26, 30 + b, 2, 3, MobArt.HAZ)
	p.rect(32, 30 + b, 2, 3, MobArt.HAZ)
	return p


# ---------------------------------------------------------------- 거울여왕

static func _solar(pose: String) -> Art.Pnt:
	var p := Art.Pnt.new(44, 54)
	var b := _bob(pose)
	# 긴 드레스
	for y in range(22, 54):
		var hw := 6 + (y - 22) / 2
		for x in range(22 - hw, 22 + hw):
			p.px(x, y + (b if y < 40 else 0), NAVY if (x + y) % 7 != 0 else Color(0.22, 0.27, 0.55))
	p.rect(10, 50, 24, 1, GOLD)
	p.rect(16, 22 + b, 12, 2, GOLD)
	# 얼굴 = 둥근 거울 (빛남)
	p.ellipse(22, 14 + b, 7.0, 7.0, GOLD)
	p.ellipse(22, 14 + b, 5.8, 5.8, MobArt.MIRROR, "glow")
	p.line(19, 11 + b, 21, 10 + b, Color(1, 1, 1), "glow")
	if pose == "hurt" or pose == "exposed":
		p.line(18, 12 + b, 26, 17 + b, MobArt.DARK)
		p.line(24, 10 + b, 20, 18 + b, MobArt.DARK)
	# 태양전지 왕관
	for i in 5:
		var x := 12 + i * 4
		var h := 5 + (2 - absi(i - 2)) * 2
		p.rect(x, 6 + b - h, 3, h, Color(0.2, 0.35, 0.75))
		p.px(x + 1, 6 + b - h + 1, Color(0.6, 0.8, 1.0), "glow")
	# 팔과 거울 조각
	var ay := 26 + b
	if pose == "windup":
		ay = 10
	if pose == "attack":
		ay = 22
	for s: int in [-1, 1]:
		var hx: int = 22 + s * 14
		p.line(22 + s * 6, 24 + b, hx, ay, NAVY)
		p.line(hx - 2, ay - 3, hx + 2, ay + 3, MobArt.MIRROR, "glow")
		p.line(hx - 1, ay - 3, hx + 3, ay + 3, MobArt.MIRROR, "glow")
	return p


# ---------------------------------------------------------------- 붕괴노심

static func _nuclear(pose: String) -> Art.Pnt:
	var p := Art.Pnt.new(48, 48)
	var b := _bob(pose)
	var r := 9.0 if pose != "windup" else 11.0
	if pose == "attack":
		r = 12.0
	# 빛나는 노심
	p.ellipse(24, 22 + b, r, r, MobArt.RAD, "glow")
	p.ellipse(24, 22 + b, r * 0.6, r * 0.6, Color(0.85, 1.0, 0.8), "glow")
	_boss_eyes(p, [19, 26], 20 + b, 3, 2, MobArt.DARK, pose)
	# 제어봉 철창 (기절하면 벌어진다)
	var spread := 0 if pose != "exposed" else 6
	for i in 7:
		var x := 9 + i * 5
		var dx := (i - 3) * spread / 3
		p.rect(x + dx, 4 + b + absi(i - 3), 2, 36 - absi(i - 3) * 2, MobArt.METAL)
		p.rect(x + dx, 4 + b + absi(i - 3), 2, 3, MobArt.RAD, "glow")
	p.ellipse(24, 5 + b, 16.0, 2.0, MobArt.METAL_D)
	p.ellipse(24, 40 + b, 16.0, 2.0, MobArt.METAL_D)
	# 아래로 떨어지는 방사능 방울
	for x in [14, 24, 34]:
		p.px(x, 44 + (x % 3), MobArt.RAD, "glow")
	return p


# ---------------------------------------------------------------- 용암거북

static func _geo(pose: String) -> Art.Pnt:
	var p := Art.Pnt.new(60, 44)
	var b := _bob(pose)
	# 다리
	for x in [10, 20, 36, 46]:
		p.rect(x, 34, 5, 9, Color(0.4, 0.34, 0.3))
	# 화산 등껍질
	p.ellipse(30, 24 + b, 24.0, 14.0, MobArt.ROCK)
	for i in 7:
		var x := 12 + i * 6
		p.line(x, 18 + b + (i % 2) * 4, x + 3, 30 + b, MobArt.LAVA, "glow")
	# 분화구: 공격 때 분출
	p.rect(24, 8 + b, 12, 4, Color(0.25, 0.22, 0.22))
	p.rect(26, 9 + b, 8, 2, MobArt.LAVA, "glow")
	if pose == "attack" or pose == "windup":
		for i in 5:
			p.line(30, 8 + b, 30 + (i - 2) * 4, 0 + absi(i - 2) * 2, MobArt.LAVA, "glow")
	# 머리
	var hy := 28 + b if pose != "windup" else 20
	if pose == "exposed":
		hy = 34
	p.ellipse(30, hy + 6, 7.0, 5.0, Color(0.48, 0.4, 0.35))
	_boss_eyes(p, [26, 32], hy + 4, 2, 2, Color(1.0, 0.7, 0.2), pose)
	p.rect(28, hy + 8, 4, 1, MobArt.DARK)
	return p


# ---------------------------------------------------------------- 조수뱀

static func _tidal(pose: String) -> Art.Pnt:
	var p := Art.Pnt.new(48, 56)
	var b := _bob(pose)
	var rear := 0 if pose != "windup" else -6
	var lunge := 6 if pose == "attack" else 0
	if pose == "exposed":
		rear = 14
	# 물 위로 솟은 몸통 고리
	p.ellipse(12, 48, 9.0, 6.0, SCALE)
	p.ellipse(36, 48, 9.0, 6.0, SCALE)
	p.ellipse_on(12, 50, 8.0, 2.0, SCALE_D)
	p.ellipse_on(36, 50, 8.0, 2.0, SCALE_D)
	# 목
	for i in 10:
		var t := i / 9.0
		var x := 24.0 + sin(t * 3.0) * 4.0 + lunge * t
		var y := 46.0 - t * (30.0 + rear * -1.0) + (rear if t > 0.6 else 0)
		p.ellipse(x, y + b, 5.0, 3.5, SCALE)
		p.px(int(x) - 2, int(y) + b, SCALE_D)
	# 머리와 지느러미
	var hx := 24 + lunge
	var hy := 12 + b + rear
	p.ellipse(hx, hy, 8.0, 6.0, SCALE)
	p.ellipse_on(hx, hy + 3, 6.0, 2.0, SCALE_D)
	p.line(hx - 8, hy - 2, hx - 13, hy - 8, Color(0.4, 0.8, 0.85))
	p.line(hx + 8, hy - 2, hx + 13, hy - 8, Color(0.4, 0.8, 0.85))
	# 초롱 (빛나는 유인등)
	p.line(hx, hy - 6, hx + 3, hy - 12, SCALE_D)
	p.ellipse(hx + 4, hy - 13, 2.0, 2.0, Color(0.6, 1.0, 0.95), "glow")
	_boss_eyes(p, [hx - 5, hx + 3], hy - 1, 2, 2, Color(0.8, 1.0, 0.95), pose)
	if pose == "attack":
		p.rect(hx - 4, hy + 4, 8, 2, MobArt.DARK)
	# 물결
	p.rect(0, 52, 48, 2, Color(0.35, 0.65, 0.9), "fix")
	return p


# ---------------------------------------------------------------- 플라즈마쌍성

static func _twin(pose: String, col: Color) -> Art.Pnt:
	var p := Art.Pnt.new(30, 30)
	var r := 8.0 if pose != "windup" else 9.5
	for i in 14:
		var a := TAU * i / 14.0 + (0.2 if pose == "idle_1" else 0.0)
		var rr := r + 3.0 + (i % 2) * 2.0
		p.line(15, 15, int(15 + cos(a) * rr), int(15 + sin(a) * rr), col, "glow")
	p.ellipse(15, 15, r, r, col.lightened(0.35), "glow")
	p.ellipse(15, 15, r * 0.55, r * 0.55, Color(1, 1, 1), "glow")
	_boss_eyes(p, [11, 17], 13, 2, 2, MobArt.DARK, pose)
	return p


# ---------------------------------------------------------------- 여덟빛삼킴이

static func _final(pose: String) -> Art.Pnt:
	var p := Art.Pnt.new(64, 60)
	var b := _bob(pose)
	# 여러 존재가 뭉친 어두운 몸
	p.ellipse(32, 34 + b, 24.0, 20.0, SHADOW)
	p.ellipse(32, 18 + b, 14.0, 11.0, SHADOW)
	# 각 보스의 흔적: 이끼 팔, 풀무, 날개, 거울 왕관, 제어봉, 화산, 꼬리
	p.ellipse(8, 36 + b, 6.0, 9.0, Color(0.22, 0.3, 0.22))
	p.rect(52, 30 + b, 8, 10, Color(0.3, 0.2, 0.16))
	for i in 3:
		p.line(48, 20 + b, 62, 6 + i * 4, Color(0.34, 0.3, 0.26))
	for i in 5:
		p.rect(22 + i * 4, 5 + b - (2 - absi(i - 2)) * 2, 3, 6, Color(0.16, 0.22, 0.4))
	for x in [14, 18, 46, 50]:
		p.rect(x, 12 + b, 2, 10, Color(0.36, 0.38, 0.4))
	p.line(16, 54, 6, 58, Color(0.12, 0.26, 0.3))
	p.ellipse(32, 52, 16.0, 5.0, SHADOW_L)
	# 여덟 빛의 눈 (각 발전소의 색)
	var eyes := [Vector2(22, 16), Vector2(28, 13), Vector2(35, 13), Vector2(41, 16),
		Vector2(20, 26), Vector2(28, 28), Vector2(36, 28), Vector2(44, 26)]
	for i in 8:
		var c: Color = WorldData.PLANTS[i]["color"].lightened(0.3)
		var e: Vector2 = eyes[i]
		if pose == "hurt" or pose == "exposed":
			p.rect(int(e.x) - 1, int(e.y) + b, 3, 1, c, "glow")
		else:
			p.rect(int(e.x) - 1, int(e.y) + b - 1, 3, 3, c, "glow")
	# 입: 예고 때 벌어지고 공격 때 빛을 토한다
	if pose == "windup" or pose == "attack":
		p.ellipse(32, 40 + b, 8.0, 4.0 if pose == "windup" else 6.0, Color(0.95, 0.95, 1.0), "glow")
	else:
		p.rect(24, 40 + b, 16, 1, SHADOW_L)
	return p
