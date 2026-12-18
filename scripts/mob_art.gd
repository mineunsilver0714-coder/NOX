class_name MobArt
## 발전소마다 다른 몹 24종의 픽셀 아트.
## 몸통(BODY 계열 회색)은 등급 색으로 물들고, "fix" 부분(금속·불꽃·이끼 등)은 종 고유의 색을 지킨다.
## 동작: idle 0/1, move 0/1, windup, attack, hurt, extra(종마다 특별한 모습) × 방향 down/side/up

const B := Color(0.86, 0.86, 0.86)
const BS := Color(0.56, 0.56, 0.6)
const BL := Color(1.0, 1.0, 1.0)
const E := Color(0.06, 0.06, 0.08)
const METAL := Color(0.5, 0.52, 0.56)
const METAL_D := Color(0.32, 0.33, 0.37)
const RUST := Color(0.66, 0.4, 0.26)
const MOSS := Color(0.36, 0.62, 0.3)
const WATER := Color(0.55, 0.78, 0.98)
const COAL := Color(0.2, 0.19, 0.19)
const EMBER := Color(1.0, 0.56, 0.18)
const BRICK := Color(0.56, 0.31, 0.24)
const WOOD := Color(0.52, 0.38, 0.25)
const CANVAS := Color(0.9, 0.86, 0.74)
const MIRROR := Color(0.72, 0.9, 1.0)
const PETAL := Color(1.0, 0.82, 0.22)
const STEM := Color(0.34, 0.62, 0.3)
const CRYSTAL := Color(0.62, 0.95, 1.0)
const PINK := Color(1.0, 0.58, 0.86)
const RAD := Color(0.55, 1.0, 0.42)
const HAZ := Color(0.97, 0.82, 0.2)
const DARK := Color(0.12, 0.12, 0.15)
const LAVA := Color(1.0, 0.52, 0.12)
const ROCK := Color(0.32, 0.29, 0.3)
const OBSID := Color(0.2, 0.17, 0.26)
const SHELL := Color(0.84, 0.82, 0.76)
const CYAN := Color(0.4, 0.95, 1.0)
const COPPER := Color(0.88, 0.52, 0.28)
const VIOLET := Color(0.78, 0.48, 1.0)

const SPECIES := ["moss_drop", "sluice_crab", "turbine_turtle", "soot", "coal_goblin", "bellows",
	"dandelion", "vane_bird", "windmill_knight", "mirror_beetle", "sunflower", "prism",
	"decay_tick", "hazmat", "control_rod", "fire_snail", "ash_bat", "obsidian",
	"barnacle", "jellyfish", "anchor_crab", "flare", "coil_worm", "tokamak"]

static var _cache := {}


static func frames(species: String) -> Dictionary:
	if _cache.has(species):
		return _cache[species]
	var out := {}
	for d in Art.DIRS:
		for pose in ["idle", "move"]:
			for f in 2:
				out["%s_%s_%d" % [d, pose, f]] = _draw(species, d, pose, f).textures()
		for pose in ["windup", "attack", "hurt", "extra"]:
			out["%s_%s_0" % [d, pose]] = _draw(species, d, pose, 0).textures()
	_cache[species] = out
	return out


static func _draw(sp: String, dir: String, pose: String, f: int) -> Art.Pnt:
	match sp:
		"moss_drop": return _moss_drop(dir, pose, f)
		"sluice_crab": return _crab(dir, pose, f, false)
		"turbine_turtle": return _turtle(dir, pose, f)
		"soot": return _soot(dir, pose, f)
		"coal_goblin": return _goblin(dir, pose, f)
		"bellows": return _bellows(dir, pose, f)
		"dandelion": return _dandelion(dir, pose, f)
		"vane_bird": return _bird(dir, pose, f, false)
		"windmill_knight": return _knight(dir, pose, f)
		"mirror_beetle": return _beetle(dir, pose, f)
		"sunflower": return _sunflower(dir, pose, f)
		"prism": return _prism(dir, pose, f)
		"decay_tick": return _tick(dir, pose, f)
		"hazmat": return _hazmat(dir, pose, f)
		"control_rod": return _rod_giant(dir, pose, f)
		"fire_snail": return _snail(dir, pose, f)
		"ash_bat": return _bird(dir, pose, f, true)
		"obsidian": return _obsidian(dir, pose, f)
		"barnacle": return _barnacle(dir, pose, f)
		"jellyfish": return _jelly(dir, pose, f)
		"anchor_crab": return _crab(dir, pose, f, true)
		"flare": return _flare(dir, pose, f)
		"coil_worm": return _worm(dir, pose, f)
	return _tokamak(dir, pose, f)


# ---------------------------------------------------------------- 공용 부품

static func _bob(pose: String, f: int) -> int:
	if pose == "idle" and f == 1:
		return 1
	if pose == "move" and f == 1:
		return -1
	if pose == "windup":
		return 1
	return 0


