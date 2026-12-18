class_name Art
## 코드로 그리는 픽셀 아트 (외부 이미지 없이 실행되도록)
## 캐릭터는 앞(down)·뒤(up)·옆(side, 왼쪽은 좌우 반전) 3방향 × 동작별 프레임을 가진다.
## 모든 스프라이트에 1픽셀 검은 외곽선을 둘러 어두운 배경에서도 실루엣이 읽히게 한다.

const OUT := Color(0.05, 0.05, 0.07)
const CLOAK := Color(0.93, 0.93, 0.96)
const CLOAK_S := Color(0.62, 0.63, 0.7)
const FACE := Color(0.98, 0.88, 0.74)
const EYE := Color(0.07, 0.07, 0.09)
const BOOT := Color(0.32, 0.3, 0.36)
const METAL := Color(0.42, 0.4, 0.38)
const GLASS := Color(0.78, 0.76, 0.66)
const BODY := Color(0.86, 0.86, 0.86)
const BODY_S := Color(0.55, 0.55, 0.58)
const BODY_L := Color(1.0, 1.0, 1.0)
const WOOD := Color(0.45, 0.38, 0.32)

const DIRS := ["down", "side", "up"]

const BOSS_OLD := [
	"........########........",
	"......############......",
	".....##############.....",
	"....################....",
	"...######ee####ee####...",
	"...######ee####ee####...",
	"...##################...",
	"....################....",
	"..####################..",
	".######################.",
	"########################",
	"###++############++#####",
	"##++##############++####",
	"##+################+####",
	"##.################.####",
	"##.################.###.",
	"#..################..##.",
	"...######....######.....",
	"...#####......#####.....",
	"...#####......#####.....",
	"..++++++......++++++....",
	"........................",
]

static var _cache := {}


# ------------------------------------------------------------------ 그리기 도구