## 눈: 앞은 두 개, 옆은 앞쪽으로 몰리고, 뒤는 없음. 맞으면 감고, 예고 때는 화난 눈.
static func _eyes(p: Art.Pnt, dir: String, cx: float, ey: int, gap: int, size: int, pose: String) -> void:
	if dir == "up":
		return
	var c := int(cx)
	var xs := [c - gap - size, c + gap] if dir == "down" else [c + 1, c + 2 + size]
	for i in xs.size():
		var x: int = xs[i]
		var w := size if (dir == "down" or i == 0) else maxi(1, size - 1)
		if pose == "hurt":
			p.rect(x, ey + size / 2, w, 1, E, "eyes")
		elif pose == "windup":
			p.rect(x, ey, w, maxi(1, size - 1), E, "eyes")
			var inner: int = x + w - 1 if (i == 0 and dir == "down") else x
			p.px(inner, ey + size - 1, E, "eyes")
		else:
			p.rect(x, ey, w, size, E, "eyes")


static func _legs(p: Art.Pnt, xs: Array, y: int, h: int, pose: String, f: int, c: Color, mask := "") -> void:
	for i in xs.size():
		var lift := 0
		if pose == "move":
			lift = 1 if (i + f) % 2 == 0 else 0
		p.rect(int(xs[i]), y - lift, 2, h, c, mask)


# ---------------------------------------------------------------- 수력: 이끼방울 / 수문집게 / 터빈거북