class Pnt:
	var w: int
	var h: int
	var base: Image
	var eyes: Image
	var lamp: Image
	var fixed: Image

	func _init(width: int, height: int) -> void:
		w = width
		h = height
		base = Image.create(w, h, false, Image.FORMAT_RGBA8)
		eyes = Image.create(w, h, false, Image.FORMAT_RGBA8)
		lamp = Image.create(w, h, false, Image.FORMAT_RGBA8)
		fixed = Image.create(w, h, false, Image.FORMAT_RGBA8)
		fixed.fill(Color(0, 0, 0, 0))
		base.fill(Color(0, 0, 0, 0))
		eyes.fill(Color(0, 0, 0, 0))
		lamp.fill(Color(0, 0, 0, 0))

	func px(x: int, y: int, c: Color, mask := "") -> void:
		if x < 0 or y < 0 or x >= w or y >= h:
			return
		base.set_pixel(x, y, c)
		if mask == "eyes":
			eyes.set_pixel(x, y, Color.WHITE)
			fixed.set_pixel(x, y, Color(0, 0, 0, 0))
		elif mask == "lamp":
			lamp.set_pixel(x, y, Color.WHITE)
		elif mask == "fix":
			# 고정색: 등급 색에 물들지 않는 종 고유의 부분 (금속, 불꽃, 이끼 등)
			fixed.set_pixel(x, y, c)
			eyes.set_pixel(x, y, Color(0, 0, 0, 0))
		elif mask == "glow":
			# 고정색이면서 어둠 속에서도 빛나는 부분
			fixed.set_pixel(x, y, c)
			eyes.set_pixel(x, y, c)
		else:
			# 다른 색이 덮으면 마스크도 지운다 (가려진 눈·등불이 비치지 않게)
			eyes.set_pixel(x, y, Color(0, 0, 0, 0))
			lamp.set_pixel(x, y, Color(0, 0, 0, 0))
			fixed.set_pixel(x, y, Color(0, 0, 0, 0))

	func rect(x: int, y: int, rw: int, rh: int, c: Color, mask := "") -> void:
		for yy in range(y, y + rh):
			for xx in range(x, x + rw):
				px(xx, yy, c, mask)

	func ellipse(cx: float, cy: float, rx: float, ry: float, c: Color, mask := "") -> void:
		for yy in range(int(cy - ry) - 1, int(cy + ry) + 2):
			for xx in range(int(cx - rx) - 1, int(cx + rx) + 2):
				var dx := (xx + 0.5 - cx) / rx
				var dy := (yy + 0.5 - cy) / ry
				if dx * dx + dy * dy <= 1.0:
					px(xx, yy, c, mask)

	## 테두리를 두를 픽셀(투명하고 옆에 색이 있는 곳)에 외곽선을 칠한다.
	func line(x0: int, y0: int, x1: int, y1: int, c: Color, mask := "") -> void:
		var dx := absi(x1 - x0)
		var dy := -absi(y1 - y0)
		var sx := 1 if x0 < x1 else -1
		var sy := 1 if y0 < y1 else -1
		var err := dx + dy
		var x := x0
		var y := y0
		for i in 200:
			px(x, y, c, mask)
			if x == x1 and y == y1:
				break
			var e2 := 2 * err
			if e2 >= dy:
				err += dy
				x += sx
			if e2 <= dx:
				err += dx
				y += sy

	## 이미 칠해진 곳에만 덧칠한다 (그림자·하이라이트가 몸 밖으로 새지 않게)
	func ellipse_on(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
		for yy in range(int(cy - ry) - 1, int(cy + ry) + 2):
			for xx in range(int(cx - rx) - 1, int(cx + rx) + 2):
				if xx < 0 or yy < 0 or xx >= w or yy >= h or base.get_pixel(xx, yy).a == 0.0:
					continue
				var dx := (xx + 0.5 - cx) / rx
				var dy := (yy + 0.5 - cy) / ry
				if dx * dx + dy * dy <= 1.0:
					px(xx, yy, c)

	func outline() -> void:
		var marks: Array[Vector2i] = []
		for y in h:
			for x in w:
				if base.get_pixel(x, y).a > 0.0:
					continue
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = x + d.x
					var ny: int = y + d.y
					if nx >= 0 and ny >= 0 and nx < w and ny < h and base.get_pixel(nx, ny).a > 0.0 and base.get_pixel(nx, ny) != OUT:
						marks.append(Vector2i(x, y))
						break
		for m in marks:
			base.set_pixel(m.x, m.y, OUT)

	func textures() -> Dictionary:
		if PixelTex.S > 1:
			var hd: Dictionary = PixelTex.enhance(base, eyes, lamp, fixed)
			return {
				"base": ImageTexture.create_from_image(hd["base"]),
				"eyes": ImageTexture.create_from_image(hd["eyes"]),
				"lamp": ImageTexture.create_from_image(hd["lamp"]),
				"fixed": ImageTexture.create_from_image(hd["fixed"]),
				"size": Vector2i(hd["w"], hd["h"]),
				"scale": PixelTex.S,
			}
		outline()
		return {
			"base": ImageTexture.create_from_image(base),
			"eyes": ImageTexture.create_from_image(eyes),
			"lamp": ImageTexture.create_from_image(lamp),
			"fixed": ImageTexture.create_from_image(fixed),
			"size": Vector2i(w, h),
		}


# ------------------------------------------------------------------ 주인공

## 키: "<방향>_<동작>_<프레임>" 예) down_walk_2, side_atk_1, roll_0
static func player_frames() -> Dictionary:
	if _cache.has("player"):
		return _cache["player"]
	var out := {}
	for d in DIRS:
		for f in 2:
			out["%s_idle_%d" % [d, f]] = _player(d, "idle", f).textures()
		for f in 4:
			out["%s_walk_%d" % [d, f]] = _player(d, "walk", f).textures()
		for f in 2:
			out["%s_atk_%d" % [d, f]] = _player(d, "atk", f).textures()
		for pose in ["parry", "heal", "hurt", "air"]:
			out["%s_%s_0" % [d, pose]] = _player(d, pose, 0).textures()
	for f in 4:
		out["roll_%d" % f] = _player_roll(f).textures()
	_cache["player"] = out
	return out


static func _player(dir: String, pose: String, f: int) -> Pnt:
	var p := Pnt.new(22, 24)
	var cx := 11.0
	var bob := 0
	if pose == "walk" and (f == 1 or f == 3):
		bob = -1
	if pose == "idle" and f == 1:
		bob = 1
	if pose == "atk" and f == 1:
		bob = 1
	# 다리: 걷기는 한 발씩 들어 올린다
	var lx := 8
	var rx := 12
	var lb := 23
	var rb := 23
	if dir == "side":
		lx = 9
		rx = 12
	if pose == "walk":
		if f == 1:
			lb = 21
			if dir == "side":
				lx = 8
				rx = 13
		elif f == 3:
			rb = 21
			if dir == "side":
				lx = 10
				rx = 11
	if pose == "air":
		lb = 21
		rb = 22
	p.rect(lx, 19, 2, lb - 18, BOOT)
	p.rect(rx, 19, 2, rb - 18, BOOT)

	var lamp_pos := _player_atk_lamp(dir) if (pose == "atk" and f == 1) else _lamp_pos(dir, pose)
	if dir == "up" and pose in ["idle", "walk", "air", "parry"]:
		pass  # 뒤에서 보면 랜턴 단검(3D 노드)이 몸 뒤로 가린다

	# 망토
	var top := 11 + bob
	for y in range(top, 21 + bob):
		var hw := 3.2 + (y - top) * 0.42
		if dir == "side":
			hw -= 0.6
		for x in p.w:
			var dx := x + 0.5 - (cx - (0.5 if dir == "side" else 0.0))
			if absf(dx) <= hw:
				var c := CLOAK
				if y == 20 + bob:
					c = CLOAK_S
				elif dir == "side" and dx < -hw + 1.5:
					c = CLOAK_S
				elif dir != "side" and absf(dx) > hw - 1.2:
					c = CLOAK_S
				p.px(x, y, c)
	# 두건
	var hx := cx - (0.8 if dir == "side" else 0.0)
	p.ellipse(hx, 7.0 + bob, 5.2, 4.8, CLOAK)
	if dir == "up":
		p.ellipse(hx, 10.0 + bob, 3.6, 1.8, CLOAK_S)
	else:
		p.ellipse(hx - 3.0, 9.0 + bob, 1.4, 2.0, CLOAK_S)
	if dir == "side":
		p.rect(int(hx) - 5, 3 + bob, 2, 2, CLOAK)  # 뒤로 넘어간 두건 끝
		p.px(int(hx) - 6, 4 + bob, CLOAK_S)
	else:
		p.px(int(cx) - 1, 1 + bob, CLOAK)
		p.px(int(cx), 1 + bob, CLOAK)
	# 얼굴과 눈: 방향이 한눈에 보이게
	var ey := 7 + bob
	if dir == "down":
		p.ellipse(cx, 8.0 + bob, 3.4, 2.7, FACE)
		if pose == "hurt":
			p.rect(8, ey + 1, 2, 1, EYE)
			p.rect(12, ey + 1, 2, 1, EYE)
		else:
			p.rect(8, ey, 1, 2, EYE)
			p.rect(13, ey, 1, 2, EYE)
	elif dir == "side":
		p.ellipse(hx + 2.6, 8.0 + bob, 2.6, 2.7, FACE)
		if pose == "hurt":
			p.rect(14, ey + 1, 2, 1, EYE)
		else:
			p.rect(15, ey, 1, 2, EYE)
	else:
		p.rect(int(cx) - 1, 3 + bob, 2, 6, CLOAK_S)  # 뒷모습: 두건 솔기

	# 팔과 등불
	if not (dir == "up" and pose in ["idle", "walk", "air", "parry"]):
		if pose == "atk" and f == 1 and dir == "side":
			p.rect(14, 12 + bob, 4, 2, CLOAK)  # 앞으로 뻗은 팔
		if pose == "atk" and f == 1 and dir == "down":
			p.rect(10, 15, 2, 3, CLOAK)
		# 손 (무기 '랜턴 단검'은 도트가 아니라 손 위치에 붙는 3D 노드다: LanternDagger)
		var hy := lamp_pos.y + (bob if pose != "atk" else 0) - 1
		p.rect(lamp_pos.x + 1, hy, 2, 2, CLOAK_S)
	return p


## 등불(무기) 위치. 공격 0프레임 = 뒤로 젖힘, 1프레임 = 앞으로 휘두름
static func _lamp_pos(dir: String, pose: String) -> Vector2i:
	match dir:
		"down":
			match pose:
				"atk": return Vector2i(17, 7)
				"parry": return Vector2i(10, 12)
				"heal": return Vector2i(10, 0)
				"hurt": return Vector2i(17, 17)
			return Vector2i(17, 14)
		"side":
			match pose:
				"atk": return Vector2i(3, 9)
				"parry": return Vector2i(16, 11)
				"heal": return Vector2i(12, 0)
				"hurt": return Vector2i(4, 16)
			return Vector2i(15, 14)
	match pose:
		"atk": return Vector2i(17, 8)
		"heal": return Vector2i(10, 0)
		"hurt": return Vector2i(17, 16)
	return Vector2i(2, 14)


static func _lamp(p: Pnt, x: int, y: int) -> void:
	p.px(x + 1, y - 1, METAL)
	p.rect(x, y, 3, 1, METAL)
	p.rect(x, y + 1, 3, 2, GLASS, "lamp")
	p.rect(x, y + 3, 3, 1, METAL)


## 앞으로 휘두른 프레임은 등불을 공격 방향으로 내민다.
static func _player_atk_lamp(dir: String) -> Vector2i:
	match dir:
		"down": return Vector2i(10, 17)
		"side": return Vector2i(18, 11)
	return Vector2i(10, 0)


static func _player_roll(f: int) -> Pnt:
	var p := Pnt.new(22, 24)
	p.ellipse(11, 17.5, 6.5, 6.0, CLOAK)
	# 굴러가는 방향(오른쪽)으로 도는 무늬
	var spots := [Vector2(14, 14), Vector2(15, 19), Vector2(9, 21), Vector2(7, 15)]
	var a: Vector2 = spots[f]
	var b: Vector2 = spots[(f + 2) % 4]
	p.ellipse(a.x, a.y, 2.0, 1.8, FACE)
	p.ellipse(b.x, b.y, 2.2, 1.8, CLOAK_S)
	var bt: Vector2 = spots[(f + 1) % 4]
	p.rect(int(bt.x) - 1, int(bt.y) - 1, 2, 2, BOOT)
	return p


# ------------------------------------------------------------------ 몹

## 키: "<방향>_<동작>_<프레임>" 동작 = idle(2) move(2) windup attack hurt
static func enemy_frames(kind: int) -> Dictionary:
	var key := "enemy%d" % kind
	if _cache.has(key):
		return _cache[key]
	var out := {}
	for d in DIRS:
		for f in 2:
			out["%s_idle_%d" % [d, f]] = _enemy(kind, d, "idle", f).textures()
			out["%s_move_%d" % [d, f]] = _enemy(kind, d, "move", f).textures()
		for pose in ["windup", "attack", "hurt"]:
			out["%s_%s_0" % [d, pose]] = _enemy(kind, d, pose, 0).textures()
	_cache[key] = out
	return out


static func _enemy(kind: int, dir: String, pose: String, f: int) -> Pnt:
	match kind:
		0: return _slime(dir, pose, f)
		1: return _imp(dir, pose, f)
	return _brute(dir, pose, f)


static func _slime(dir: String, pose: String, f: int) -> Pnt:
	var p := Pnt.new(20, 16)
	var cx := 10.0
	var cy := 11.0
	var rx := 7.5
	var ry := 4.5
	match pose:
		"idle":
			if f == 1:
				rx = 8.0
				ry = 4.1
				cy = 11.4
		"move":
			if f == 0:
				rx = 6.6
				ry = 5.4
				cy = 10.0
			else:
				rx = 8.2
				ry = 4.0
				cy = 11.5
		"windup":
			rx = 9.0
			ry = 3.4
			cy = 12.2
		"attack":
			if dir == "side":
				rx = 9.4
				ry = 4.0
				cx = 10.6
				cy = 11.5
			else:
				rx = 6.2
				ry = 6.4
				cy = 9.2
		"hurt":
			rx = 8.4
			ry = 3.8
			cy = 11.8
	p.ellipse(cx, cy, rx, ry, BODY)
	p.ellipse_on(cx, cy + ry * 0.55, rx * 0.85, ry * 0.4, BODY_S)
	p.ellipse_on(cx - rx * 0.45, cy - ry * 0.45, 1.6, 1.0, BODY_L)
	var ey := int(cy - ry * 0.15)
	if dir == "up":
		return p
	var l := int(cx - 3.5) if dir == "down" else int(cx + 1.5)
	var r := int(cx + 2.5) if dir == "down" else int(cx + 4.5)
	if pose == "hurt":
		p.rect(l, ey + 1, 2, 1, EYE, "eyes")
		p.rect(r, ey + 1, 2, 1, EYE, "eyes")
	elif pose == "windup":
		# 화난 눈 (기울어진 눈썹 모양)
		p.rect(l, ey, 2, 1, EYE, "eyes")
		p.px(l + 1, ey + 1, EYE, "eyes")
		p.rect(r, ey, 2, 1, EYE, "eyes")
		p.px(r, ey + 1, EYE, "eyes")
	else:
		p.rect(l, ey, 2, 2, EYE, "eyes")
		p.rect(r, ey, (2 if dir == "down" else 1), 2, EYE, "eyes")
	return p


static func _imp(dir: String, pose: String, f: int) -> Pnt:
	var p := Pnt.new(20, 22)
	var cx := 10.0
	var bob := 0
	if pose == "move" and f == 1:
		bob = -1
	if pose == "windup":
		bob = 1
	# 다리
	var l_off := 0
	var r_off := 0
	if pose == "move":
		l_off = -1 if f == 0 else 0
		r_off = 0 if f == 0 else -1
	p.rect(7, 18, 2, 3 + l_off, BODY_S)
	p.rect(11, 18, 2, 3 + r_off, BODY_S)
	# 옆모습 꼬리
	if dir == "side":
		p.rect(4, 14 + bob, 2, 1, BODY_S)
		p.px(3, 13 + bob, BODY_S)
	if dir == "up":
		p.rect(9, 16 + bob, 2, 3, BODY_S)
	# 몸통과 머리
	p.ellipse(cx, 14.0 + bob, 4.2, 4.2, BODY)
	p.ellipse_on(cx, 16.0 + bob, 3.4, 1.6, BODY_S)
	var hx := cx + (1.0 if dir == "side" else 0.0)
	p.ellipse(hx, 7.5 + bob, 4.6, 4.0, BODY)
	# 뿔
	var hl := int(hx) - 4 - (1 if dir == "side" else 0)
	var hr := int(hx) + 3 - (1 if dir == "side" else 0)
	p.rect(hl, 2 + bob, 1, 3, BODY_L)
	p.px(hl - 1, 1 + bob, BODY_L)
	p.rect(hr, 2 + bob, 1, 3, BODY_L)
	p.px(hr + 1, 1 + bob, BODY_L)
	# 팔: 대기 = 옆구리, 예고 = 머리 위로 치켜듦, 공격 = 앞으로 할퀴기
	match pose:
		"windup":
			p.rect(3, 3 + bob, 2, 7, BODY)
			p.rect(15, 3 + bob, 2, 7, BODY)
			p.rect(2, 2 + bob, 1, 2, BODY_L)
			p.rect(17, 2 + bob, 1, 2, BODY_L)
		"attack":
			if dir == "side":
				p.rect(13, 12 + bob, 5, 2, BODY)
				p.rect(18, 11 + bob, 1, 4, BODY_L)
			elif dir == "down":
				p.rect(6, 15 + bob, 2, 4, BODY)
				p.rect(12, 15 + bob, 2, 4, BODY)
				p.rect(6, 19 + bob, 2, 1, BODY_L)
				p.rect(12, 19 + bob, 2, 1, BODY_L)
			else:
				p.rect(6, 4 + bob, 2, 5, BODY)
				p.rect(12, 4 + bob, 2, 5, BODY)
		_:
			if dir != "side":
				p.rect(4, 12 + bob, 2, 4, BODY)
				p.rect(14, 12 + bob, 2, 4, BODY)
			else:
				p.rect(11, 12 + bob, 2, 4, BODY)
	if dir == "up":
		return p
	var ey := 7 + bob
	if dir == "down":
		if pose == "hurt":
			p.rect(7, ey + 1, 2, 1, EYE, "eyes")
			p.rect(11, ey + 1, 2, 1, EYE, "eyes")
		else:
			p.rect(7, ey, 2, 2, EYE, "eyes")
			p.rect(11, ey, 2, 2, EYE, "eyes")
			p.rect(9, ey + 3, 2, 1, EYE)
	else:
		if pose == "hurt":
			p.rect(12, ey + 1, 2, 1, EYE, "eyes")
		else:
			p.rect(12, ey, 2, 2, EYE, "eyes")
			p.rect(14, ey, 1, 2, EYE, "eyes")
	return p


static func _brute(dir: String, pose: String, f: int) -> Pnt:
	var p := Pnt.new(26, 28)
	var cx := 13.0
	var bob := 0
	if pose == "move" and f == 1:
		bob = -1
	if pose == "windup":
		bob = 1
	var l_off := 0
	var r_off := 0
	if pose == "move":
		l_off = -1 if f == 0 else 0
		r_off = 0 if f == 0 else -1
	p.rect(8, 23, 3, 4 + l_off, BODY_S)
	p.rect(15, 23, 3, 4 + r_off, BODY_S)
	# 몽둥이가 몸 뒤에 있는 경우 먼저 그린다
	if pose == "windup":
		p.rect(17, 0, 3, 12, WOOD)
		p.rect(15, 0, 7, 4, WOOD)
	if dir == "up" and pose in ["idle", "move", "hurt"]:
		p.rect(3, 12 + bob, 2, 9, WOOD)
		p.rect(2, 18 + bob, 4, 4, WOOD)
	p.ellipse(cx, 16.5 + bob, 8.0, 7.0, BODY)
	p.ellipse_on(cx, 21.0 + bob, 6.5, 2.2, BODY_S)
	var hx := cx + (1.5 if dir == "side" else 0.0)
	p.ellipse(hx, 7.5 + bob, 4.0, 3.6, BODY)
	p.rect(int(cx) - 6, 9 + bob, 12, 3, BODY)  # 어깨
	match pose:
		"attack":
			if dir == "side":
				p.rect(18, 22, 7, 2, WOOD)
				p.rect(21, 19, 4, 4, WOOD)
				p.rect(18, 14 + bob, 3, 8, BODY)
			elif dir == "down":
				p.rect(6, 24, 14, 2, WOOD)
				p.rect(4, 22, 5, 4, WOOD)
			else:
				p.rect(9, 0, 8, 2, WOOD)
				p.rect(8, 0, 4, 4, WOOD)
		"windup":
			p.rect(19, 9 + bob, 3, 5, BODY)
		_:
			if dir != "up":
				p.rect(21, 12 + bob, 2, 9, WOOD)
				p.rect(20, 18 + bob, 4, 4, WOOD)
				p.rect(20, 11 + bob, 3, 4, BODY)
	if dir == "up":
		return p
	var ey := 7 + bob
	if dir == "down":
		if pose == "hurt":
			p.rect(10, ey + 1, 2, 1, EYE, "eyes")
			p.rect(14, ey + 1, 2, 1, EYE, "eyes")
		else:
			p.rect(10, ey, 2, 2, EYE, "eyes")
			p.rect(14, ey, 2, 2, EYE, "eyes")
	else:
		if pose == "hurt":
			p.rect(15, ey + 1, 2, 1, EYE, "eyes")
		else:
			p.rect(15, ey, 2, 2, EYE, "eyes")
	return p


## 바라보는 방향 벡터 → ["down"/"side"/"up", 좌우 반전]
static func dir_of(v: Vector3) -> Array:
	if absf(v.z) >= absf(v.x) * 0.85:
		return ["down" if v.z >= 0.0 else "up", false]
	return ["side", v.x < 0.0]


# ------------------------------------------------------------------ 보스·공용

static func boss_frames() -> Dictionary:
	if _cache.has("boss"):
		return _cache["boss"]
	var h := BOSS_OLD.size()
	var w: int = BOSS_OLD[0].length()
	var p := Pnt.new(w + 2, h + 2)
	for y in h:
		var row: String = BOSS_OLD[y]
		for x in w:
			match row[x]:
				"#": p.px(x + 1, y + 1, BODY)
				"+": p.px(x + 1, y + 1, BODY_S)
				"e": p.px(x + 1, y + 1, EYE, "eyes")
	var t := p.textures()
	_cache["boss"] = t
	return t


static func sprite(frame: Dictionary, layer: String, pixel: float, shaded: bool) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = frame[layer]
	s.pixel_size = pixel / float(frame.get("scale", 1))
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = shaded
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	var size: Vector2i = frame["size"]
	s.offset = Vector2(0, size.y * 0.5)
	return s


static func glow_material(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m