static func _moss_drop(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(20, 20)
	var cx := 10.0
	var cy := 13.0
	var rx := 6.5
	var ry := 5.5
	match pose:
		"idle":
			if f == 1:
				rx = 7.0
				ry = 5.0
				cy = 13.5
		"move":
			rx = 5.8 if f == 0 else 7.4
			ry = 6.6 if f == 0 else 4.6
			cy = 11.5 if f == 0 else 14.0
		"windup":
			rx = 8.0
			ry = 4.2
			cy = 14.5
		"attack":
			rx = 5.5 if dir != "side" else 8.4
			ry = 7.0 if dir != "side" else 5.0
			cy = 11.0 if dir != "side" else 13.0
			cx = 10.0 if dir != "side" else 11.0
		"hurt":
			rx = 7.6
			ry = 4.4
			cy = 14.2
	# 물방울: 위가 뾰족한 몸
	p.ellipse(cx, cy, rx, ry, B)
	p.line(int(cx), int(cy - ry - 2), int(cx - 2), int(cy - ry + 1), B)
	p.line(int(cx), int(cy - ry - 2), int(cx + 2), int(cy - ry + 1), B)
	p.rect(int(cx) - 1, int(cy - ry) - 1, 2, 2, B)
	p.ellipse_on(cx, cy + ry * 0.6, rx * 0.85, ry * 0.35, BS)
	p.ellipse_on(cx - rx * 0.4, cy - ry * 0.35, 1.4, 1.0, BL)
	# 이끼
	p.rect(int(cx) - 3, int(cy - ry) + 1, 3, 1, MOSS, "fix")
	p.px(int(cx) - 2, int(cy - ry), MOSS, "fix")
	p.rect(int(cx) + 1, int(cy - ry) + 2, 2, 1, MOSS, "fix")
	if pose == "extra":
		p.ellipse(cx, cy + 2, 8.0, 2.5, WATER, "fix")
	_eyes(p, dir, cx, int(cy) - 1, 1, 2, pose)
	return p


static func _crab(dir: String, pose: String, f: int, anchor: bool) -> Art.Pnt:
	var p := Art.Pnt.new(30, 24)
	var cx := 15.0
	var bob := _bob(pose, f)
	var claw := RUST if not anchor else METAL
	# 다리
	var lx := [7, 10, 18, 21] if dir != "side" else [9, 12, 16, 19]
	_legs(p, lx, 18 + bob, 4, pose, f, BS)
	# 몸통
	p.ellipse(cx, 14.0 + bob, 9.0 if dir != "side" else 7.5, 5.0, B)
	p.ellipse_on(cx, 17.5 + bob, 7.5, 1.8, BS)
	p.ellipse_on(cx - 3, 11.5 + bob, 2.0, 1.0, BL)
	# 집게: 대기 = 몸 옆, 예고 = 치켜든 채 벌림, 공격 = 앞으로 집음
	var ly := 10 + bob
	match pose:
		"windup":
			ly = 4
		"attack":
			ly = 14
	var lcx := 3 if dir != "side" else 22
	var rcx := 24 if dir != "side" else 25
	if dir == "side":
		lcx = 21
		rcx = 25
	if pose == "attack" and dir == "down":
		lcx = 8
		rcx = 19
	for x in [lcx, rcx]:
		p.ellipse(x + 1.5, ly + 2.5, 3.0, 2.6, claw, "fix")
		if pose == "windup":
			p.rect(x, ly, 4, 1, Color(0, 0, 0, 0))
			p.px(x + 1, ly + 1, E)
		else:
			p.px(x + 2, ly + 2, E)
	if anchor:
		# 닻: 오른쪽 집게에 쇠닻
		var ax := rcx + 1
		var ay := ly - 6 if pose != "attack" else ly + 2
		p.rect(ax, ay, 1, 8, METAL_D, "fix")
		p.rect(ax - 2, ay + 1, 5, 1, METAL_D, "fix")
		p.line(ax - 3, ay + 6, ax, ay + 8, METAL_D, "fix")
		p.line(ax + 3, ay + 6, ax, ay + 8, METAL_D, "fix")
		p.px(ax, ay - 1, METAL, "fix")
	# 눈자루
	if dir != "up":
		var ex := [12, 17] if dir == "down" else [17, 20]
		for x in ex:
			p.rect(x, 7 + bob, 1, 3, B)
			if pose == "hurt":
				p.rect(x - 1, 6 + bob, 2, 1, E, "eyes")
			else:
				p.rect(x - 1 if x == ex[0] else x, 5 + bob, 2, 2, E, "eyes")
	if pose == "extra":
		p.rect(9, 9 + bob, 12, 2, WATER, "fix")  # 물거품
	return p


static func _turtle(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(32, 26)
	var bob := _bob(pose, f)
	var hide := pose == "extra"
	# 다리
	if not hide:
		_legs(p, [7, 11, 19, 23], 20 + bob, 4, pose, f, BS)
	# 머리 (앞모습은 등껍질 앞에 다시 그린다)
	if not hide and dir == "side":
		var hx := 25.0
		var hy := 16.0 + bob
		if pose == "attack":
			hy += 3.0 if dir == "down" else 0.0
			hx += 3.0 if dir == "side" else 0.0
		if pose == "windup":
			hy -= 2.0
		p.ellipse(hx, hy, 3.6, 3.0, B)
		_eyes(p, dir, hx, int(hy) - 1, 1, 1, pose)
		if pose == "attack":
			p.rect(int(hx) - 1, int(hy) + 1, 3, 1, E)
	# 등껍질 + 터빈
	var sy := 12.0 + bob + (3.0 if hide else 0.0)
	p.ellipse(16, sy, 11.0, 7.5, METAL_D, "fix")
	p.ellipse(16, sy, 9.5, 6.2, METAL, "fix")
	p.ellipse(16, sy - 1, 5.0, 4.0, METAL_D, "fix")
	# 날개 무늬가 프레임마다 돈다
	var spin := (f + (1 if pose == "move" else 0)) % 2
	if spin == 0:
		p.line(12, int(sy) - 1, 20, int(sy) - 1, CANVAS, "fix")
		p.line(16, int(sy) - 4, 16, int(sy) + 2, CANVAS, "fix")
	else:
		p.line(13, int(sy) - 4, 19, int(sy) + 2, CANVAS, "fix")
		p.line(13, int(sy) + 2, 19, int(sy) - 4, CANVAS, "fix")
	p.rect(15, int(sy) - 2, 2, 2, RUST, "fix")
	p.ellipse_on(16, sy + 5, 9.0, 1.5, B)
	if hide:
		p.rect(8, int(sy) + 5, 16, 2, BS)
	elif dir == "down":
		var hy := 19.0 + bob + (2.0 if pose == "attack" else 0.0) - (2.0 if pose == "windup" else 0.0)
		p.ellipse(16, hy, 3.6, 2.8, B)
		_eyes(p, dir, 16.0, int(hy) - 1, 1, 1, pose)
		if pose == "attack":
			p.rect(15, int(hy) + 1, 3, 1, E)
	return p


# ---------------------------------------------------------------- 화력: 그을음 / 탄광도깨비 / 풀무장이

static func _soot(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(20, 20)
	var cx := 10.0
	var cy := 12.0 + (1.0 if pose == "idle" and f == 1 else 0.0)
	var r := 6.0
	if pose == "windup":
		r = 7.0
	if pose == "attack":
		cy -= 2.0
	if pose == "move":
		cy -= 1.0 * f
	p.ellipse(cx, cy, r, r * 0.9, BS)
	# 보풀 같은 가장자리
	var seed := 7 + f * 3 + (5 if pose == "windup" else 0)
	for i in 14:
		var a := TAU * i / 14.0 + seed * 0.3
		var rr := r + (1.5 if (i + seed) % 3 == 0 else 0.6)
		p.px(int(cx + cos(a) * rr), int(cy + sin(a) * rr * 0.9), BS)
	p.ellipse_on(cx - 2, cy - 2, 2.0, 1.4, B)
	# 불씨 눈 (빛남)
	if dir != "up":
		var ex := [int(cx) - 3, int(cx) + 1] if dir == "down" else [int(cx) + 1, int(cx) + 4]
		for x in ex:
			if pose == "hurt":
				p.rect(x, int(cy), 2, 1, EMBER, "glow")
			else:
				p.rect(x, int(cy) - 1, 2, 2, EMBER, "glow")
	if pose == "windup" or pose == "extra":
		p.px(int(cx) - 5, int(cy) - 6, EMBER, "glow")
		p.px(int(cx) + 5, int(cy) - 5, EMBER, "glow")
		p.px(int(cx), int(cy) - 8, EMBER, "glow")
	return p


static func _goblin(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(24, 26)
	var bob := _bob(pose, f)
	var cx := 12.0
	_legs(p, [9, 13], 21 + bob, 4, pose, f, BS)
	p.ellipse(cx, 17.0 + bob, 4.6, 4.6, B)
	p.ellipse_on(cx, 19.5 + bob, 3.6, 1.4, BS)
	var hx := cx + (1.0 if dir == "side" else 0.0)
	p.ellipse(hx, 10.0 + bob, 4.8, 4.2, B)
	# 귀
	p.line(int(hx) - 5, 9 + bob, int(hx) - 7, 7 + bob, B)
	p.line(int(hx) + 4, 9 + bob, int(hx) + 6, 7 + bob, B)
	# 광부 모자 (꺼진 전등)
	p.ellipse(hx, 6.5 + bob, 5.2, 2.6, HAZ, "fix")
	p.rect(int(hx) - 6, 7 + bob, 12, 1, Color(0.8, 0.65, 0.15), "fix")
	if dir != "up":
		p.rect(int(hx) - 1 + (2 if dir == "side" else 0), 5 + bob, 2, 2, METAL_D, "fix")
	_eyes(p, dir, hx, 10 + bob, 1, 2, pose)
	# 곡괭이: 대기 = 어깨에, 예고 = 높이 들고, 공격 = 내리침 / 던지는 석탄
	match pose:
		"windup":
			p.line(17, 2, 17, 12, WOOD, "fix")
			p.line(14, 2, 20, 1, METAL, "fix")
			p.ellipse(5, 12 + bob, 2.0, 2.0, COAL, "fix")
		"attack":
			if dir == "side":
				p.line(16, 16, 23, 13, WOOD, "fix")
				p.line(22, 10, 23, 16, METAL, "fix")
			else:
				p.line(12, 15, 12, 24, WOOD, "fix")
				p.line(9, 24, 15, 24, METAL, "fix")
		_:
			p.line(16, 8 + bob, 19, 18 + bob, WOOD, "fix")
			p.line(15, 8 + bob, 20, 6 + bob, METAL, "fix")
	return p


static func _bellows(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(32, 32)
	var bob := _bob(pose, f)
	var cx := 16.0
	_legs(p, [10, 19], 26 + bob, 5, pose, f, BS)
	# 벽돌 몸통
	var puff := 1.2 if pose == "windup" else 0.0
	p.ellipse(cx, 18.0 + bob, 10.0 + puff, 8.5 + puff, B)
	for y in range(12, 26, 3):
		var off := 0 if (y / 3) % 2 == 0 else 2
		for x in range(int(cx) - 8 + off, int(cx) + 8, 4):
			p.ellipse_on(x, y + bob, 0.6, 0.5, BS)
	# 용광로 입 (빛남)
	if dir != "up":
		var mx := int(cx) - 3 + (3 if dir == "side" else 0)
		var mh := 4 if pose != "attack" else 6
		p.rect(mx, 16 + bob, 6, mh, LAVA, "glow")
		p.rect(mx + 1, 17 + bob, 4, mh - 2, Color(1.0, 0.85, 0.4), "glow")
		p.rect(mx, 15 + bob, 6, 1, METAL_D, "fix")
	# 굴뚝 머리
	p.rect(int(cx) - 3, 3 + bob, 6, 8, BRICK, "fix")
	p.rect(int(cx) - 4, 2 + bob, 8, 2, METAL_D, "fix")
	_eyes(p, dir, cx, 6 + bob, 0, 1, pose)
	# 풀무 팔
	var ay := 14 + bob
	if pose == "windup":
		ay = 10
	p.rect(3, ay, 4, 6, WOOD, "fix")
	p.rect(25, ay, 4, 6, WOOD, "fix")
	p.line(3, ay + 2, 6, ay + 2, METAL, "fix")
	p.line(25, ay + 2, 28, ay + 2, METAL, "fix")
	if pose == "extra":
		p.ellipse(cx, 6, 3.0, 2.0, Color(0.5, 0.5, 0.5), "fix")
	return p


# ---------------------------------------------------------------- 풍력: 민들레령 / 날개깃 / 풍차기사

static func _dandelion(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(22, 24)
	var cx := 11.0
	var cy := 9.0 + (1.0 if f == 1 else 0.0)
	var r := 7.0 if pose != "windup" else 8.0
	if pose == "attack":
		cy += 3.0
	# 솜털 공: 바깥으로 뻗은 털
	for i in 18:
		var a := TAU * i / 18.0 + f * 0.17
		p.line(int(cx), int(cy), int(cx + cos(a) * r), int(cy + sin(a) * r), B)
	p.ellipse(cx, cy, 4.0, 4.0, B)
	p.ellipse_on(cx - 1, cy - 1, 1.8, 1.5, BL)
	# 씨앗 줄기
	var sway := 1 if f == 1 else 0
	p.line(int(cx), int(cy) + 4, int(cx) + sway, 21, STEM, "fix")
	p.px(int(cx) + sway - 1, 21, STEM, "fix")
	p.px(int(cx) + sway + 1, 21, STEM, "fix")
	_eyes(p, dir, cx, int(cy) - 1, 1, 1, pose)
	if pose == "hurt" or pose == "extra":
		for i in 5:
			p.px(int(cx) + i * 2 - 4, int(cy) - r - 1 - (i % 2), B)
	return p


static func _bird(dir: String, pose: String, f: int, bat: bool) -> Art.Pnt:
	var p := Art.Pnt.new(30, 22)
	var cx := 15.0
	var cy := 11.0
	var wing_up := (f == 0) if pose in ["idle", "move"] else pose == "windup"
	if pose == "attack":
		wing_up = false
	var wing := (WOOD if not bat else BS)
	var wmask := ("fix" if not bat else "")
	# 날개
	for s: int in [-1, 1]:
		var x0: int = int(cx) + s * 3
		var x1: int = int(cx) + s * 13
		var y1: int = 3 if wing_up else 15
		if pose == "attack":
			y1 = 8
		p.line(x0, int(cy), x1, y1, wing, wmask)
		p.line(x0, int(cy) + 1, x1, y1 + 1, wing, wmask)
		if not bat:
			# 바람개비 날개깃 (천)
			var mx: int = (x0 + x1) / 2
			var my: int = (int(cy) + y1) / 2
			p.ellipse(mx, my, 3.5, 2.0, CANVAS, "fix")
		else:
			p.line(x1, y1, x0, int(cy) + 4, BS)
			p.line((x0 + x1) / 2, (int(cy) + y1) / 2, x0, int(cy) + 4, BS)
			p.px((x0 + x1) / 2, (int(cy) + y1) / 2 + 1, EMBER, "glow")
	# 몸통
	p.ellipse(cx, cy + 1, 4.5, 4.0, B)
	p.ellipse_on(cx, cy + 3, 3.5, 1.4, BS)
	if not bat:
		# 부리와 꼬리깃
		if dir == "down":
			p.rect(int(cx) - 1, int(cy) + 2, 2, 2, HAZ, "fix")
		elif dir == "side":
			p.rect(int(cx) + 4, int(cy), 3, 2, HAZ, "fix")
		p.line(int(cx), int(cy) + 5, int(cx), int(cy) + 9, CANVAS, "fix")
	else:
		p.px(int(cx) - 3, int(cy) - 3, B)
		p.px(int(cx) + 2, int(cy) - 3, B)
	_eyes(p, dir, cx, int(cy) - 1, 1, 1, pose)
	return p


static func _knight(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(32, 34)
	var bob := _bob(pose, f)
	var cx := 16.0
	# 등의 풍차 날개 (프레임마다 회전)
	var hub := Vector2(16, 12 + bob)
	var ang := (f * 0.4) + (0.8 if pose in ["windup", "attack"] else 0.0)
	for i in 4:
		var a := ang + TAU * i / 4.0
		var tip := hub + Vector2(cos(a), sin(a)) * 13.0
		p.line(int(hub.x), int(hub.y), int(tip.x), int(tip.y), WOOD, "fix")
		var mid := hub + Vector2(cos(a + 0.12), sin(a + 0.12)) * 9.0
		p.ellipse(mid.x, mid.y, 2.2, 2.2, CANVAS, "fix")
	_legs(p, [12, 18], 27 + bob, 6, pose, f, BS)
	p.ellipse(cx, 21.0 + bob, 6.0, 7.0, B)
	p.ellipse_on(cx, 25.0 + bob, 5.0, 2.0, BS)
	# 투구
	p.ellipse(cx + (1.0 if dir == "side" else 0.0), 12.0 + bob, 4.6, 4.4, B)
	p.rect(int(cx) - 4, 11 + bob, 9, 1, METAL_D, "fix")
	if dir != "up":
		p.rect(int(cx) - 2 + (2 if dir == "side" else 0), 12 + bob, 5, 1, E, "eyes")
	# 창
	match pose:
		"attack":
			p.line(4, 24, 30, 24, METAL, "fix")
			p.line(2, 23, 4, 24, METAL_D, "fix")
		"windup":
			p.line(24, 6, 26, 28, METAL, "fix")
		_:
			p.line(24, 10 + bob, 24, 32 + bob, METAL, "fix")
			p.px(24, 9 + bob, BL, "fix")
	return p


# ---------------------------------------------------------------- 태양광: 반짝벌레 / 해바라기포탑 / 프리즘

static func _beetle(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(24, 18)
	var bob := _bob(pose, f)
	var cx := 12.0
	_legs(p, [6, 10, 13, 17], 13 + bob, 3, pose, f, BS)
	p.ellipse(cx, 10.0 + bob, 8.0, 5.0, B)
	# 거울 등딱지: 갈라지면(extra) 금이 간다
	p.ellipse(cx, 9.0 + bob, 7.0, 4.0, MIRROR, "fix")
	p.line(int(cx), 5 + bob, int(cx), 13 + bob, Color(0.5, 0.65, 0.8), "fix")
	p.line(int(cx) - 4, 7 + bob, int(cx) - 2, 6 + bob, BL, "fix")
	if pose == "extra":
		p.line(int(cx) - 5, 8 + bob, int(cx) + 4, 12 + bob, E, "fix")
		p.line(int(cx) + 3, 6 + bob, int(cx) - 1, 11 + bob, E, "fix")
	# 머리
	if dir != "up":
		var hx := cx if dir == "down" else cx + 8.0
		var hy := 14.0 + bob if dir == "down" else 10.0 + bob
		p.ellipse(hx, hy, 3.0, 2.2, BS)
		_eyes(p, dir, hx, int(hy) - 1, 1, 1, pose)
		p.line(int(hx) - 2, int(hy) - 2, int(hx) - 4, int(hy) - 4, BS)
		p.line(int(hx) + 2, int(hy) - 2, int(hx) + 4, int(hy) - 4, BS)
	if pose == "windup":
		p.ellipse_on(cx, 9.0, 6.0, 3.0, BL)
	return p


static func _sunflower(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(26, 32)
	var cx := 13.0
	var sway := 1 if (f == 1 and pose == "idle") else 0
	# 줄기와 잎
	p.rect(12, 16, 2, 15, STEM, "fix")
	p.ellipse(9, 23, 3.0, 1.4, STEM, "fix")
	p.ellipse(17, 20, 3.0, 1.4, STEM, "fix")
	p.rect(8, 29, 10, 3, BS)
	# 꽃잎
	var spread := 9.0 if pose == "windup" or pose == "attack" else 7.5
	var fy := 10.0
	for i in 12:
		var a := TAU * i / 12.0 + sway * 0.1
		p.ellipse(cx + cos(a) * spread, fy + sin(a) * spread, 2.2, 2.2, PETAL, "fix")
	# 얼굴 원반 (등급 색)
	p.ellipse(cx, fy, 5.5, 5.5, B)
	p.ellipse_on(cx, fy + 2, 4.5, 2.0, BS)
	if dir != "up":
		var off := 2.0 if dir == "side" else 0.0
		if pose == "windup" or pose == "attack":
			p.ellipse(cx + off, fy, 2.6, 2.6, Color(1.0, 0.95, 0.6), "glow")
		_eyes(p, dir, cx + off, int(fy) - 2, 1, 1, pose)
	return p


static func _prism(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(30, 34)
	var bob := _bob(pose, f)
	var cx := 15.0
	_legs(p, [10, 18], 28 + bob, 5, pose, f, BS)
	# 수정 몸통 (각진)
	for y in range(8, 28):
		var hw := 9 - absi(y - 17) / 2
		for x in range(int(cx) - hw, int(cx) + hw + 1):
			var c := B if (x + y) % 5 != 0 else BS
			if x < cx - hw + 2:
				c = BS
			p.px(x, y + bob, c)
	p.line(int(cx) - 5, 11 + bob, int(cx), 9 + bob, BL)
	# 어깨의 프리즘 조각
	var sy := 6 + bob if pose != "windup" else 2
	for side: int in [-1, 1]:
		var x: int = int(cx) + side * 10
		p.line(x, sy, x - side * 2, sy + 6, CRYSTAL, "fix")
		p.line(x + side, sy + 1, x - side, sy + 6, PINK, "fix")
		p.line(x, sy, x + side * 2, sy + 5, CRYSTAL, "fix")
	_eyes(p, dir, cx, 14 + bob, 1, 2, pose)
	if pose == "attack":
		p.ellipse(cx, 18, 3.0, 3.0, Color(1, 1, 1), "glow")
	return p


# ---------------------------------------------------------------- 원자력: 붕괴진드기 / 방호복 / 제어봉거인

static func _tick(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(20, 18)
	var bob := _bob(pose, f)
	var cx := 10.0
	_legs(p, [4, 7, 11, 14], 13 + bob, 3, pose, f, BS)
	p.ellipse(cx, 10.0 + bob, 7.0, 5.0, B)
	p.ellipse_on(cx, 13.0 + bob, 6.0, 1.6, BS)
	# 빛나는 핵: 터지기 직전(extra)엔 크게 부풀어 오른다
	var cr := 2.6 if pose != "extra" else 4.2
	p.ellipse(cx, 9.0 + bob, cr, cr * 0.9, RAD, "glow")
	p.px(int(cx) - 1, 8 + bob, BL, "glow")
	_eyes(p, dir, cx, 12 + bob, 3, 1, pose)
	return p


static func _hazmat(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(24, 30)
	var cx := 12.0
	var fl := 1 if f == 1 else 0
	# 떠다니는 방호복: 아래가 흐릿하게 흩어진다
	p.ellipse(cx, 18.0 - fl, 7.0, 7.5, B)
	for i in 5:
		p.rect(int(cx) - 6 + i * 3, 24 - fl + (i % 2), 2, 3 + (i + f) % 2, B)
	p.ellipse_on(cx, 22.0 - fl, 6.0, 1.5, BS)
	# 경고 줄무늬
	for x in range(int(cx) - 6, int(cx) + 7, 2):
		p.px(x, 19 - fl, HAZ, "fix")
		p.px(x + 1, 19 - fl, DARK, "fix")
	# 두건과 보안경
	p.ellipse(cx, 9.0 - fl, 5.5, 5.0, B)
	if dir != "up":
		var vx := int(cx) - 4 + (2 if dir == "side" else 0)
		p.rect(vx, 7 - fl, 8 if dir == "down" else 6, 4, DARK, "fix")
		if pose == "hurt":
			p.rect(vx + 1, 9 - fl, 6, 1, RAD, "glow")
		else:
			p.rect(vx + 1, 8 - fl, 2, 2, RAD, "glow")
			p.rect(vx + 5 - (2 if dir == "side" else 0), 8 - fl, 2, 2, RAD, "glow")
	# 장갑
	var gy := 16 - fl if pose != "windup" else 6
	p.ellipse(4, gy, 2.0, 2.0, HAZ, "fix")
	p.ellipse(20, gy, 2.0, 2.0, HAZ, "fix")
	if pose == "attack":
		p.ellipse(cx, 22, 3.0, 2.0, HAZ, "fix")
	return p


static func _rod_giant(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(32, 36)
	var bob := _bob(pose, f)
	var cx := 16.0
	# 등에 꽂힌 제어봉 (끝이 초록으로 빛남)
	for i in 3:
		var x := 9 + i * 6
		var top := 2 + (i % 2) * 2 + bob
		p.rect(x, top, 2, 10, METAL, "fix")
		p.rect(x, top, 2, 2, RAD, "glow")
	_legs(p, [10, 20], 29 + bob, 6, pose, f, BS)
	p.ellipse(cx, 21.0 + bob, 10.0, 9.0, B)
	p.ellipse_on(cx, 27.0 + bob, 8.0, 2.4, BS)
	p.ellipse(cx + (1.5 if dir == "side" else 0.0), 12.0 + bob, 4.0, 3.5, B)
	_eyes(p, dir, cx + (1.5 if dir == "side" else 0.0), 11 + bob, 1, 1, pose)
	# 팔: 예고 = 두 팔을 들어 올림, 공격 = 땅을 내리침
	var ay := 17 + bob
	match pose:
		"windup":
			ay = 4
		"attack":
			ay = 27
	p.rect(3, ay, 4, 8, B)
	p.rect(25, ay, 4, 8, B)
	p.rect(3, ay + 7, 4, 2, METAL_D, "fix")
	p.rect(25, ay + 7, 4, 2, METAL_D, "fix")
	return p


# ---------------------------------------------------------------- 지열: 불달팽이 / 재박쥐 / 흑요석

static func _snail(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(26, 20)
	var stretch := 1 if (pose == "move" and f == 0) else 0
	# 몸 (등급 색)
	p.ellipse(13 + stretch, 16, 10.0 + stretch, 3.0, B)
	p.ellipse_on(13, 18, 9.0, 1.0, BS)
	# 머리와 더듬이
	var hx := 21 if dir != "up" else 13
	if dir == "down":
		hx = 13
	p.ellipse(hx, 13, 2.6, 2.8, B)
	p.line(hx - 1, 11, hx - 2, 7 - (1 if pose == "windup" else 0), B)
	p.line(hx + 1, 11, hx + 2, 7 - (1 if pose == "windup" else 0), B)
	if dir != "up":
		p.px(hx - 2, 6, E, "eyes")
		p.px(hx + 2, 6, E, "eyes")
	# 용암 껍데기
	var sx := 10.0 if dir == "side" else 13.0
	p.ellipse(sx, 10, 6.5, 6.0, ROCK, "fix")
	p.line(int(sx) - 3, 7, int(sx) + 2, 12, LAVA, "glow")
	p.line(int(sx) + 3, 6, int(sx), 10, LAVA, "glow")
	if pose == "windup" or pose == "attack":
		p.ellipse(sx, 9, 2.0, 2.0, Color(1, 0.85, 0.4), "glow")
	return p


static func _obsidian(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(28, 24)
	var bob := _bob(pose, f)
	if pose == "extra" or pose == "attack":
		# 몸을 만 공 (구르기)
		var rot := f
		p.ellipse(14, 13, 9.0, 9.0, OBSID, "fix")
		for i in 4:
			var a := TAU * i / 4.0 + rot * 0.8 + (0.4 if pose == "attack" else 0.0)
			p.line(14, 13, int(14 + cos(a) * 8), int(13 + sin(a) * 8), Color(0.45, 0.4, 0.55), "fix")
		p.ellipse_on(11, 9, 2.5, 1.5, Color(0.7, 0.65, 0.85))
		return p
	_legs(p, [7, 11, 16, 20], 18 + bob, 4, pose, f, BS)
	p.ellipse(14, 14.0 + bob, 10.0, 6.0, B)
	# 흑요석 판갑
	for i in 4:
		p.ellipse(7 + i * 5, 11.0 + bob, 3.0, 4.0, OBSID, "fix")
		p.px(6 + i * 5, 9 + bob, Color(0.6, 0.55, 0.75), "fix")
	if dir != "up":
		var hx := 14.0 if dir == "down" else 24.0
		p.ellipse(hx, 16.0 + bob, 3.0, 2.6, B)
		_eyes(p, dir, hx, 15 + bob, 1, 1, pose)
	if pose == "windup":
		p.ellipse(14, 14, 11.0, 7.0, OBSID, "fix")
	return p


# ---------------------------------------------------------------- 조력: 따개비 / 전기해파리 / 닻집게(위 _crab)

static func _barnacle(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(22, 22)
	# 원뿔 껍데기
	for y in range(8, 21):
		var hw := 3 + (y - 8) / 2
		for x in range(11 - hw, 11 + hw):
			p.px(x, y, SHELL if (x + y) % 4 != 0 else Color(0.68, 0.66, 0.6), "fix")
	p.rect(8, 8, 6, 2, Color(0.6, 0.58, 0.54), "fix")
	if pose == "extra":
		return p  # 숨음: 껍데기만
	# 열려 있으면 깃털 같은 촉수가 나온다 (등급 색)
	var reach := 5 if pose != "attack" else 8
	if pose == "windup":
		reach = 3
	for i in 5:
		var a := -PI / 2 + (i - 2) * 0.35 + (0.05 if f == 1 else 0.0)
		p.line(11, 8, int(11 + cos(a) * reach), int(8 + sin(a) * reach), B)
		p.px(int(11 + cos(a) * reach), int(8 + sin(a) * reach), BL)
	if dir != "up":
		p.rect(9, 10, 1, 1, E, "eyes")
		p.rect(12, 10, 1, 1, E, "eyes")
	return p


static func _jelly(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(24, 30)
	var cx := 12.0
	var pulse := 1.0 if f == 1 else 0.0
	if pose == "windup":
		pulse = 1.8
	# 촉수 (전기 빛)
	for i in 5:
		var x := int(cx) - 6 + i * 3
		var len := 12 + (i + f) % 3
		for y in range(13, 13 + len):
			var wob := int(sin((y + f * 2 + i) * 0.8) * 1.0)
			p.px(x + wob, y, CYAN, "glow" if (y + i) % 3 == 0 else "fix")
	# 갓
	p.ellipse(cx, 9.0, 8.0 + pulse, 6.5 - pulse * 0.5, B)
	p.ellipse_on(cx, 12.5, 7.5, 1.5, BS)
	p.ellipse_on(cx - 3, 6, 2.0, 1.4, BL)
	_eyes(p, dir, cx, 9, 1, 1, pose)
	if pose == "attack":
		p.ellipse(cx, 9, 10.0, 8.0, CYAN, "glow")
		p.ellipse(cx, 9, 7.0, 5.5, B)
	return p


# ---------------------------------------------------------------- 핵융합: 불꽃알 / 코일벌레 / 토카막

static func _flare(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(20, 20)
	var cx := 10.0
	var cy := 10.0
	# 코로나 (깜빡이는 보라 불꽃)
	for i in 10:
		var a := TAU * i / 10.0 + f * 0.3
		var r := 7.0 + ((i + f) % 2) * 1.5 + (1.0 if pose == "windup" else 0.0)
		p.line(int(cx), int(cy), int(cx + cos(a) * r), int(cy + sin(a) * r), VIOLET, "glow")
	p.ellipse(cx, cy, 4.5, 4.5, B)
	p.ellipse_on(cx - 1.5, cy - 1.5, 1.5, 1.2, BL)
	# 꼬리 (움직일 때)
	if pose == "move" or pose == "attack":
		p.line(int(cx) - 5, int(cy) + 1, int(cx) - 9, int(cy) + 2, VIOLET, "glow")
	_eyes(p, dir, cx, int(cy) - 1, 1, 1, pose)
	return p


static func _worm(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(30, 20)
	var raise := 4 if pose == "windup" else 0
	# 구리 코일 마디
	for i in 5:
		var x := 4 + i * 4
		var y := 14 + int(sin(i * 1.2 + f * 1.5) * 1.5)
		p.ellipse(x, y, 2.8, 2.8, COPPER, "fix")
		p.line(x - 2, y - 1, x + 2, y + 1, Color(0.6, 0.32, 0.18), "fix")
	# 머리 (등급 색)
	var hx := 25.0
	var hy := 11.0 - raise
	p.ellipse(hx, hy, 4.0, 3.6, B)
	p.ellipse_on(hx, hy + 2, 3.0, 1.2, BS)
	if pose == "windup" or pose == "attack":
		p.line(int(hx) + 2, int(hy) - 3, int(hx) + 4, int(hy) - 7, CYAN, "glow")
		p.line(int(hx) - 2, int(hy) - 3, int(hx) - 3, int(hy) - 7, CYAN, "glow")
	_eyes(p, "side" if dir == "down" else dir, hx - 2.0, int(hy) - 1, 1, 1, pose)
	return p


static func _tokamak(dir: String, pose: String, f: int) -> Art.Pnt:
	var p := Art.Pnt.new(32, 32)
	var cx := 16.0
	var cy := 15.0
	# 고리 몸통 (등급 색)
	p.ellipse(cx, cy, 12.0, 8.0, B)
	p.ellipse(cx, cy, 6.5, 3.6, Color(0, 0, 0, 0))
	p.ellipse(cx, cy, 5.5, 3.0, VIOLET, "glow")
	p.ellipse(cx, cy, 2.5, 1.4, BL, "glow")
	p.ellipse_on(cx, cy + 5, 10.0, 2.0, BS)
	# 회전하는 자석 블록
	var rot := f * 0.5 + (0.8 if pose in ["windup", "attack"] else 0.0)
	for i in 4:
		var a := TAU * i / 4.0 + rot
		var x := cx + cos(a) * 11.0
		var y := cy + sin(a) * 7.0
		p.rect(int(x) - 1, int(y) - 1, 3, 3, METAL_D, "fix")
	# 받침 다리
	p.rect(10, 22, 2, 6, BS)
	p.rect(20, 22, 2, 6, BS)
	if dir != "up":
		var eo := 3.0 if dir == "side" else 0.0
		p.rect(int(cx + eo) - 3, int(cy) - 6, 2, 2, E, "eyes")
		p.rect(int(cx + eo) + 1, int(cy) - 6, 2, 2, E, "eyes")
	return p
