class_name Dungeons
extends RefCounted
## 발전소 내부 던전 8개. 레퍼런스(젤다 시리즈)의 짜임새를 따른다:
## 중앙 허브 방 + 구역 장치로 바뀌는 공간 + 작은 열쇠·잠긴 문 + 중간 보스 → 보스 열쇠 + 보스 구역(발전소 코어).
## 좌표는 월드 그대로 (x 오른쪽, z 화면 아래 = 카메라 쪽, y 위). 카메라 쪽(+z) 벽은 낮은 턱 + 보이지 않는 벽.

const RoomClear := preload("res://scripts/gimmicks/room_clear.gd")
const Raft := preload("res://scripts/gimmicks/raft.gd")
const WaterLevel := preload("res://scripts/gimmicks/water_level.gd")

const TITLES := ["물의 신전", "불의 신전", "바람의 신전", "영혼의 신전", "채굴 반응로", "도동고 동굴", "그레이트 베이 신전", "스톤 타워 신전"]
const DOOR_W := 3.2
const DOOR_H := 3.4
const T := 0.6     # 벽 두께


static func build(k: Kit, d: int) -> Dictionary:
	k.layout = Stages.layout(d)
	k.layout["arena_door"] = null
	k.layout["open_front"] = true
	k.arena_size = 24.0
	match d:
		0: return _water(k)
		1: return _fire(k)
		2: return _wind(k)
		3: return _spirit(k)
		4: return _mining(k)
		5: return _dodongo(k)
		6: return _greatbay(k)
		_: return _stonetower(k)


# ================================================================ 공통 도구

## 축 정렬 벽 한 줄 (x0,z0)→(x1,z1), 높이 y0~y1. holes: [[중심까지 거리, 구멍 아래 y, 구멍 위 y, 폭]]
static func wall(k: Kit, x0: float, z0: float, x1: float, z1: float, y0: float, y1: float, holes: Array = [], col = null, thick := T) -> void:
	var c: Color = col if col != null else k.shade(0.02)
	var along_x := absf(x1 - x0) >= absf(z1 - z0)
	var L := absf(x1 - x0) if along_x else absf(z1 - z0)
	var sgn := signf(x1 - x0) if along_x else signf(z1 - z0)
	if sgn == 0.0:
		sgn = 1.0
	# 가로 구간을 구멍 경계로 자른다
	var cuts := [0.0, L]
	for hd in holes:
		cuts.append(clampf(float(hd[0]) - float(hd[3]) * 0.5, 0.0, L))
		cuts.append(clampf(float(hd[0]) + float(hd[3]) * 0.5, 0.0, L))
	cuts.sort()
	for i in cuts.size() - 1:
		var a: float = cuts[i]
		var b: float = cuts[i + 1]
		if b - a < 0.05:
			continue
		var mid := (a + b) * 0.5
		# 이 구간을 지나는 구멍들의 세로 범위
		var spans := []
		for hd in holes:
			if absf(mid - float(hd[0])) < float(hd[3]) * 0.5:
				spans.append([float(hd[1]), float(hd[2])])
		spans.sort_custom(func(p, q): return p[0] < q[0])
		var yb := y0
		var pieces := []
		for sp in spans:
			if sp[0] > yb + 0.05:
				pieces.append([yb, sp[0]])
			yb = maxf(yb, sp[1])
		if y1 > yb + 0.05:
			pieces.append([yb, y1])
		# 문턱: 구멍 아래(벽 두께만큼)에 바닥을 채운다 (복도와 방 바닥 사이 틈이 없게)
		for sp in spans:
			if sp[0] > y0 + 0.5:
				var sx2 := x0 + (mid * sgn if along_x else 0.0)
				var sz2 := z0 + (0.0 if along_x else mid * sgn)
				if along_x:
					k.slab(sx2, sz2, sp[0], b - a, thick + 0.02, 1.0, c.lightened(0.05))
				else:
					k.slab(sx2, sz2, sp[0], thick + 0.02, b - a, 1.0, c.lightened(0.05))
		for pc in pieces:
			var h: float = pc[1] - pc[0]
			var cx := x0 + (mid * sgn if along_x else 0.0)
			var cz := z0 + (0.0 if along_x else mid * sgn)
			if along_x:
				k.slab(cx, cz, pc[1], b - a, thick, h, c)
			else:
				k.slab(cx, cz, pc[1], thick, b - a, h, c)


## 방: 바닥 + 네 벽(문 구멍) + 등불. doors: [[변 "n"/"s"/"e"/"w", 변 중심에서의 거리, 문 바닥 높이(생략하면 방 바닥)]]
## 카메라 쪽(s) 벽은 낮은 턱이고 위로는 보이지 않는 벽이 막는다.
static func room(k: Kit, name: String, x: float, z: float, y: float, sx: float, sz: float, doors: Array = [], h := 6.0, floor_col = null, lamps := true, with_floor := true) -> Dictionary:
	var fc: Color = floor_col if floor_col != null else k.shade(0.1)
	if with_floor:
		k.slab(x, z, y, sx, sz, 2.0, fc)
	var hx := sx * 0.5 + T * 0.5
	var hz := sz * 0.5 + T * 0.5
	var by := {"n": [], "s": [], "e": [], "w": []}
	for dd in doors:
		var dy: float = float(dd[2]) if dd.size() > 2 else y
		var span := sx + T * 2.0 if dd[0] in ["n", "s"] else sz + T * 2.0
		by[dd[0]].append([span * 0.5 + float(dd[1]), dy, dy + DOOR_H, DOOR_W])
	var top := y + h
	wall(k, x - hx - T * 0.5, z - hz, x + hx + T * 0.5, z - hz, y - 2.0, top, by["n"])
	wall(k, x - hx, z - hz - T * 0.5, x - hx, z + hz + T * 0.5, y - 2.0, top, by["w"])
	wall(k, x + hx, z - hz - T * 0.5, x + hx, z + hz + T * 0.5, y - 2.0, top, by["e"])
	# 카메라 쪽: 낮은 턱 (문 자리는 비운다) + 보이지 않는 벽
	var low_holes := []
	for hd in by["s"]:
		low_holes.append([hd[0], y - 3.0, y + 20.0, hd[3]])
	wall(k, x - hx - T * 0.5, z + hz, x + hx + T * 0.5, z + hz, y - 2.0, y + 0.6, low_holes, k.shade(0.2))
	for hd in by["s"]:
		k.slab(x - hx - T * 0.5 + float(hd[0]), z + hz, y, float(hd[3]), T + 0.02, 1.0, fc.lightened(0.05))
	if by["s"].is_empty():
		k._invisible_wall(x, z + hz, y, sx + T * 2.0, T)
	if lamps:
		k.path_light(x - sx * 0.5 + 1.0, z - sz * 0.5 + 1.0, y, 10.0)
		k.path_light(x + sx * 0.5 - 1.0, z - sz * 0.5 + 1.0, y, 10.0)
	var r := {"rect": Rect2(x - sx * 0.5, z - sz * 0.5, sx, sz), "y": y, "name": name}
	k.rooms.append(r)
	return r


## 복도 (축 정렬). 카메라 쪽 벽은 낮다.
static func corridor(k: Kit, x0: float, z0: float, x1: float, z1: float, y: float, w := 3.6, h := 4.0) -> void:
	var along_x := absf(x1 - x0) >= absf(z1 - z0)
	k.path(x0, z0, x1, z1, y, w, k.shade(0.06))
	if along_x:
		wall(k, x0, z0 - w * 0.5 - T * 0.5, x1, z1 - w * 0.5 - T * 0.5, y - 1.0, y + h)
		wall(k, x0, z0 + w * 0.5 + T * 0.5, x1, z1 + w * 0.5 + T * 0.5, y - 1.0, y + 0.6, [], k.shade(0.2))
		k._invisible_wall((x0 + x1) * 0.5, z0 + w * 0.5 + T * 0.5, y, absf(x1 - x0), T)
	else:
		wall(k, x0 - w * 0.5 - T * 0.5, z0, x1 - w * 0.5 - T * 0.5, z1, y - 1.0, y + h)
		wall(k, x0 + w * 0.5 + T * 0.5, z0, x1 + w * 0.5 + T * 0.5, z1, y - 1.0, y + h)
	k.path_light((x0 + x1) * 0.5, (z0 + z1) * 0.5, y, 8.0)


## 문: open / key(작은 열쇠) / boss(보스 열쇠) / bars(id 신호로 열린다). across_z = 문이 z 방향 통로를 막는다(n·s 변)
static func door(k: Kit, kind: String, id: String, x: float, z: float, y: float, across_z := false) -> Node3D:
	if kind == "open":
		return null
	var g := k.gate(id, x, z, y, DOOR_W + 0.3)
	if across_z:
		g.rotation.y += PI * 0.5
	var d := k.stage
	match kind:
		"key", "boss":
			var col := Color(1.0, 0.74, 0.25) if kind == "key" else Color(0.7, 0.5, 1.0)
			var lock := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.9, 0.9, 0.9) if kind == "key" else Vector3(1.3, 1.3, 1.3)
			lock.mesh = bm
			lock.position = Vector3(0, 1.7, 0)
			lock.rotation.z = PI * 0.25
			lock.material_override = Art.glow_material(col, 1.2)
			g.add_child(lock)
			var it_pos := k.P(x, z, y)
			k.main.call("_interact", it_pos, func():
				if not is_instance_valid(g) or g.cs.disabled:
					return ""
				if kind == "key":
					return "작은 열쇠로 열기 (E)" if Game.dkey(d) > 0 else "잠겨 있다 · 작은 열쇠가 필요하다"
				return "보스 열쇠로 열기 (E)" if Game.has_bkey(d) else "커다란 자물쇠 · 보스 열쇠가 필요하다"
				, func():
					if not is_instance_valid(g) or g.cs.disabled:
						return
					if kind == "key" and Game.dkey(d) > 0:
						Game.dkeys[str(d)] = Game.dkey(d) - 1
						g.open()
						Game.changed.emit()
					elif kind == "boss" and Game.has_bkey(d):
						g.open()
						Game.say("보스 열쇠로 문을 열었다", 2.0)
						Game.changed.emit(), 2.2)
		"bars":
			PuzzleLink.listen(id, func(st: int, inst: bool):
				if st % 2 == 1 and is_instance_valid(g) and not g.cs.disabled:
					if inst:
						g._set_open()
					else:
						g.open())
	return g


## 방 정리 (몹을 모두 쓰러뜨리면 id가 켜진다)
static func clear_room(k: Kit, id: String, mobs: Array) -> void:
	var rc := RoomClear.new()
	rc.id = id
	rc.mobs = mobs
	k.world.add_child(rc)


## 중간 보스: 큰 몹 (체력 4배, 크기 1.5배, 공격 +1)
static func elite(k: Kit, role: int, x: float, z: float, y: float, title: String) -> Node3D:
	var e := k.mob(role, x, z, y, 12)
	e.set("max_hp", float(e.get("max_hp")) * 4.0)
	e.set("hp", float(e.get("max_hp")))
	e.set("dmg", int(e.get("dmg")) + 1)
	e.scale = Vector3.ONE * 1.5
	var lbl := Label3D.new()
	lbl.text = title
	lbl.font_size = 40
	lbl.pixel_size = 0.01
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1.0, 0.541, 0.0)
	lbl.position.y = 3.2
	e.add_child(lbl)
	return e


## 두 스위치가 모두 켜지면 out을 켠다
static func both(a: String, b: String, out: String) -> void:
	var f := func(_s: int, inst: bool):
		if Game.opened.has(a) and Game.opened.has(b) and not Game.opened.has(out):
			if inst:
				Game.opened[out] = true
			PuzzleLink.fire(out, 1)
	PuzzleLink.listen(a, f)
	PuzzleLink.listen(b, f)


## 보스 구역: 중심 (ax, 0), 한 변 24. 서쪽 변 가운데가 입구.
static func boss_room(k: Kit, ax: float, top: float, az := 0.0) -> Vector3:
	k.arena_x = ax
	k.arena_z = az
	var c := k.arena(top)
	var h := k.arena_size * 0.5
	# 뒤쪽 높은 벽과 기둥 (먼 쪽)
	k.slab(ax, az - h - 1.2, top + 9.0, k.arena_size + 4.0, 1.2, 12.0, k.shade(-0.05))
	k.rooms.append({"rect": Rect2(ax - h, az - h, k.arena_size, k.arena_size), "y": top, "name": "보스"})
	return c


# ================================================================ 1 수력 → 물의 신전 (시간의 오카리나)
## 3층 중앙 홀(지하 -6 / 1층 0 / 2층 +6)과 가운데 탑. 문장 세 곳(2층 북쪽 방 = 낮게, 탑 속 = 중간, 1층 동쪽 방 = 높게).
## 처음엔 물이 꼭대기까지 차 있다. 물속 문은 헤엄쳐서는 갈 수 없어서 수위를 바꿔야 길이 열린다.
## 진행: 2층 북쪽 방(몹 정리 → 낮게) → 지하: 탑(열쇠 1 + 중간 문장) · 동쪽 지하 방(밸브 둘 → 열쇠 2)
##       → 중간 수위: 1층 서쪽 방(열쇠 1, 중간 보스 → 보스 열쇠) · 1층 동쪽 방(열쇠 2, 높게 문장)
##       → 높은 수위: 2층 동쪽 발코니의 보스 문 → 보스 구역

static func _water(k: Kit) -> Dictionary:
	var stone := Color(0.32, 0.4, 0.5)
	var dark := Color(0.2, 0.26, 0.34)
	var B := -6.0
	var F1 := 0.0
	var F2 := 6.0
	var hw := 18.0       # 중앙 홀 반폭
	# ── 입구 (1층) ──
	room(k, "입구", -42.0, 0.0, F1, 14.0, 12.0, [["e", 0.0]], 7.0, stone)
	k.signpost(-42.0, -3.5, 2.4, "물의 신전\n세 곳의 문장이 물높이를 정한다", Color(0.6, 0.9, 1.0))
	corridor(k, -34.7, 0.0, -hw - T, 0.0, F1)
	# ── 중앙 홀: 지하 바닥 + 1층 둘레 턱 + 2층 북·동 발코니 ──
	k.slab(0.0, 0.0, B, hw * 2.0, hw * 2.0, 2.0, dark)
	k.rooms.append({"rect": Rect2(-hw, -hw, hw * 2.0, hw * 2.0), "y": B, "name": "중앙 홀"})
	k.slab(-15.0, 0.0, F1, 6.0, 36.0, 6.0, stone)                 # 서쪽 1층 턱
	k.slab(15.0, -7.0, F1, 6.0, 22.0, 6.0, stone)                 # 동쪽 1층 턱 (지하 동쪽 문 앞은 비운다)
	k.slab(0.0, -15.0, F1, 24.0, 6.0, 6.0, stone)                 # 북쪽 1층 턱
	k.slab(0.0, 15.5, F1, 24.0, 5.0, 6.0, stone)                  # 남쪽 1층 턱
	k.slab(0.0, -16.0, F2, 36.0, 4.0, 1.0, stone.lightened(0.1))  # 북쪽 2층 발코니
	k.slab(16.0, -2.0, F2, 4.0, 24.0, 1.0, stone.lightened(0.1))  # 동쪽 2층 발코니
	# 1층 → 2층 계단 (서쪽 턱 북쪽 끝): 언제나 오르내릴 수 있다
	k.stairs(-15.0, -4.0, F1, -15.0, -13.9, F2, 4.0)
	# 1층 → 지하: 한쪽 방향 낙하 턱 (3m + 3m, 피해 없음, 올라올 수는 없다 → 지하에서는 물로 올라온다)
	k.slab(-10.5, 6.0, F1 - 3.0, 3.0, 4.0, 3.0, stone)
	# 홀 벽: 지하·1층·2층 문 구멍
	var top_y := F2 + 8.0
	wall(k, -hw - T * 0.5, -hw - T * 0.5, hw + T * 0.5, -hw - T * 0.5, B - 2.0, top_y,
		[[hw + T * 0.5, F2, F2 + DOOR_H, DOOR_W]])                                   # 북: 2층 문 (가운데)
	wall(k, -hw - T * 0.5, -hw - T, -hw - T * 0.5, hw + T, B - 2.0, top_y,
		[[hw + T, F1, F1 + DOOR_H, DOOR_W], [hw + T - 10.0, F1, F1 + DOOR_H, DOOR_W]])   # 서: 입구(z 0), 1층 서쪽 방(z -10)
	wall(k, hw + T * 0.5, -hw - T, hw + T * 0.5, hw + T, B - 2.0, top_y,
		[[hw + T - 8.0, F1, F1 + DOOR_H, DOOR_W], [hw + T + 8.0, B, B + DOOR_H, DOOR_W], [hw + T, F2, F2 + DOOR_H, DOOR_W]])  # 동: 1층(z -8), 지하(z 8), 2층(z 0)
	wall(k, -hw - T, hw + T * 0.5, hw + T, hw + T * 0.5, B - 2.0, F1 + 0.6, [], k.shade(0.2))
	k._invisible_wall(0.0, hw + T * 0.5, F1, hw * 2.0 + T * 2.0, T)
	k._invisible_wall(0.0, hw + T * 0.5, F1 + 7.0, hw * 2.0 + T * 2.0, T)
	for p in [[-15.0, -10.0, F1], [15.0, 10.0, F1], [-8.0, -16.0, F2], [10.0, -16.0, F2], [0.0, 0.0, B]]:
		k.path_light(p[0], p[1], p[2], 14.0)
	# ── 가운데 탑 (지하 → 1층 높이). 남쪽(카메라 쪽) 지하 문, 꼭대기는 1층 서쪽 턱과 다리로 이어진다 ──
	var tw := 4.0
	wall(k, -tw, -tw, tw, -tw, B, F1, [], dark)
	wall(k, -tw, -tw, -tw, tw, B, F1, [], dark)
	wall(k, tw, -tw, tw, tw, B, F1, [], dark)
	var tsouth := [[tw, B, B + DOOR_H, DOOR_W]]
	wall(k, -tw, tw, tw, tw, B, F1, tsouth, dark)
	k.path(-12.0, 0.0, -tw, 0.0, F1, 2.4, stone)       # 탑 꼭대기 ↔ 서쪽 턱 다리
	k.slab(0.0, -tw + 0.5, F1, 8.6, 1.2, 0.6, stone)   # 탑 꼭대기 북쪽 둘레길 (중간 수위에서 올라설 자리)
	k.rooms.append({"rect": Rect2(-tw, -tw, tw * 2.0, tw * 2.0), "y": B, "name": "탑"})
	# ── 물: 홀 전체 (탑 안 포함). 문장 셋이 수위를 정한다 ──
	var water := k.tide(0.0, 0.0, 0.0, hw * 2.0, hw * 2.0, 5.5, 5.5, 999.0)
	water.set("clean", true)
	var wl := WaterLevel.new()
	wl.id = "d0_water"
	wl.levels = [B - 0.5, F1 - 0.5, F2 - 0.5]
	wl.start = 2
	wl.tides = [water]
	k.world.add_child(wl)
	# 뜨는 발판: 꼭대기 수위에서 서쪽 벽 높은 곳의 숨은 칸으로
	var raft := Raft.new()
	raft.tide = water
	raft.size = Vector3(3.0, 0.5, 3.0)
	raft.min_y = B + 0.25
	raft.max_y = F2
	raft.mat = k.mat(Color(0.45, 0.35, 0.25))
	raft.position = Vector3(-9.0, B + 0.25, 11.0)
	k.world.add_child(raft)
	k.slab(-16.4, 11.0, 7.1, 3.0, 4.0, 1.0, stone.lightened(0.15))
	k.chest(-16.6, 11.0, 7.1, "hp")
	k.cue(-16.6, 11.0, 7.1, Color(0.6, 0.9, 1.0), "water_rise")
	# 2층 북쪽 발코니: 던전 지도
	k.chest(-12.0, -16.4, F2, "map")
	k.mob(0, 6.0, -16.0, F2)
	k.mob(1, 16.0, 4.0, F2)
	# ── 2층 북쪽 방: 몹 정리 → 빗장 → "낮게" 문장 ──
	corridor(k, 0.0, -hw - T, 0.0, -26.0, F2, 3.6)
	room(k, "북쪽 문장의 방", 0.0, -33.0, F2, 14.0, 12.0, [["s", 0.0]], 6.0, stone)
	var m1 := k.mob(1, -3.0, -34.0, F2)
	var m2 := k.mob(0, 3.0, -31.0, F2)
	clear_room(k, "d0_n2", [m1, m2])
	k.slab(0.0, -37.0, F2, 6.0, 3.0, 0.4, dark)
	wall(k, -7.0, -35.4, 7.0, -35.4, F2, F2 + 3.6, [[7.0, F2, F2 + DOOR_H, DOOR_W]], stone)
	door(k, "bars", "d0_n2", 0.0, -35.4, F2, true)
	var c_low := k.device("crest", "", 0.0, -37.5, F2)
	c_low.triggered.connect(func(): wl.crest(0))
	k.signpost(0.0, -37.5, F2 + 3.0, "문장 · 낮게", Color(0.6, 0.9, 1.0))
	# ── 탑 속 (지하): 작은 열쇠 1 + "중간" 문장 ──
	k.chest(-2.2, -2.2, B, "key")
	var c_mid := k.device("crest", "", 2.0, -2.0, B)
	c_mid.triggered.connect(func(): wl.crest(1))
	k.signpost(2.0, -2.0, B + 2.6, "문장 · 중간", Color(0.6, 0.9, 1.0))
	# ── 지하 동쪽 방: 밸브 둘을 모두 열면 빗장이 풀린다 → 작은 열쇠 2 ──
	corridor(k, hw + T, 8.0, 26.0, 8.0, B, 3.6)
	room(k, "지하 동쪽 방", 33.0, 8.0, B, 14.0, 12.0, [["w", 0.0]], 6.0, dark)
	k.device("valve", "d0_va", 28.0, 4.0, B)
	k.device("valve", "d0_vb", 28.0, 12.0, B)
	both("d0_va", "d0_vb", "d0_be")
	k.slab(37.5, 4.2, B, 4.0, 3.0, 0.4, stone)
	wall(k, 35.0, 2.0, 35.0, 14.0, B, B + 3.6, [[2.2, B, B + DOOR_H, DOOR_W]], stone)
	door(k, "bars", "d0_be", 35.0, 4.2, B, false)
	k.chest(38.0, 4.2, B, "key")
	k.mob(1, 32.0, 9.0, B)
	# ── 1층 서쪽 방 (작은 열쇠): 중간 보스 "그림자 수문지기" → 빗장 → 보스 열쇠 ──
	door(k, "key", "d0_w1", -hw - T * 0.5, -10.0, F1, false)
	corridor(k, -hw - T, -10.0, -25.0, -10.0, F1, 3.6)
	room(k, "그림자의 방", -33.0, -12.0, F1, 16.0, 14.0, [["e", 2.0]], 8.0, dark)
	var boss1 := elite(k, 2, -34.0, -12.0, F1, "그림자 수문지기")
	var g1 := k.mob(1, -30.0, -9.0, F1)
	clear_room(k, "d0_w1c", [boss1, g1])
	k.slab(-38.0, -17.0, F1, 5.0, 3.0, 0.4, stone)
	wall(k, -41.0, -15.3, -25.0, -15.3, F1, F1 + 3.6, [[3.0, F1, F1 + DOOR_H, DOOR_W]], stone)
	door(k, "bars", "d0_w1c", -38.0, -15.3, F1, true)
	k.chest(-38.0, -17.2, F1, "bosskey")
	# ── 1층 동쪽 방 (작은 열쇠): "높게" 문장 + 플라스크 ──
	door(k, "key", "d0_e1", hw + T * 0.5, -8.0, F1, false)
	corridor(k, hw + T, -8.0, 25.0, -8.0, F1, 3.6)
	room(k, "동쪽 문장의 방", 33.0, -10.0, F1, 14.0, 12.0, [["w", 2.0]], 8.0, stone)
	var c_high := k.device("crest", "", 37.0, -13.0, F1)
	c_high.triggered.connect(func(): wl.crest(2))
	k.signpost(37.0, -13.0, F1 + 3.0, "문장 · 높게", Color(0.6, 0.9, 1.0))
	k.chest(29.0, -14.0, F1, "flask")
	k.mob(0, 33.0, -8.0, F1)
	k.vent("steam", 33.0, -12.0, F1, 3.0, 0.0, 1.0)
	# ── 2층 동쪽 발코니 → 보스 문 → 보스 구역 ──
	corridor(k, hw + T, 0.0, 46.2, 0.0, F2, 3.6)
	door(k, "boss", "d0_boss", 24.0, 0.0, F2, false)
	k.cue(22.0, 0.0, F2, Color(0.7, 0.5, 1.0))
	var arena := boss_room(k, 58.0, F2)
	return {"arena": arena, "top": F2, "arrival": Vector3(-40.0, 0.2, 2.0), "exit": Vector3(-46.0, 0.0, -2.5)}


# ================================================================ 아직 짓지 않은 던전: 임시 (입구 → 보스 구역)

static func _simple(k: Kit) -> Dictionary:
	var F := 0.0
	room(k, "입구", -20.0, 0.0, F, 14.0, 12.0, [["e", 0.0]], 6.0)
	corridor(k, -12.7, 0.0, 10.0, 0.0, F)
	var arena := boss_room(k, 22.0, F)
	return {"arena": arena, "top": F, "arrival": Vector3(-18.0, 0.2, 2.0), "exit": Vector3(-24.0, 0.0, -2.5)}


# ================================================================ 2 화력 → 불의 신전 (시간의 오카리나)
## 3층 용광로 홀(1층 0 / 2층 5 / 3층 10): 가운데 용암 구덩이, 분화로 오르내리는 발판, 2층 다리, 꼭대기의 큰 기둥.
## 스위치로 여는 감옥방 두 곳에 작은 열쇠. 꼭대기 녹슨 스위치를 치면 큰 기둥이 1층까지 내려가는 승강기가 된다.
## 진행: 분화 발판 → 2층 동쪽(지도·밸브 A → 감옥 A) → 감옥 A 열쇠 → 2층 서쪽 잠긴 문 → 불기둥 복도(밸브 B → 감옥 B)
##       → 감옥 B 열쇠 → 분화 발판으로 3층 → 잠긴 문 → 불꽃 무희 → 보스 열쇠 → 녹슨 스위치 → 기둥 타고 1층 → 보스 문

static func _fire(k: Kit) -> Dictionary:
	var stone := Color(0.42, 0.3, 0.26)
	var dark := Color(0.26, 0.18, 0.16)
	var F0 := 0.0
	var F1 := 5.0
	var F2 := 10.0
	var hw := 16.0
	room(k, "입구", -40.0, 0.0, F0, 14.0, 12.0, [["e", 0.0]], 7.0, stone)
	k.signpost(-40.0, -3.5, 2.4, "불의 신전\n갇힌 열쇠는 스위치로 풀린다", Color(1.0, 0.7, 0.4))
	corridor(k, -32.7, 0.0, -hw - T, 0.0, F0)
	# ── 용광로 홀 ──
	k.slab(0.0, -9.5, F0, 32.0, 13.0, 2.0, stone)
	k.slab(0.0, 11.5, F0, 32.0, 9.0, 2.0, stone)
	k.slab(-10.5, 2.0, F0, 11.0, 10.0, 2.0, stone)
	k.slab(10.5, 2.0, F0, 11.0, 10.0, 2.0, stone)
	k.slab(0.0, 2.0, F0 - 2.0, 10.0, 10.0, 1.0, dark)
	k.lava(0.0, 2.0, F0 - 0.9, 10.0, 10.0)
	k.rooms.append({"rect": Rect2(-hw, -hw, hw * 2.0, hw * 2.0), "y": F0, "name": "용광로 홀"})
	k.slab(-13.5, 0.0, F1, 5.0, 32.0, 1.0, stone.lightened(0.08))     # 2층 서쪽
	k.slab(13.5, -7.0, F1, 5.0, 18.0, 1.0, stone.lightened(0.08))     # 2층 동쪽
	k.slab(0.0, 0.0, F1, 22.0, 3.0, 1.0, stone.lightened(0.12))       # 2층 다리 (용암 위)
	k.stairs(13.5, 2.0, F1, 13.5, 12.0, F0, 4.0)                       # 2층 동쪽 → 1층 계단
	k.slab(0.0, -14.0, F2, 32.0, 4.0, 1.0, stone.lightened(0.15))     # 3층 북쪽
	var top_y := F2 + 7.0
	wall(k, -hw - T * 0.5, -hw - T * 0.5, hw + T * 0.5, -hw - T * 0.5, F0 - 2.0, top_y, [[hw + T * 0.5 - 8.0, F2, F2 + DOOR_H, DOOR_W]], dark)
	wall(k, -hw - T * 0.5, -hw - T, -hw - T * 0.5, hw + T, F0 - 2.0, top_y,
		[[hw + T, F0, F0 + DOOR_H, DOOR_W], [hw + T + 10.0, F0, F0 + DOOR_H, DOOR_W], [hw + T - 8.0, F1, F1 + DOOR_H, DOOR_W]], dark)
	wall(k, hw + T * 0.5, -hw - T, hw + T * 0.5, hw + T, F0 - 2.0, top_y,
		[[hw + T, F0, F0 + DOOR_H, DOOR_W], [hw + T + 14.0, F0, F0 + DOOR_H, DOOR_W]], dark)
	wall(k, -hw - T, hw + T * 0.5, hw + T, hw + T * 0.5, F0 - 2.0, F0 + 0.6, [], k.shade(0.2))
	for yy in [F0, F0 + 7.0, F0 + 14.0]:
		k._invisible_wall(0.0, hw + T * 0.5, yy, hw * 2.0 + T * 2.0, T)
	for p in [[-13.0, -12.0, F0], [13.0, 12.0, F0], [-13.5, -10.0, F1], [13.5, -12.0, F1], [-8.0, -14.0, F2], [8.0, -14.0, F2]]:
		k.path_light(p[0], p[1], p[2], 13.0)
	# 분화 발판 (아래에서 김이 오르며 오르내린다): 1층 → 2층 서쪽, 2층 동쪽 → 3층
	k.lift(-9.5, 10.0, F0 + 0.5, -9.5, 10.0, F1, Vector3(3.0, 0.5, 3.0), 2.2, 1.6, 0.0)
	k.lift(9.5, -10.4, F1, 9.5, -10.4, F2, Vector3(3.0, 0.5, 3.0), 2.2, 1.6, 1.0)
	k.vent("steam", -9.5, 13.4, F0, 3.0, 0.0, 0.8)
	# 큰 기둥 머리: 녹슨 스위치를 치면 1층까지 내려가는 하강 전용 승강기가 된다
	k.lift(0.0, -9.6, F2, 0.0, -9.6, F0 + 0.5, Vector3(4.0, 0.5, 4.0), 3.2, 1.2, 0.0, "down", "d1_pillar", "enable")
	k.deco(k.cyl(1.6, 1.6, F2 - F0 - 1.0, 10), 0.0, -9.6, F0 + (F2 - F0) * 0.5 - 0.5, k.mat(dark.lightened(0.1), false))
	k.device("pump", "d1_pillar", 4.5, -14.0, F2)
	k.signpost(4.5, -14.0, F2 + 2.6, "녹슨 스위치", Color(1.0, 0.7, 0.4))
	# ── 2층 동쪽: 지도 + 밸브 A (감옥 A 빗장) ──
	k.chest(13.5, -14.0, F1, "map")
	k.device("valve", "d1_va", 13.5, -4.0, F1)
	k.mob(0, 13.5, -9.0, F1)
	# ── 감옥 A (1층 서쪽 벽 너머) ──
	door(k, "bars", "d1_va", -hw - T * 0.5, 10.0, F0, false)
	corridor(k, -hw - T, 10.0, -19.0, 10.0, F0, 3.2, 3.6)
	room(k, "감옥 A", -22.3, 10.0, F0, 6.0, 6.0, [["e", 0.0]], 4.0, dark, false)
	k.chest(-23.5, 10.0, F0, "key")
	# ── 2층 서쪽 잠긴 문 → 불기둥 복도 (밸브 B → 감옥 B) + 균열 벽 너머 하트 ──
	door(k, "key", "d1_w1", -hw - T * 0.5, -8.0, F1, false)
	corridor(k, -hw - T, -8.0, -28.0, -8.0, F1, 3.6)
	room(k, "불기둥 복도", -35.0, -8.0, F1, 14.0, 10.0, [["e", 0.0], ["n", -4.0]], 6.0, stone)
	for v in [[-31.0, -8.0, 0.0], [-34.5, -5.5, 0.9], [-34.5, -10.5, 1.8], [-38.0, -8.0, 0.4]]:
		k.vent("fire", v[0], v[1], F1, 2.8, v[2], 1.1)
	k.device("valve", "d1_vb", -40.5, -11.5, F1)
	k.mob(1, -36.0, -8.0, F1)
	k.device("breakable", "d1_crack", -39.0, -13.3, F1)
	k.path(-39.0, -12.8, -39.0, -14.4, F1, 3.2, stone)
	room(k, "숨은 칸", -39.0, -16.2, F1, 4.0, 4.0, [["s", 0.0]], 4.0, dark, false)
	k.chest(-39.0, -16.6, F1, "hp")
	k.cue(-39.0, -15.0, F1, Color(1.0, 0.74, 0.25), "fire")
	# ── 감옥 B (1층 동쪽 벽 너머) ──
	door(k, "bars", "d1_vb", hw + T * 0.5, 14.0, F0, false)
	corridor(k, hw + T, 14.0, 19.0, 14.0, F0, 3.2, 3.6)
	room(k, "감옥 B", 22.3, 14.0, F0, 6.0, 6.0, [["w", 0.0]], 4.0, dark, false)
	k.chest(23.5, 14.0, F0, "key")
	# ── 3층 잠긴 문 → 불꽃 무희 (중간 보스) → 보스 열쇠 ──
	door(k, "key", "d1_f2", -8.0, -hw - T * 0.5, F2, true)
	corridor(k, -8.0, -hw - T, -8.0, -24.3, F2, 3.6)
	room(k, "불꽃 무희의 방", -8.0, -31.0, F2, 14.0, 12.0, [["s", 0.0]], 6.0, dark)
	var mb := elite(k, 2, -8.0, -31.0, F2, "불꽃 무희")
	var mg := k.mob(1, -4.0, -29.0, F2)
	clear_room(k, "d1_mb", [mb, mg])
	wall(k, -15.0, -34.4, -1.0, -34.4, F2, F2 + 3.6, [[7.0, F2, F2 + DOOR_H, DOOR_W]], stone)
	door(k, "bars", "d1_mb", -8.0, -34.4, F2, true)
	k.chest(-8.0, -36.0, F2, "bosskey")
	# ── 1층 동쪽 보스 문 → 보스 구역 ──
	door(k, "boss", "d1_boss", 20.0, 0.0, F0, false)
	corridor(k, hw + T, 0.0, 34.2, 0.0, F0, 3.6)
	var arena := boss_room(k, 46.0, F0)
	var sol := [
		["tp", Vector3(-38.0, 0.0, 2.0)],
		["climb", Vector3(-30.0, 0.0, 0.0)],
		["climb", Vector3(-14.0, 0.0, 0.0)],
		["climb", Vector3(-11.0, 0.0, 6.0)],
		["ride", Vector3(-9.5, 0.0, 10.0), F1, 9.0],
		["climb", Vector3(-13.5, F1, 8.0)],
		["climb", Vector3(-13.5, F1, 0.0)],
		["climb", Vector3(-6.0, F1, 0.0)],
		["climb", Vector3(13.5, F1, -1.0)],
		["climb", Vector3(13.5, F1, -12.5)],
		["int", Vector3(13.5, F1, -14.0)], ["expect", "map"],
		["hit", "valve", Vector3(13.5, F1, -4.0)], ["wait", 1.2], ["expect", "gate_open", "d1_va"],
		["climb", Vector3(13.5, F0, 13.6), 12.0],
		["climb", Vector3(-14.0, F0, 13.0), 14.0],
		["climb", Vector3(-15.0, F0, 10.0)],
		["climb", Vector3(-22.0, F0, 10.0)],
		["int", Vector3(-23.5, F0, 10.0)], ["expect", "key", 1],
		["climb", Vector3(-15.0, F0, 10.0)],
		["climb", Vector3(-11.0, F0, 6.0)],
		["ride", Vector3(-9.5, 0.0, 10.0), F1, 9.0],
		["climb", Vector3(-13.5, F1, 9.0)],
		["climb", Vector3(-13.5, F1, -6.0), 12.0],
		["int", Vector3(-hw - T * 0.5, F1, -8.0)], ["expect", "gate_open", "d1_w1"], ["expect", "key", 0],
		["climb", Vector3(-30.0, F1, -8.0), 12.0],
		["hit", "valve", Vector3(-40.5, F1, -11.5)], ["wait", 1.2], ["expect", "gate_open", "d1_vb"],
		["hit", "breakable", Vector3(-39.0, F1, -13.3)], ["wait", 0.6], ["hit", "breakable", Vector3(-39.0, F1, -13.3)], ["wait", 1.0], ["hit", "breakable", Vector3(-39.0, F1, -13.3)], ["wait", 0.8],
		["tp", Vector3(-39.0, F1, -15.6)], ["int", Vector3(-39.0, F1, -16.6)],
		["tp", Vector3(-13.5, F1, -8.0)],
		["climb", Vector3(-13.5, F1, 0.0)],
		["climb", Vector3(-6.0, F1, 0.0)],
		["climb", Vector3(13.5, F1, 0.0)],
		["climb", Vector3(13.5, F0, 13.6), 12.0],
		["climb", Vector3(15.0, F0, 14.0)],
		["climb", Vector3(22.0, F0, 14.0)],
		["int", Vector3(23.5, F0, 14.0)], ["expect", "key", 1],
		["climb", Vector3(15.0, F0, 14.0)],
		["climb", Vector3(13.5, F0, 13.6)],
		["climb", Vector3(13.5, F1, 1.0), 14.0],
		["ride", Vector3(9.5, F1, -10.4), F2, 9.0],
		["climb", Vector3(9.5, F2, -13.8)],
		["climb", Vector3(-8.0, F2, -14.0)],
		["int", Vector3(-8.0, F2, -hw - T * 0.5)], ["expect", "gate_open", "d1_f2"],
		["climb", Vector3(-8.0, F2, -27.0), 12.0],
		["kill", Vector3(-8.0, F2, -31.0), 9.0], ["expect", "opened", "d1_mb"],
		["climb", Vector3(-8.0, F2, -35.6), 10.0],
		["int", Vector3(-8.0, F2, -36.0)], ["expect", "bkey"],
		["climb", Vector3(-8.0, F2, -14.0), 12.0],
		["hit", "pump", Vector3(4.5, F2, -14.0)], ["wait", 1.0], ["expect", "opened", "d1_pillar"],
		["ride", Vector3(0.0, F2, -9.6), F0 + 0.5, 10.0],
		["climb", Vector3(15.0, F0, 0.0), 12.0],
		["int", Vector3(20.0, F0, 0.0)], ["expect", "gate_open", "d1_boss"],
		["climb", Vector3(44.0, F0, 0.0), 14.0], ["wait", 0.6], ["expect", "boss"],
	]
	return {"arena": arena, "top": F0, "arrival": Vector3(-38.0, 0.2, 2.0), "exit": Vector3(-44.0, 0.0, -2.5), "solution": sol}


# ================================================================ 3 풍력 → 바람의 신전 (바람의 지휘봉)
## 큰 수직 홀(지하 0 / 1층 6 / 2층 12). 바닥 한가운데의 거대한 환풍기가 주기적으로 돌며 꼭대기까지 띄워 준다.
## 처음엔 멈춰 있다 → 지하 북쪽 방의 로터로 다시 돌린다. 풍향 로터는 바람 복도의 바람 방향을 뒤집는다:
## 맞바람이면 틈을 못 건너고, 뒷바람을 받고 뛰면 7m 틈을 건넌다 (건너편 로터로 다시 뒤집어 돌아온다).
## 진행: 1층 서쪽 → 지하(한쪽 낙하) → 로터의 방(정리 → 환풍기 + 열쇠) → 환풍기로 2층(지도) → 잠긴 문 → 풍향탑 로터
##       → 2층 동쪽 계단으로 1층 동쪽 → 바람 복도(뒷바람 도약 → 열쇠) → 되돌아와 지하 동쪽 잠긴 문 → 바람 수호자 → 보스 열쇠
##       → 환풍기 → 2층 동쪽 보스 문

static func _wind(k: Kit) -> Dictionary:
	var stone := Color(0.5, 0.52, 0.48)
	var dark := Color(0.3, 0.33, 0.3)
	var B := 0.0
	var F1 := 6.0
	var F2 := 12.0
	var hw := 15.0
	room(k, "입구", -40.0, 0.0, F1, 14.0, 12.0, [["e", 0.0]], 7.0, stone)
	k.signpost(-40.0, -3.5, F1 + 2.4, "바람의 신전\n멈춘 환풍기를 다시 돌려라", Color(0.8, 0.95, 1.0))
	corridor(k, -32.7, 0.0, -hw - T, 0.0, F1)
	# ── 큰 수직 홀 ──
	k.slab(0.0, 0.0, B, hw * 2.0, hw * 2.0, 2.0, dark)
	k.rooms.append({"rect": Rect2(-hw, -hw, hw * 2.0, hw * 2.0), "y": B, "name": "환풍기 홀"})
	k.slab(-12.5, 0.0, F1, 5.0, 30.0, 6.0, stone)                    # 1층 서쪽 (꽉 찬 턱)
	k.slab(12.5, 0.0, F1, 5.0, 30.0, 1.0, stone)                     # 1층 동쪽 (발코니, 아래로 지하 문)
	k.slab(0.0, -13.0, F2, 30.0, 4.0, 1.0, stone.lightened(0.1))     # 2층 북쪽
	k.slab(13.0, -3.5, F2, 4.0, 15.0, 1.0, stone.lightened(0.1))     # 2층 동쪽
	k.stairs(-12.5, -3.0, F1, -12.5, -10.9, F2, 4.0)                  # 1층 서 ↔ 2층
	k.stairs(13.0, 4.0, F2, 13.0, 14.0, F1, 3.6)                      # 2층 동 ↔ 1층 동
	k.slab(-8.5, 8.0, B + 3.0, 3.0, 3.0, 3.0, stone)                 # 1층 서 → 지하 한쪽 낙하 턱
	k.slab(8.5, 2.0, B + 3.0, 3.0, 3.0, 3.0, stone)                  # 1층 동 → 지하 한쪽 낙하 턱
	var top_y := F2 + 8.0
	wall(k, -hw - T * 0.5, -hw - T * 0.5, hw + T * 0.5, -hw - T * 0.5, B - 2.0, top_y,
		[[hw + T * 0.5 - 6.0, B, B + DOOR_H, DOOR_W], [hw + T * 0.5 + 6.0, F2, F2 + DOOR_H, DOOR_W]], dark)
	wall(k, -hw - T * 0.5, -hw - T, -hw - T * 0.5, hw + T, B - 2.0, top_y, [[hw + T, F1, F1 + DOOR_H, DOOR_W]], dark)
	wall(k, hw + T * 0.5, -hw - T, hw + T * 0.5, hw + T, B - 2.0, top_y,
		[[hw + T - 8.0, F1, F1 + DOOR_H, DOOR_W], [hw + T + 8.0, B, B + DOOR_H, DOOR_W], [hw + T, F2, F2 + DOOR_H, DOOR_W]], dark)
	wall(k, -hw - T, hw + T * 0.5, hw + T, hw + T * 0.5, B - 2.0, B + 0.6, [], k.shade(0.2))
	for yy in [B, B + 7.0, B + 14.0]:
		k._invisible_wall(0.0, hw + T * 0.5, yy, hw * 2.0 + T * 2.0, T)
	for p in [[-12.0, -12.0, F1], [12.0, 12.0, F1], [-8.0, -13.0, F2], [8.0, -13.0, F2], [6.0, 6.0, B], [-6.0, -6.0, B]]:
		k.path_light(p[0], p[1], p[2], 13.0)
	# 거대한 환풍기 (멈춰 있다가 로터로 돈다: 4초 불고 3초 쉰다)
	var fan := k.updraft(0.0, 0.0, B, 2.6, 15.5, 0.0)
	fan.set("cycle", 7.0)
	fan.set("on_time", 4.0)
	var blades := Node3D.new()
	blades.set_script(preload("res://scripts/gimmicks/spinner.gd"))
	blades.set("speed", 0.0)
	blades.position = Vector3(0.0, B + 0.2, 0.0)
	k.world.add_child(blades)
	for bi in 4:
		var bl := MeshInstance3D.new()
		bl.mesh = k.box_mesh(Vector3(4.6, 0.12, 0.7))
		bl.rotation.y = PI * 0.25 * bi
		bl.material_override = k.mat(Color(0.6, 0.62, 0.6), false)
		blades.add_child(bl)
	PuzzleLink.listen("d2_fan", func(st: int, _i: bool):
		if is_instance_valid(fan):
			fan.set("lift", 11.0 if st % 2 == 1 else 0.0)
		if is_instance_valid(blades):
			blades.set("speed", 6.0 if st % 2 == 1 else 0.0))
	# 환풍기 기둥 꼭대기 옆의 숨은 칸 (떠오르며 옆으로 흘러가야 닿는다)
	k.slab(0.0, -7.5, 14.5, 4.0, 3.0, 1.0, stone.lightened(0.15))
	k.chest(0.0, -7.6, 14.5, "hp")
	k.cue(0.0, -7.6, 14.5, Color(0.8, 0.95, 1.0), "gust")
	k.chest(-10.0, -13.4, F2, "map")
	k.mob(0, -12.0, 6.0, F1)
	# ── 지하 북쪽: 로터의 방 (정리 → 환풍기 로터 + 열쇠) ──
	corridor(k, -6.0, -hw - T, -6.0, -21.3, B, 3.6)
	room(k, "로터의 방", -6.0, -27.0, B, 14.0, 10.0, [["s", 0.0]], 6.0, stone)
	var r1 := k.mob(1, -9.0, -27.0, B)
	var r2 := k.mob(0, -3.0, -26.0, B)
	clear_room(k, "d2_rot1", [r1, r2])
	wall(k, -13.0, -29.4, 1.0, -29.4, B, B + 3.6, [[7.0, B, B + DOOR_H, DOOR_W]], stone)
	door(k, "bars", "d2_rot1", -6.0, -29.4, B, true)
	k.device("rotor", "d2_fan", -9.5, -31.0, B)
	k.chest(-2.5, -31.0, B, "key")
	# ── 2층 북쪽 잠긴 문 → 풍향탑 (풍향 로터) ──
	door(k, "key", "d2_f2", 6.0, -hw - T * 0.5, F2, true)
	corridor(k, 6.0, -hw - T, 6.0, -21.3, F2, 3.6)
	room(k, "풍향탑", 6.0, -27.0, F2, 14.0, 10.0, [["s", 0.0]], 6.0, stone)
	k.device("rotor", "d2_wind", 9.0, -29.0, F2)
	k.signpost(9.0, -29.0, F2 + 2.6, "풍향 로터", Color(0.8, 0.95, 1.0))
	k.mob(1, 3.0, -27.0, F2)
	# ── 1층 동쪽 → 바람 복도: 7m 틈 + 바람 (로터가 방향을 정한다) ──
	corridor(k, hw + T, -8.0, 19.4, -8.0, F1, 3.6)
	room(k, "바람 복도", 30.5, -8.0, F1, 22.0, 10.0, [["w", 0.0]], 6.0, stone, true, false)
	k.slab(23.25, -8.0, F1, 8.5, 10.0, 2.0, stone)
	k.slab(37.75, -8.0, F1, 7.5, 10.0, 2.0, stone)
	var gust := k.wind(30.0, -8.0, F1, 11.0, 4.5, 4.0, -6.0, 0.0, 0.0, 1.0, 0.0)
	PuzzleLink.listen("d2_wind", func(st: int, _i: bool):
		if is_instance_valid(gust):
			var v := 6.0 if st % 2 == 1 else -6.0
			gust.set("push", Vector3(v, 0, 0))
			var sk = gust.get("streaks")
			if sk != null and is_instance_valid(sk):
				(sk as CPUParticles3D).direction = Vector3(signf(v), 0, 0))
	k.chest(39.5, -11.0, F1, "key")
	k.device("rotor", "d2_wind", 40.0, -5.0, F1)
	k.cue(39.5, -11.0, F1, Color(0.8, 0.95, 1.0), "gust")
	# ── 지하 동쪽 잠긴 문 → 바람 수호자 (중간 보스) → 보스 열쇠 ──
	door(k, "key", "d2_b1", hw + T * 0.5, 8.0, B, false)
	corridor(k, hw + T, 8.0, 20.4, 8.0, B, 3.6)
	room(k, "바람 수호자의 방", 28.0, 8.0, B, 14.0, 12.0, [["w", 0.0]], 6.0, dark)
	var mb := elite(k, 2, 27.0, 8.0, B, "바람 수호자")
	var mg := k.mob(1, 25.0, 11.0, B)
	clear_room(k, "d2_mb", [mb, mg])
	wall(k, 31.4, 2.0, 31.4, 14.0, B, B + 3.6, [[6.0, B, B + DOOR_H, DOOR_W]], stone)
	door(k, "bars", "d2_mb", 31.4, 8.0, B, false)
	k.chest(33.5, 8.0, B, "bosskey")
	# ── 2층 동쪽 보스 문 → 보스 구역 ──
	door(k, "boss", "d2_boss", 20.0, 0.0, F2, false)
	corridor(k, hw + T, 0.0, 44.2, 0.0, F2, 3.6)
	var arena := boss_room(k, 56.0, F2)
	var sol := [
		["tp", Vector3(-38.0, F1, 2.0)], ["climb", Vector3(-30.0, F1, 0.0)], ["climb", Vector3(-12.0, F1, 0.0)],
		["climb", Vector3(-12.0, F1, 8.0)], ["climb", Vector3(-8.5, B + 3.0, 8.0)], ["climb", Vector3(-5.0, B, 8.0)],
		["climb", Vector3(-6.0, B, -12.0)], ["climb", Vector3(-6.0, B, -24.0)],
		["kill", Vector3(-6.0, B, -27.0), 8.0], ["expect", "opened", "d2_rot1"],
		["climb", Vector3(-6.0, B, -30.5)], ["hit", "rotor", Vector3(-9.5, B, -31.0)], ["wait", 0.8], ["expect", "opened", "d2_fan"],
		["int", Vector3(-2.5, B, -31.0)], ["expect", "key", 1],
		["climb", Vector3(-6.0, B, -12.0)], ["climb", Vector3(0.0, B, 0.0)], ["expect", "above", 9.0],
		["climb", Vector3(0.0, F2, -12.5), 6.0],
		["climb", Vector3(-10.0, F2, -12.8)], ["int", Vector3(-10.0, F2, -13.4)], ["expect", "map"],
		["climb", Vector3(6.0, F2, -13.0)], ["int", Vector3(6.0, F2, -hw - T * 0.5)], ["expect", "gate_open", "d2_f2"],
		["climb", Vector3(6.0, F2, -24.0)], ["kill", Vector3(6.0, F2, -27.0), 8.0],
		["hit", "rotor", Vector3(9.0, F2, -29.0)], ["wait", 0.8], ["expect", "opened", "d2_wind"],
		["climb", Vector3(6.0, F2, -13.0)], ["climb", Vector3(13.0, F2, -10.0)], ["climb", Vector3(13.0, F2, 3.0)],
		["climb", Vector3(13.0, F1 + 1.2, 13.4), 12.0], ["climb", Vector3(10.6, F1, 14.4)], ["climb", Vector3(11.0, F1, -8.0), 12.0],
		["climb", Vector3(19.0, F1, -8.0)], ["climb", Vector3(25.5, F1, -8.0)],
		["leap", Vector3(36.5, F1, -8.0), Vector3(27.0, F1, -8.0)],
		["climb", Vector3(39.0, F1, -10.0)], ["int", Vector3(39.5, F1, -11.0)], ["expect", "key", 1],
		["hit", "rotor", Vector3(40.0, F1, -5.0)], ["wait", 0.8],
		["climb", Vector3(35.0, F1, -8.0)], ["leap", Vector3(24.0, F1, -8.0), Vector3(34.3, F1, -8.0)],
		["climb", Vector3(13.0, F1, -8.0)], ["climb", Vector3(9.0, B + 3.0, 2.0)], ["climb", Vector3(5.0, B, 3.0)],
		["climb", Vector3(13.0, B, 8.0)], ["int", Vector3(hw + T * 0.5, B, 8.0)], ["expect", "gate_open", "d2_b1"],
		["climb", Vector3(23.0, B, 8.0)], ["kill", Vector3(27.0, B, 8.0), 9.0], ["expect", "opened", "d2_mb"],
		["climb", Vector3(33.0, B, 8.0)], ["int", Vector3(33.5, B, 8.0)], ["expect", "bkey"],
		["climb", Vector3(13.0, B, 8.0)], ["climb", Vector3(0.0, B, 0.0)], ["expect", "above", 9.0],
		["climb", Vector3(0.0, F2, -12.5), 6.0], ["climb", Vector3(6.0, F2, -13.0)], ["climb", Vector3(13.0, F2, -10.0)], ["climb", Vector3(13.0, F2, -2.0)],
		["int", Vector3(20.0, F2, 0.0)], ["expect", "gate_open", "d2_boss"],
		["climb", Vector3(13.0, F2, 0.0)], ["climb", Vector3(54.0, F2, 0.0), 18.0], ["wait", 0.6], ["expect", "boss"],
	]
	return {"arena": arena, "top": F2, "arrival": Vector3(-38.0, F1 + 0.2, 2.0), "exit": Vector3(-44.0, F1, -2.5), "solution": sol}


# ================================================================ 4 태양광 → 영혼의 신전 (시간의 오카리나)
## 빛줄기를 거울로 꺾어 태양 스위치를 비춘다. 비추면 상자가 나타나고(작은 열쇠), 마지막 태양 스위치는
## 거상 뒤의 승강기를 움직여 아래층 보스 문으로 내려간다.
## 진행: 홀 거울(열쇠 1) → 잠긴 동쪽 문 → 거울의 방(거울 둘 → 열쇠 2) → 2층 서쪽 잠긴 문 → 철갑 기사 → 보스 열쇠
##       → 2층 북쪽 거울 → 해의 승강기 → 지하 보스 문

static func _sun(k: Kit, x: float, z: float, y: float, id: String, mirrors: Array, sx: float, sz: float, dx: float, dz: float) -> Node3D:
	var rc := k.device("receiver", id, x, z, y)
	var bm := k.mirror_beam(sx, sz, y, dx, dz, mirrors, [rc])
	bm.set("max_len", 48.0)
	rc.connect("triggered", func(): PuzzleLink.fire(id, 1))
	if Game.opened.has(id):
		PuzzleLink.fire(id, 1)
	# 햇살이 드는 창 (광원)
	k.deco(k.box_mesh(Vector3(0.3, 1.6, 1.6)), sx, sz, y + 1.4, Art.glow_material(Color(1.0, 0.92, 0.65), 2.4))
	return rc


static func _spirit(k: Kit) -> Dictionary:
	var stone := Color(0.55, 0.45, 0.34)
	var dark := Color(0.34, 0.27, 0.2)
	var F0 := 0.0
	var F1 := 6.0
	var B := -6.0
	var hw := 15.0
	room(k, "입구", -40.0, 0.0, F0, 14.0, 12.0, [["e", 0.0]], 4.0, stone)
	k.signpost(-40.0, -3.5, 2.4, "영혼의 신전\n빛을 거울로 꺾어 해의 문양을 비춰라", Color(1.0, 0.9, 0.6))
	corridor(k, -32.7, 0.0, -hw - T, 0.0, F0)
	# ── 거상의 홀 ──
	k.slab(0.0, 0.0, F0, hw * 2.0, hw * 2.0, 2.0, stone)
	k.rooms.append({"rect": Rect2(-hw, -hw, hw * 2.0, hw * 2.0), "y": F0, "name": "거상의 홀"})
	k.slab(-12.5, -6.5, F1, 5.0, 17.0, 1.0, stone.lightened(0.08))   # 2층 서쪽
	k.slab(0.0, -13.0, F1, 30.0, 4.0, 1.0, stone.lightened(0.12))    # 2층 북쪽
	k.stairs(-12.5, 12.0, F0, -12.5, 2.1, F1, 4.0)
	var top_y := F1 + 9.0
	wall(k, -hw - T * 0.5, -hw - T * 0.5, hw + T * 0.5, -hw - T * 0.5, F0 - 2.0, top_y, [[hw + T * 0.5 + 6.0, F1, F1 + DOOR_H, DOOR_W]], dark)
	wall(k, -hw - T * 0.5, -hw - T, -hw - T * 0.5, hw + T, F0 - 2.0, top_y,
		[[hw + T, F0, F0 + DOOR_H, DOOR_W], [hw + T - 6.0, F1, F1 + DOOR_H, DOOR_W]], dark)
	wall(k, hw + T * 0.5, -hw - T, hw + T * 0.5, hw + T, F0 - 2.0, top_y, [[hw + T + 6.0, F0, F0 + DOOR_H, DOOR_W]], dark)
	wall(k, -hw - T, hw + T * 0.5, hw + T, hw + T * 0.5, F0 - 2.0, F0 + 0.6, [], k.shade(0.2))
	for yy in [F0, F0 + 7.0]:
		k._invisible_wall(0.0, hw + T * 0.5, yy, hw * 2.0 + T * 2.0, T)
	for p in [[-12.0, 12.0, F0], [12.0, -10.0, F0], [-12.0, -12.0, F1], [12.0, -13.0, F1]]:
		k.path_light(p[0], p[1], p[2], 13.0)
	# 거상 (뒤쪽 벽에 기댄 큰 석상)
	k.deco(k.box_mesh(Vector3(6.0, 5.0, 2.0)), 0.0, -14.0, F0 + 2.5, k.mat(stone.lightened(0.15), false))
	k.deco(k.box_mesh(Vector3(3.0, 3.0, 2.4)), 0.0, -14.0, F1 + 2.5, k.mat(stone.lightened(0.2), false))
	k.deco(k.box_mesh(Vector3(0.6, 0.6, 0.2)), -0.8, -12.75, F1 + 3.0, Art.glow_material(Color(1.0, 0.85, 0.5), 1.2))
	k.deco(k.box_mesh(Vector3(0.6, 0.6, 0.2)), 0.8, -12.75, F1 + 3.0, Art.glow_material(Color(1.0, 0.85, 0.5), 1.2))
	# 해 문양 1: 창 → 거울 → 문양 → 상자(열쇠 1)
	var m1 := k.device("mirror", "", -3.0, -6.0, F0, 0)
	_sun(k, -3.0, -11.0, F0, "d3_s1", [m1], -14.2, -6.0, 1.0, 0.0)
	k.chest(-7.0, -10.0, F0, "key", 0, "d3_s1")
	k.mob(0, 6.0, 4.0, F0)
	# ── 동쪽 잠긴 문 → 거울의 방 (거울 둘 → 열쇠 2) ──
	door(k, "key", "d3_e1", hw + T * 0.5, 6.0, F0, false)
	corridor(k, hw + T, 6.0, 21.4, 6.0, F0, 3.6)
	room(k, "거울의 방", 30.0, 6.0, F0, 16.0, 14.0, [["w", 0.0]], 6.0, stone)
	var m2a := k.device("mirror", "", 34.0, 0.0, F0, 1)
	var m2b := k.device("mirror", "", 34.0, 10.0, F0, 0)
	_sun(k, 25.0, 10.0, F0, "d3_s2", [m2a, m2b], 22.6, 0.0, 1.0, 0.0)
	k.chest(36.5, 11.5, F0, "key", 0, "d3_s2")
	k.mob(1, 28.0, 4.0, F0)
	# 두 문양이 다 빛나면 홀 가운데에 상자 (하트)
	both("d3_s1", "d3_s2", "d3_s12")
	k.chest(0.0, 4.0, F0, "hp", 0, "d3_s12")
	# ── 2층 서쪽 잠긴 문 → 철갑 기사 (중간 보스) → 보스 열쇠 ──
	door(k, "key", "d3_w1", -hw - T * 0.5, -6.0, F1, false)
	corridor(k, -hw - T, -6.0, -24.4, -6.0, F1, 3.6)
	room(k, "철갑 기사의 방", -32.0, -6.0, F1, 14.0, 12.0, [["e", 0.0]], 6.0, dark)
	var mb := elite(k, 2, -31.0, -6.0, F1, "철갑 기사")
	var mg := k.mob(1, -28.0, -3.0, F1)
	clear_room(k, "d3_mb", [mb, mg])
	wall(k, -35.4, -12.0, -35.4, 0.0, F1, F1 + 3.6, [[6.0, F1, F1 + DOOR_H, DOOR_W]], stone)
	door(k, "bars", "d3_mb", -35.4, -6.0, F1, false)
	k.chest(-37.5, -6.0, F1, "bosskey")
	k.chest(-8.0, -13.4, F1, "map")
	# ── 마지막 해 문양: 2층 북쪽 거울 → 북쪽 방의 문양 → 해의 승강기 (하강 전용) → 지하 보스 문 ──
	var m3 := k.device("mirror", "", 6.0, -12.5, F1, 0)
	room(k, "해의 승강기", 6.0, -23.0, F1, 10.0, 12.0, [["s", 0.0]], 6.0, stone, true, false)
	k.slab(6.0, -16.0, F1, DOOR_W + 0.4, 1.8, 1.0, stone)      # 홀 문턱 ↔ 방 문턱 사이
	k.slab(6.0, -27.0, F1, 10.0, 4.0, 2.0, stone)
	k.slab(6.0, -19.0, F1, 10.0, 4.0, 2.0, stone)
	k.slab(2.5, -23.0, F1, 3.0, 4.0, 2.0, stone)
	k.slab(9.5, -23.0, F1, 3.0, 4.0, 2.0, stone)
	_sun(k, 6.0, -28.0, F1, "d3_s3", [m3], -14.2, -12.5, 1.0, 0.0)
	k.lift(6.0, -23.0, F1, 6.0, -23.0, B + 0.5, Vector3(4.0, 0.5, 4.0), 4.0, 1.2, 0.0, "down", "d3_s3", "enable")
	room(k, "해의 아래", 6.0, -23.0, B, 10.0, 12.0, [["e", 0.0]], 6.0, dark)
	door(k, "boss", "d3_boss", 15.0, -23.0, B, false)
	corridor(k, 11.6, -23.0, 22.2, -23.0, B, 3.6)
	var arena := boss_room(k, 34.0, B, -23.0)
	var sol := [
		["tp", Vector3(-38.0, F0, 2.0)], ["climb", Vector3(-30.0, F0, 0.0)], ["climb", Vector3(-13.0, F0, 0.0)],
		["hit", "mirror", Vector3(-3.0, F0, -6.0)], ["wait", 1.2], ["expect", "opened", "d3_s1"],
		["climb", Vector3(-7.0, F0, -8.6)], ["int", Vector3(-7.0, F0, -10.0)], ["expect", "key", 1],
		["climb", Vector3(13.0, F0, 6.0)], ["int", Vector3(hw + T * 0.5, F0, 6.0)], ["expect", "gate_open", "d3_e1"],
		["climb", Vector3(24.0, F0, 6.0)],
		["hit", "mirror", Vector3(34.0, F0, 0.0)], ["hit", "mirror", Vector3(34.0, F0, 10.0)], ["wait", 1.2], ["expect", "opened", "d3_s2"],
		["climb", Vector3(36.0, F0, 10.0)], ["int", Vector3(36.5, F0, 11.5)], ["expect", "key", 1],
		["climb", Vector3(24.0, F0, 6.0)], ["climb", Vector3(13.0, F0, 6.0)], ["wait", 1.0], ["expect", "opened", "d3_s12"],
		["climb", Vector3(0.0, F0, 2.6)], ["int", Vector3(0.0, F0, 4.0)],
		["climb", Vector3(-12.5, F0, 13.6)], ["climb", Vector3(-12.5, F1, 0.0), 12.0], ["climb", Vector3(-12.5, F1, -6.0)],
		["int", Vector3(-hw - T * 0.5, F1, -6.0)], ["expect", "gate_open", "d3_w1"],
		["climb", Vector3(-27.0, F1, -6.0), 12.0], ["kill", Vector3(-32.0, F1, -6.0), 9.0], ["expect", "opened", "d3_mb"],
		["climb", Vector3(-37.0, F1, -6.0)], ["int", Vector3(-37.5, F1, -6.0)], ["expect", "bkey"],
		["climb", Vector3(-12.5, F1, -6.0), 12.0], ["climb", Vector3(-12.5, F1, -13.0)],
		["climb", Vector3(-8.0, F1, -12.2)], ["int", Vector3(-8.0, F1, -13.4)], ["expect", "map"],
		["climb", Vector3(8.5, F1, -14.2)],
		["hit", "mirror", Vector3(6.0, F1, -12.5)], ["wait", 1.2], ["expect", "opened", "d3_s3"], ["climb", Vector3(6.0, F1, -17.5)],
		["ride", Vector3(6.0, F1, -23.0), B + 0.5, 10.0],
		["climb", Vector3(13.0, B, -23.0)], ["int", Vector3(15.0, B, -23.0)], ["expect", "gate_open", "d3_boss"],
		["climb", Vector3(32.0, B, -23.0), 14.0], ["wait", 0.6], ["expect", "boss"],
	]
	return {"arena": arena, "top": B, "arrival": Vector3(-38.0, 0.2, 2.0), "exit": Vector3(-44.0, 0.0, -2.5), "solution": sol}


# ================================================================ 5 원자력 → 채굴 반응로 (스카이워드 소드 라네루 채굴장)
## 방마다 놓인 반응로 돌(시간 이동석처럼)을 치면 그 방이 두 상태로 뒤바뀐다:
## 정지(A) = 방사능 웅덩이·멈춘 승강기·동쪽 셔터 열림 / 가동(B) = 웅덩이 꺼짐·승강기 운행·북쪽 셔터 열림(동쪽은 닫힘).
## 진행: (A) 동쪽 컨베이어실 — 방의 돌로 다리를 세워 열쇠 1 → 홀의 돌로 가동(B) → 북쪽 잠긴 문 → 냉각실(돌로 웅덩이 끄기 → 열쇠 2)
##       → 가동 승강기로 2층 → 잠긴 문 → 보안 로봇 → 보스 열쇠 → 2층 동쪽 보스 문

static func _mining(k: Kit) -> Dictionary:
	var metal := Color(0.42, 0.46, 0.44)
	var dark := Color(0.24, 0.27, 0.26)
	var F0 := 0.0
	var F1 := 6.0
	var hw := 15.0
	room(k, "입구", -40.0, 0.0, F0, 14.0, 12.0, [["e", 0.0]], 7.0, metal)
	k.signpost(-40.0, -3.5, 2.4, "채굴 반응로\n반응로 돌을 치면 방이 바뀐다", Color(0.6, 1.0, 0.6))
	corridor(k, -32.7, 0.0, -hw - T, 0.0, F0)
	# ── 정제실 (홀) ──
	k.slab(0.0, 0.0, F0, hw * 2.0, hw * 2.0, 2.0, metal)
	k.rooms.append({"rect": Rect2(-hw, -hw, hw * 2.0, hw * 2.0), "y": F0, "name": "정제실"})
	k.slab(0.0, -13.0, F1, 30.0, 4.0, 1.0, metal.lightened(0.1))
	var top_y := F1 + 8.0
	wall(k, -hw - T * 0.5, -hw - T * 0.5, hw + T * 0.5, -hw - T * 0.5, F0 - 2.0, top_y,
		[[hw + T * 0.5, F0, F0 + DOOR_H, DOOR_W], [hw + T * 0.5 - 12.0, F1, F1 + DOOR_H, DOOR_W]], dark)
	wall(k, -hw - T * 0.5, -hw - T, -hw - T * 0.5, hw + T, F0 - 2.0, top_y, [[hw + T, F0, F0 + DOOR_H, DOOR_W]], dark)
	wall(k, hw + T * 0.5, -hw - T, hw + T * 0.5, hw + T, F0 - 2.0, top_y,
		[[hw + T + 6.0, F0, F0 + DOOR_H, DOOR_W], [hw + T - 12.0, F1, F1 + DOOR_H, DOOR_W]], dark)
	wall(k, -hw - T, hw + T * 0.5, hw + T, hw + T * 0.5, F0 - 2.0, F0 + 0.6, [], k.shade(0.2))
	k._invisible_wall(0.0, hw + T * 0.5, F0, hw * 2.0 + T * 2.0, T)
	k._invisible_wall(0.0, hw + T * 0.5, F0 + 7.0, hw * 2.0 + T * 2.0, T)
	for p in [[-12.0, 12.0, F0], [12.0, -10.0, F0], [-10.0, -13.0, F1], [10.0, -13.0, F1]]:
		k.path_light(p[0], p[1], p[2], 13.0)
	# 홀의 반응로 돌과 그것이 바꾸는 것들
	k.device("core", "d4_t0", 0.0, 2.0, F0)
	k.signpost(0.0, 2.0, 2.8, "반응로 돌", Color(0.6, 1.0, 0.6))
	k.pool("drain", -8.0, 8.0, F0, 2.2, "d4_t0")
	k.pool("drain", 8.0, 9.0, F0, 1.8, "d4_t0")
	k.shutter("d4_t0", 0.0, -hw - T * 0.5, F0 + DOOR_H, Vector3(DOOR_W, DOOR_H, 0.6), 1, false)     # 북쪽: 가동 때 열림
	k.shutter("d4_t0", hw + T * 0.5, 6.0, F0 + DOOR_H, Vector3(0.6, DOOR_H, DOOR_W), 0, false)      # 동쪽: 정지 때 열림
	k.lift(8.0, -9.4, F0 + 0.5, 8.0, -9.4, F1, Vector3(3.0, 0.5, 3.0), 2.6, 1.5, 0.0, "loop", "d4_t0", "enable")
	k.chest(8.0, -13.4, F1, "map")
	k.mob(0, -6.0, -6.0, F0)
	# ── 동쪽 컨베이어실 (방의 돌: 구덩이 위에 다리가 서고 벨트가 멈춘다) ──
	corridor(k, hw + T, 6.0, 21.4, 6.0, F0, 3.6)
	room(k, "컨베이어실", 31.0, 6.0, F0, 18.0, 10.0, [["w", 0.0]], 6.0, metal, true, false)
	k.slab(25.5, 6.0, F0, 7.0, 10.0, 2.0, metal)
	k.slab(37.0, 6.0, F0, 6.0, 10.0, 2.0, metal)
	var belt := k.belt(25.5, 6.0, F0, 3.5, 4.5, 3.0, 0.0)
	PuzzleLink.listen("d4_t1", func(st: int, _i: bool):
		if is_instance_valid(belt):
			belt.set("push", Vector3.ZERO if st % 2 == 1 else Vector3(3.0, 0, 0)))
	k.device("core", "d4_t1", 23.5, 9.5, F0)
	k.shutter("d4_t1", 31.5, 6.0, F0, Vector3(5.6, 0.6, 3.0), 1, true)
	k.chest(38.0, 6.0, F0, "key")
	k.mob(1, 37.0, 3.0, F0)
	# ── 북쪽: 잠긴 문 → 냉각실 (돌로 웅덩이를 끈다 → 열쇠 2) ──
	corridor(k, 0.0, -hw - T, 0.0, -21.4, F0, 3.6)
	door(k, "key", "d4_n1", 0.0, -19.0, F0, true)
	room(k, "냉각실", 0.0, -27.0, F0, 14.0, 10.0, [["s", 0.0]], 6.0, dark)
	for pp in [[-2.4, -28.0], [2.4, -28.0], [0.0, -30.4], [0.0, -25.6]]:
		k.pool("drain", pp[0], pp[1], F0, 1.3, "d4_t2")
	k.device("core", "d4_t2", -5.0, -24.5, F0)
	k.chest(0.0, -28.0, F0, "key")
	k.mob(0, 4.0, -24.0, F0)
	both("d4_t1", "d4_t2", "d4_t12")
	k.chest(12.0, 12.0, F0, "hp", 0, "d4_t12")
	# ── 2층 북쪽 잠긴 문 → 제어실 (보안 로봇) → 보스 열쇠 ──
	door(k, "key", "d4_f1", -12.0, -hw - T * 0.5, F1, true)
	corridor(k, -12.0, -hw - T, -12.0, -21.4, F1, 3.6)
	room(k, "제어실", -14.5, -27.0, F1, 14.0, 10.0, [["s", 2.5]], 6.0, dark)
	var mb := elite(k, 2, -14.5, -26.0, F1, "보안 로봇")
	var mg := k.mob(1, -11.0, -25.0, F1)
	clear_room(k, "d4_mb", [mb, mg])
	wall(k, -21.5, -29.4, -7.5, -29.4, F1, F1 + 3.6, [[7.0, F1, F1 + DOOR_H, DOOR_W]], metal)
	door(k, "bars", "d4_mb", -14.5, -29.4, F1, true)
	k.chest(-14.5, -31.0, F1, "bosskey")
	# ── 2층 동쪽 보스 문 → 보스 구역 ──
	door(k, "boss", "d4_boss", 19.0, -12.0, F1, false)
	corridor(k, hw + T, -12.0, 24.2, -12.0, F1, 3.6)
	var arena := boss_room(k, 36.0, F1, -12.0)
	var sol := [
		["tp", Vector3(-38.0, F0, 2.0)], ["climb", Vector3(-30.0, F0, 0.0)], ["climb", Vector3(-13.0, F0, 0.0)],
		["climb", Vector3(13.0, F0, 6.0)], ["climb", Vector3(20.0, F0, 6.0)], ["climb", Vector3(24.0, F0, 7.5)],
		["hit", "core", Vector3(23.5, F0, 9.5)], ["wait", 1.6], ["expect", "opened", "d4_t1"],
		["climb", Vector3(28.0, F0, 6.0)], ["climb", Vector3(35.0, F0, 6.0)], ["climb", Vector3(37.0, F0, 6.0)],
		["int", Vector3(38.0, F0, 6.0)], ["expect", "key", 1],
		["climb", Vector3(26.0, F0, 6.0)], ["climb", Vector3(20.0, F0, 6.0)], ["climb", Vector3(13.0, F0, 6.0)],
		["hit", "core", Vector3(0.0, F0, 2.0)], ["wait", 2.0], ["expect", "opened", "d4_t0"],
		["climb", Vector3(0.0, F0, -13.0)], ["climb", Vector3(0.0, F0, -17.5)],
		["int", Vector3(0.0, F0, -19.0)], ["expect", "gate_open", "d4_n1"], ["expect", "key", 0],
		["climb", Vector3(-1.0, F0, -23.5)],
		["hit", "core", Vector3(-5.0, F0, -24.5)], ["wait", 1.2], ["expect", "opened", "d4_t2"],
		["climb", Vector3(0.0, F0, -26.6)], ["int", Vector3(0.0, F0, -28.0)], ["expect", "key", 1],
		["climb", Vector3(0.0, F0, -17.0)], ["climb", Vector3(0.0, F0, -12.0)], ["climb", Vector3(8.0, F0, -6.0)],
		["ride", Vector3(8.0, F0, -9.4), F1, 10.0],
		["climb", Vector3(8.0, F1, -12.4)], ["int", Vector3(8.0, F1, -13.4)], ["expect", "map"],
		["climb", Vector3(-12.0, F1, -13.0)], ["int", Vector3(-12.0, F1, -hw - T * 0.5)], ["expect", "gate_open", "d4_f1"],
		["climb", Vector3(-12.0, F1, -21.0)], ["climb", Vector3(-14.5, F1, -25.0)],
		["kill", Vector3(-14.5, F1, -27.0), 9.0], ["expect", "opened", "d4_mb"],
		["climb", Vector3(-14.5, F1, -30.6)], ["int", Vector3(-14.5, F1, -31.0)], ["expect", "bkey"],
		["climb", Vector3(-14.5, F1, -25.0)], ["climb", Vector3(-12.0, F1, -21.0)], ["climb", Vector3(-12.0, F1, -13.0)],
		["climb", Vector3(13.0, F1, -12.0)], ["int", Vector3(19.0, F1, -12.0)], ["expect", "gate_open", "d4_boss"],
		["climb", Vector3(34.0, F1, -12.0), 14.0], ["wait", 0.6], ["expect", "boss"],
	]
	return {"arena": arena, "top": F1, "arrival": Vector3(-38.0, 0.2, 2.0), "exit": Vector3(-44.0, 0.0, -2.5), "solution": sol}


# ================================================================ 6 지열 → 도동고 동굴 (시간의 오카리나)
## 큰 중앙 동굴: 용암 구덩이에 둘러싸인 가운데 발판, 둘레 턱, 2층 턱. 북쪽 벽의 거대한 해골.
## 갈림길은 위층으로 돌아 다시 중앙 동굴로 들어온다(간헐천으로 올라 2층 동쪽으로). 동쪽 2층에는 엘리베이터 지름길.
## 해골의 두 눈(동쪽·서쪽 2층)을 모두 밝히면 해골의 입이 열려 보스 길이 난다.
## 진행: 움직이는 발판 → 가운데 발판(열쇠 1) → 동쪽 잠긴 문 → 용암 갱도(낙석, 열쇠 2) → 간헐천 → 2층 동쪽(지도·왼눈)
##       → 잠긴 문 → 킹 리자포스 → 보스 열쇠 → 2층 서쪽(오른눈) → 해골 입 → 보스 문

static func _dodongo(k: Kit) -> Dictionary:
	var rock := Color(0.45, 0.32, 0.24)
	var dark := Color(0.26, 0.18, 0.14)
	var F0 := 0.0
	var F1 := 6.0
	var hw := 16.0
	k.layout["arena_door"] = 0.0
	room(k, "입구", -40.0, 0.0, F0, 14.0, 12.0, [["e", 0.0]], 7.0, rock)
	k.signpost(-40.0, -3.5, 2.4, "도동고 동굴\n해골의 두 눈에 불을 밝혀라", Color(1.0, 0.6, 0.35))
	corridor(k, -32.7, 0.0, -hw - T, 0.0, F0)
	# ── 중앙 동굴: 둘레 바닥 + 용암 구덩이 + 가운데 발판 ──
	k.slab(0.0, -12.5, F0, 32.0, 7.0, 2.0, rock)
	k.slab(0.0, 12.5, F0, 32.0, 7.0, 2.0, rock)
	k.slab(-12.5, 0.0, F0, 7.0, 18.0, 2.0, rock)
	k.slab(12.5, 0.0, F0, 7.0, 18.0, 2.0, rock)
	k.slab(0.0, 0.0, F0 - 2.5, 18.0, 18.0, 1.0, dark)
	k.lava(0.0, 0.0, F0 - 0.9, 18.0, 18.0)
	k.slab(0.0, 0.0, F0, 6.0, 6.0, 3.0, rock.lightened(0.1))
	k.rooms.append({"rect": Rect2(-hw, -hw, hw * 2.0, hw * 2.0), "y": F0, "name": "중앙 동굴"})
	k.lift(-7.5, 0.0, F0, -4.5, 0.0, F0, Vector3(3.0, 0.4, 3.0), 2.2, 1.4, 0.0)
	k.lift(7.5, 0.0, F0, 4.5, 0.0, F0, Vector3(3.0, 0.4, 3.0), 2.2, 1.4, 1.8)
	k.chest(1.5, 0.0, F0, "key")
	k.mob(0, -1.5, 1.5, F0)
	# 2층 턱: 동쪽(지도·왼눈·엘리베이터) / 북쪽 동쪽 절반 / 서쪽 북쪽 조각(오른눈) — 동서는 끊겨 있다
	k.slab(13.5, -6.0, F1, 5.0, 20.0, 1.0, rock.lightened(0.08))
	k.slab(5.0, -14.0, F1, 22.0, 4.0, 1.0, rock.lightened(0.08))
	k.slab(-13.0, -14.0, F1, 6.0, 4.0, 1.0, rock.lightened(0.08))
	k.lift(12.5, 5.6, F0 + 0.5, 12.5, 5.6, F1, Vector3(3.0, 0.5, 3.0), 2.4, 1.6, 0.0)
	k.slab(-12.0, -10.0, F0 + 3.0, 3.0, 3.0, 3.0, rock)     # 2층 서쪽 → 1층 낙하 턱
	var top_y := F1 + 9.0
	wall(k, -hw - T * 0.5, -hw - T * 0.5, hw + T * 0.5, -hw - T * 0.5, F0 - 3.0, top_y,
		[[hw + T * 0.5, F0, F0 + DOOR_H, DOOR_W], [hw + T * 0.5 - 4.0, F1, F1 + DOOR_H, DOOR_W], [hw + T * 0.5 - 14.0, F1, F1 + DOOR_H, DOOR_W]], dark)
	wall(k, -hw - T * 0.5, -hw - T, -hw - T * 0.5, hw + T, F0 - 3.0, top_y, [[hw + T, F0, F0 + DOOR_H, DOOR_W]], dark)
	wall(k, hw + T * 0.5, -hw - T, hw + T * 0.5, hw + T, F0 - 3.0, top_y,
		[[hw + T - 12.0, F0, F0 + DOOR_H, DOOR_W], [hw + T - 5.5, F1, F1 + DOOR_H, DOOR_W]], dark)
	wall(k, -hw - T, hw + T * 0.5, hw + T, hw + T * 0.5, F0 - 3.0, F0 + 0.6, [], k.shade(0.2))
	for yy in [F0, F0 + 7.0]:
		k._invisible_wall(0.0, hw + T * 0.5, yy, hw * 2.0 + T * 2.0, T)
	for p in [[-12.0, 12.0, F0], [12.0, 12.0, F0], [-12.0, -12.0, F0], [13.5, -12.0, F1], [-13.0, -14.0, F1]]:
		k.path_light(p[0], p[1], p[2], 13.0)
	# 거대한 해골 (북쪽 벽): 두 눈 = 2층 동쪽·서쪽의 불씨 스위치. 둘 다 켜면 입(1층 빗장)이 열린다
	k.deco(k.box_mesh(Vector3(9.0, 7.0, 1.2)), 0.0, -15.6, F0 + 5.5, k.mat(Color(0.82, 0.78, 0.68), false))
	k.deco(k.box_mesh(Vector3(5.0, 1.0, 1.4)), 0.0, -15.5, F0 + 3.6, k.mat(Color(0.7, 0.66, 0.58), false))
	var eyes := []
	for ex2 in [-2.2, 2.2]:
		var e := MeshInstance3D.new()
		e.mesh = k.box_mesh(Vector3(1.4, 1.0, 0.3))
		e.position = k.P(ex2, -14.9, F0 + 6.5)
		e.material_override = Art.glow_material(Color(1.0, 0.55, 0.2), 0.05)
		k.world.add_child(e)
		eyes.append(e)
	for pair in [["d5_eyeL", 0], ["d5_eyeR", 1]]:
		var em: MeshInstance3D = eyes[pair[1]]
		PuzzleLink.listen(pair[0], func(st: int, _i: bool):
			if is_instance_valid(em):
				(em.material_override as StandardMaterial3D).emission_energy_multiplier = 3.0 if st % 2 == 1 else 0.05)
	k.device("valve", "d5_eyeL", 9.0, -14.5, F1)
	k.signpost(9.0, -14.5, F1 + 2.4, "왼눈의 불씨", Color(1.0, 0.6, 0.35))
	k.device("valve", "d5_eyeR", -14.5, -13.0, F1)
	k.signpost(-14.5, -13.0, F1 + 2.4, "오른눈의 불씨", Color(1.0, 0.6, 0.35))
	both("d5_eyeL", "d5_eyeR", "d5_skull")
	door(k, "bars", "d5_skull", 0.0, -hw - T * 0.5, F0, true)
	k.chest(13.5, -1.0, F1, "map")
	# ── 동쪽 잠긴 문 → 용암 갱도 (낙석 · 열쇠 2 · 간헐천으로 2층 통로) ──
	door(k, "key", "d5_e1", hw + T * 0.5, -12.0, F0, false)
	corridor(k, hw + T, -12.0, 20.4, -12.0, F0, 3.6)
	room(k, "용암 갱도", 30.0, -9.0, F0, 18.0, 12.0, [["w", -3.0], ["w", 3.5, F1], ["n", 0.0]], 10.0, rock)
	k.rockfall(27.0, -9.0, F0, 3.0, 2.6, 2.4, 0.0)
	k.rockfall(32.0, -11.0, F0, 3.0, 2.6, 2.4, 1.2)
	k.mob(1, 30.0, -7.0, F0)
	k.chest(37.5, -13.0, F0, "key")
	var gy := k.vent("geyser", 37.0, -9.0, F0, 3.2, 0.0, 1.4)
	gy.set("launch_speed", 19.0)
	k.slab(30.0, -5.5, F1, 18.0, 3.0, 1.0, rock.lightened(0.1))      # 2층 통로 (간헐천 옆 → 서쪽 벽 문)
	corridor(k, 20.4, -5.5, hw + T, -5.5, F1, 3.0)
	k.cue(37.5, -13.0, F0, Color(1.0, 0.6, 0.35), "fire")
	# ── 2층 북쪽 잠긴 문 → 킹 리자포스 → 보스 열쇠 · 서쪽 문으로 2층 서쪽 조각(오른눈)으로 ──
	door(k, "key", "d5_f1", -4.0, -hw - T * 0.5, F1, true)
	corridor(k, -4.0, -hw - T, -4.0, -22.4, F1, 3.6)
	corridor(k, -14.0, -22.4, -14.0, -hw - T, F1, 3.6)
	room(k, "리자포스 둥지", -9.0, -28.0, F1, 14.0, 10.0, [["s", 5.0], ["s", -5.0]], 6.0, dark)
	var mb := elite(k, 2, -9.0, -28.0, F1, "킹 리자포스")
	var mg := k.mob(1, -6.0, -26.0, F1)
	clear_room(k, "d5_mb", [mb, mg])
	wall(k, -16.0, -30.4, -2.0, -30.4, F1, F1 + 3.6, [[7.0, F1, F1 + DOOR_H, DOOR_W]], rock)
	door(k, "bars", "d5_mb", -9.0, -30.4, F1, true)
	k.chest(-9.0, -32.0, F1, "bosskey")
	# 용암 갱도 안쪽 균열 너머 하트
	k.device("breakable", "d5_crack", 30.0, -14.7, F0)
	k.slab(30.0, -17.0, F0, 4.0, 4.0, 1.0, dark)
	k.slab(27.7, -17.0, F0 + 3.0, 0.6, 4.0, 4.0, dark)
	k.slab(32.3, -17.0, F0 + 3.0, 0.6, 4.0, 4.0, dark)
	k.slab(30.0, -19.2, F0 + 3.0, 5.2, 0.6, 4.0, dark)
	k.chest(30.0, -17.2, F0, "hp")
	# ── 해골 입 → 북쪽 보스 문 → 보스 구역 (남쪽 문) ──
	corridor(k, 0.0, -hw - T, 0.0, -33.8, F0, 3.6)
	door(k, "boss", "d5_boss", 0.0, -26.0, F0, true)
	var arena := boss_room(k, 0.0, F0, -46.0)
	var sol := [
		["tp", Vector3(-38.0, F0, 2.0)], ["climb", Vector3(-30.0, F0, 0.0)], ["climb", Vector3(-10.0, F0, 0.0)],
		["ride_to", Vector3(-7.5, F0, 0.0), Vector3(-2.0, F0 + 1.0, 0.0), 10.0],
		["int", Vector3(1.5, F0 + 1.0, 0.0)], ["expect", "key", 1],
		["ride_to", Vector3(-4.5, F0, 0.0), Vector3(-10.5, F0, 0.0), 10.0],
		["climb", Vector3(-14.5, F0, -7.0)], ["climb", Vector3(-14.5, F0, -13.2)], ["climb", Vector3(13.0, F0, -13.0)],
		["int", Vector3(hw + T * 0.5, F0, -12.0)], ["expect", "gate_open", "d5_e1"], ["expect", "key", 0],
		["climb", Vector3(22.0, F0, -12.0)], ["climb", Vector3(30.0, F0, -9.0)], ["climb", Vector3(37.0, F0, -11.8)],
		["int", Vector3(37.5, F0, -13.0)], ["expect", "key", 1],
		["hit", "breakable", Vector3(30.0, F0, -14.7)], ["wait", 0.5], ["hit", "breakable", Vector3(30.0, F0, -14.7)], ["wait", 0.8], ["hit", "breakable", Vector3(30.0, F0, -14.7)], ["wait", 0.8],
		["climb", Vector3(30.0, F0, -12.5)], ["climb", Vector3(30.0, F0, -16.6)], ["int", Vector3(30.0, F0, -17.2)],
		["climb", Vector3(30.0, F0, -12.0)], ["climb", Vector3(37.0, F0, -9.0)], ["wait", 4.0], ["expect", "above", 3.0],
		["climb", Vector3(36.0, F1, -5.5), 6.0], ["climb", Vector3(22.0, F1, -5.5)], ["climb", Vector3(13.5, F1, -5.5)],
		["climb", Vector3(13.5, F1, -2.2)], ["int", Vector3(13.5, F1, -1.0)], ["expect", "map"],
		["climb", Vector3(13.5, F1, -13.0)], ["climb", Vector3(9.0, F1, -13.0)], ["hit", "valve", Vector3(9.0, F1, -14.5)], ["wait", 0.6], ["expect", "opened", "d5_eyeL"],
		["climb", Vector3(-4.0, F1, -13.5)], ["int", Vector3(-4.0, F1, -hw - T * 0.5)], ["expect", "gate_open", "d5_f1"],
		["climb", Vector3(-4.0, F1, -21.0)], ["climb", Vector3(-6.0, F1, -26.0)],
		["kill", Vector3(-9.0, F1, -28.0), 9.0], ["expect", "opened", "d5_mb"],
		["climb", Vector3(-9.0, F1, -31.6)], ["int", Vector3(-9.0, F1, -32.0)], ["expect", "bkey"],
		["climb", Vector3(-14.0, F1, -26.0)], ["climb", Vector3(-14.0, F1, -21.0)], ["climb", Vector3(-13.0, F1, -14.0)],
		["hit", "valve", Vector3(-14.5, F1, -13.0)], ["wait", 1.0], ["expect", "opened", "d5_skull"],
		["climb", Vector3(-12.0, F0 + 3.0, -10.0)], ["climb", Vector3(-8.0, F0, -11.0)],
		["climb", Vector3(0.0, F0, -13.0)], ["climb", Vector3(0.0, F0, -22.0)],
		["int", Vector3(0.0, F0, -26.0)], ["expect", "gate_open", "d5_boss"],
		["climb", Vector3(0.0, F0, -40.0), 14.0], ["wait", 0.6], ["expect", "boss"],
	]
	return {"arena": arena, "top": F0, "arrival": Vector3(-38.0, 0.2, 2.0), "exit": Vector3(-44.0, 0.0, -2.5), "solution": sol}


# ================================================================ 7 조력 → 그레이트 베이 신전 (무쥬라의 가면)
## 물이 고인 중앙 수조와 물살. 배관(초록·노랑)의 밸브를 열면 물기둥 승강기가 솟는다.
## 큰 수차 레버를 돌리면 물살 방향이 뒤집힌다(동쪽 → 서쪽). 동서 2층은 이어지지 않아 물살을 타야 건너간다.
## 진행: 서쪽 부두 → 물살 타고 동쪽 → 초록 배관실(정리 → 열쇠 1, 초록 밸브) → 초록 물기둥 → 2층 동쪽 잠긴 문 → 수차실(물살 뒤집기, 지도)
##       → 물살 타고 서쪽 → 노랑 배관실(노랑 밸브 + 열쇠 2) → 노랑 물기둥(수차가 돌아야 솟는다) → 잠긴 문 → 가오리 수호자 → 보스 열쇠 → 보스 문

static func _greatbay(k: Kit) -> Dictionary:
	var stone := Color(0.36, 0.42, 0.46)
	var dark := Color(0.2, 0.25, 0.28)
	var green := Color(0.35, 0.9, 0.5)
	var yellow := Color(1.0, 0.85, 0.3)
	var W := 0.0        # 수면
	var D := 0.5        # 부두
	var F1 := 6.5
	var hw := 16.0
	k.layout["arena_door"] = 0.0
	room(k, "입구", -40.0, 0.0, D, 14.0, 12.0, [["e", 0.0]], 7.0, stone)
	k.signpost(-40.0, -3.5, D + 2.4, "그레이트 베이 신전\n물이 흐르는 쪽을 바꿔라", Color(0.5, 0.9, 1.0))
	corridor(k, -32.7, 0.0, -hw - T, 0.0, D)
	# ── 중앙 수조 ──
	k.slab(0.0, 0.0, W - 6.0, hw * 2.0, hw * 2.0, 2.0, dark)
	k.rooms.append({"rect": Rect2(-hw, -hw, hw * 2.0, hw * 2.0), "y": W, "name": "중앙 수조"})
	k.slab(-12.5, 0.0, D, 7.0, 32.0, 6.5, stone)       # 서쪽 부두
	k.slab(12.5, 0.0, D, 7.0, 32.0, 6.5, stone)        # 동쪽 부두
	k.slab(0.0, 0.0, D, 6.0, 6.0, 6.5, stone.lightened(0.1))   # 수차 섬
	var water := k.tide(0.0, 0.0, 0.0, 18.0, 32.0, W, W, 999.0)
	water.set("clean", true)
	var current := k.wind(0.0, 0.0, W - 1.5, 9.0, 16.0, 1.8, 4.2, 0.0, 0.0, 1.0, 0.0)
	PuzzleLink.listen("d6_flow", func(st: int, _i: bool):
		if is_instance_valid(current):
			var v := -4.2 if st % 2 == 1 else 4.2
			current.set("push", Vector3(v, 0, 0))
			var sk = current.get("streaks")
			if sk != null and is_instance_valid(sk):
				(sk as CPUParticles3D).direction = Vector3(signf(v), 0, 0))
	var wheel := Node3D.new()
	wheel.set_script(preload("res://scripts/gimmicks/spinner.gd"))
	wheel.set("axis", Vector3.FORWARD)
	wheel.set("speed", 1.2)
	wheel.position = k.P(0.0, 0.0, D + 2.0)
	k.world.add_child(wheel)
	for wi in 6:
		var bl := MeshInstance3D.new()
		bl.mesh = k.box_mesh(Vector3(0.4, 3.6, 0.5))
		bl.rotation.z = PI / 6.0 * wi
		bl.material_override = k.mat(Color(0.55, 0.45, 0.3), false)
		wheel.add_child(bl)
	PuzzleLink.listen("d6_flow", func(st: int, _i: bool):
		if is_instance_valid(wheel):
			wheel.set("speed", -1.2 if st % 2 == 1 else 1.2))
	# 2층: 동쪽·서쪽 (서로 끊겨 있다), 서쪽은 북쪽 벽 보스 문까지 이어진다
	k.slab(13.5, -7.0, F1, 5.0, 18.0, 1.0, stone.lightened(0.1))
	k.slab(-13.5, -7.0, F1, 5.0, 18.0, 1.0, stone.lightened(0.1))
	k.slab(-8.5, -14.0, F1, 5.0, 4.0, 1.0, stone.lightened(0.1))
	k.slab(15.0, 4.5, D + 3.0, 2.0, 3.0, 3.0, stone)      # 2층 동쪽 → 부두로 내려가는 턱
	var top_y := F1 + 8.0
	wall(k, -hw - T * 0.5, -hw - T * 0.5, hw + T * 0.5, -hw - T * 0.5, W - 8.0, top_y,
		[[hw + T * 0.5 + 13.0, F1, F1 + DOOR_H, DOOR_W], [hw + T * 0.5 - 13.0, F1, F1 + DOOR_H, DOOR_W], [hw + T * 0.5 - 7.0, F1, F1 + DOOR_H, DOOR_W]], dark)
	wall(k, -hw - T * 0.5, -hw - T, -hw - T * 0.5, hw + T, W - 8.0, top_y, [[hw + T, D, D + DOOR_H, DOOR_W], [hw + T - 8.0, D, D + DOOR_H, DOOR_W]], dark)
	wall(k, hw + T * 0.5, -hw - T, hw + T * 0.5, hw + T, W - 8.0, top_y, [[hw + T - 8.0, D, D + DOOR_H, DOOR_W]], dark)
	wall(k, -hw - T, hw + T * 0.5, hw + T, hw + T * 0.5, W - 8.0, D + 0.6, [], k.shade(0.2))
	for yy in [D, D + 7.0]:
		k._invisible_wall(0.0, hw + T * 0.5, yy, hw * 2.0 + T * 2.0, T)
	for p in [[-12.5, 10.0, D], [12.5, 10.0, D], [-13.5, -12.0, F1], [13.5, -12.0, F1]]:
		k.path_light(p[0], p[1], p[2], 13.0)
	# 색 배관 (빨강은 쓰지 않는다)
	k.pipe(12.5, -16.0, 12.5, 4.0, D + 5.0, 0.35, green)
	k.pipe(-12.5, -16.0, -12.5, 4.0, D + 5.0, 0.35, yellow)
	# ── 동쪽: 초록 배관실 (정리 → 열쇠 1, 초록 밸브 → 초록 물기둥) ──
	corridor(k, hw + T, -8.0, 22.4, -8.0, D, 3.6)
	room(k, "초록 배관실", 30.0, -8.0, D, 14.0, 12.0, [["w", 0.0]], 6.0, stone)
	var g1 := k.mob(1, 29.0, -6.0, D)
	var g2 := k.mob(0, 32.0, -10.0, D)
	clear_room(k, "d6_gr", [g1, g2])
	wall(k, 33.4, -14.0, 33.4, -2.0, D, D + 3.6, [[6.0, D, D + DOOR_H, DOOR_W]], stone)
	door(k, "bars", "d6_gr", 33.4, -8.0, D, false)
	k.chest(35.5, -8.0, D, "key")
	k.device("valve", "d6_green", 26.0, -12.5, D)
	var gup := k.updraft(12.5, 4.0, D, 1.3, 8.5, 0.0)
	PuzzleLink.listen("d6_green", func(st: int, _i: bool):
		if is_instance_valid(gup):
			gup.set("lift", 10.0 if st % 2 == 1 else 0.0))
	# ── 2층 동쪽 잠긴 문 → 수차실 (물살 뒤집기 레버, 지도) ──
	door(k, "key", "d6_e1", 13.0, -hw - T * 0.5, F1, true)
	corridor(k, 13.0, -hw - T, 13.0, -22.4, F1, 3.6)
	room(k, "수차실", 13.0, -28.0, F1, 12.0, 10.0, [["s", 0.0]], 6.0, stone)
	k.device("rotor", "d6_flow", 16.0, -30.0, F1)
	k.signpost(16.0, -30.0, F1 + 2.6, "큰 수차 레버", Color(0.5, 0.9, 1.0))
	k.chest(10.0, -30.0, F1, "map")
	k.mob(0, 13.0, -27.0, F1)
	# ── 서쪽: 노랑 배관실 (노랑 밸브 + 열쇠 2). 노랑 물기둥은 수차가 거꾸로 돌 때만 솟는다 ──
	corridor(k, -hw - T, -8.0, -22.4, -8.0, D, 3.6)
	room(k, "노랑 배관실", -30.0, -8.0, D, 14.0, 12.0, [["e", 0.0]], 6.0, stone)
	k.device("valve", "d6_yellow", -34.0, -11.5, D)
	k.chest(-34.0, -4.5, D, "key")
	k.mob(1, -30.0, -8.0, D)
	both("d6_flow", "d6_yellow", "d6_yel_on")
	var yup := k.updraft(-12.5, 4.0, D, 1.3, 8.5, 0.0)
	PuzzleLink.listen("d6_yel_on", func(st: int, _i: bool):
		if is_instance_valid(yup):
			yup.set("lift", 10.0 if st % 2 == 1 else 0.0))
	# ── 2층 서쪽 잠긴 문 → 가오리 수호자 → 보스 열쇠 ──
	door(k, "key", "d6_w1", -13.0, -hw - T * 0.5, F1, true)
	corridor(k, -13.0, -hw - T, -13.0, -20.4, F1, 3.6)
	room(k, "가오리 수호자의 방", -17.0, -26.0, F1, 12.0, 10.0, [["s", 4.0]], 6.0, dark)
	var mb := elite(k, 2, -17.0, -25.0, F1, "가오리 수호자")
	var mg := k.mob(1, -14.0, -24.0, F1)
	clear_room(k, "d6_mb", [mb, mg])
	wall(k, -23.0, -28.4, -11.0, -28.4, F1, F1 + 3.6, [[6.0, F1, F1 + DOOR_H, DOOR_W]], stone)
	door(k, "bars", "d6_mb", -17.0, -28.4, F1, true)
	k.chest(-17.0, -30.0, F1, "bosskey")
	k.chest(0.0, 0.0, D, "hp", 0, "d6_yel_on")
	# ── 2층 북쪽 보스 문 → 보스 구역 (남쪽 문) ──
	corridor(k, -7.0, -hw - T, -7.0, -32.0, F1, 3.6)
	door(k, "boss", "d6_boss", -7.0, -22.0, F1, true)
	var arena := boss_room(k, -7.0, F1, -44.0)
	var sol := [
		["tp", Vector3(-38.0, D, 2.0)], ["climb", Vector3(-30.0, D, 0.0)], ["climb", Vector3(-12.0, D, 0.0)],
		["climb", Vector3(-10.0, D, 6.0)], ["climb", Vector3(10.5, D, 6.0), 18.0],
		["climb", Vector3(15.0, D, 0.0)], ["climb", Vector3(15.0, D, -8.0)], ["climb", Vector3(24.0, D, -8.0)],
		["kill", Vector3(30.0, D, -8.0), 9.0], ["expect", "opened", "d6_gr"],
		["hit", "valve", Vector3(26.0, D, -12.5)], ["wait", 0.6], ["expect", "opened", "d6_green"],
		["climb", Vector3(35.0, D, -8.0)], ["int", Vector3(35.5, D, -8.0)], ["expect", "key", 1],
		["climb", Vector3(24.0, D, -8.0)], ["climb", Vector3(15.0, D, -8.0)], ["climb", Vector3(15.0, D, 0.0)], ["climb", Vector3(12.5, D, 6.6)], ["into", Vector3(12.5, D, 4.0), 1.2],
		["expect", "above", 5.0], ["climb", Vector3(13.5, F1, 1.0), 6.0],
		["climb", Vector3(13.0, F1, -14.0)], ["int", Vector3(13.0, F1, -hw - T * 0.5)], ["expect", "gate_open", "d6_e1"],
		["climb", Vector3(13.0, F1, -26.0), 12.0],
		["hit", "rotor", Vector3(16.0, F1, -30.0)], ["wait", 0.8], ["expect", "opened", "d6_flow"],
		["climb", Vector3(10.0, F1, -28.8)], ["int", Vector3(10.0, F1, -30.0)], ["expect", "map"],
		["climb", Vector3(13.0, F1, -14.0), 12.0], ["climb", Vector3(15.0, F1, 1.4)],
		["climb", Vector3(15.0, D + 3.0, 4.5)], ["climb", Vector3(15.0, D, 7.6)],
		["climb", Vector3(10.0, D, 7.0)], ["climb", Vector3(-10.5, D, 6.0), 18.0],
		["climb", Vector3(-14.0, D, -8.0)], ["climb", Vector3(-24.0, D, -8.0)],
		["hit", "valve", Vector3(-34.0, D, -11.5)], ["wait", 0.6],
		["climb", Vector3(-33.0, D, -5.6)], ["int", Vector3(-34.0, D, -4.5)], ["expect", "key", 1],
		["expect", "opened", "d6_yel_on"],
		["climb", Vector3(-24.0, D, -8.0)], ["climb", Vector3(-12.0, D, -6.0)], ["climb", Vector3(-12.5, D, 6.6)], ["into", Vector3(-12.5, D, 4.0), 1.2],
		["expect", "above", 5.0], ["climb", Vector3(-13.5, F1, 1.0), 6.0],
		["climb", Vector3(-13.0, F1, -12.0)], ["int", Vector3(-13.0, F1, -hw - T * 0.5)], ["expect", "gate_open", "d6_w1"],
		["climb", Vector3(-13.0, F1, -24.0), 12.0], ["kill", Vector3(-17.0, F1, -25.0), 9.0], ["expect", "opened", "d6_mb"],
		["climb", Vector3(-17.0, F1, -26.5)], ["climb", Vector3(-17.0, F1, -29.6)], ["int", Vector3(-17.0, F1, -30.0)], ["expect", "bkey"],
		["climb", Vector3(-17.0, F1, -26.5)], ["climb", Vector3(-13.0, F1, -24.0)], ["climb", Vector3(-13.0, F1, -14.0), 12.0], ["climb", Vector3(-7.0, F1, -14.0)],
		["climb", Vector3(-7.0, F1, -19.0)], ["int", Vector3(-7.0, F1, -22.0)], ["expect", "gate_open", "d6_boss"],
		["climb", Vector3(-7.0, F1, -40.0), 14.0], ["wait", 0.6], ["expect", "boss"],
	]
	return {"arena": arena, "top": F1, "arrival": Vector3(-38.0, D + 0.2, 2.0), "exit": Vector3(-44.0, D, -2.5), "solution": sol}


# ================================================================ 8 핵융합 → 스톤 타워 신전 (무쥬라의 가면)
## 입구 방의 붉지 않은 "극성 문장"을 치면 신전 전체가 위아래로 뒤집힌다 (원작처럼 뒤집힌 판을 따로 불러온다).
## 바로 선 판: 천장에 매달린 통로들이 보인다. 뒤집힌 판: 그 통로들이 바닥이 되고 원래 바닥은 하늘이 된다.
## 진행: (바로) 번개 회랑(아크 → 열쇠 1) · 자력 홀(움직이는 발판 → 열쇠 2, 지도) → 문장으로 뒤집기
##       → (뒤집힘) 북쪽 잠긴 문 → 거꾸로 선 수호자 → 보스 열쇠 → 동쪽 잠긴 문 → 보스 문

static func _stonetower(k: Kit) -> Dictionary:
	var stone := Color(0.5, 0.42, 0.55)
	var dark := Color(0.28, 0.24, 0.32)
	var flipped := Game.opened.has("d7_flip")
	if flipped:
		k.pid += 100      # 뒤집힌 판의 상자·장치 id가 바로 선 판과 겹치지 않게
	var F0 := 0.0
	var H := 14.0
	var hw := 15.0
	# 입구 (뒤집히지 않는다): 극성 문장
	room(k, "입구", -40.0, 0.0, F0, 14.0, 12.0, [["e", 0.0]], 7.0, stone)
	k.signpost(-40.0, -3.5, 2.4, "스톤 타워 신전\n극성 문장을 치면 신전이 뒤집힌다", Color(0.8, 0.7, 1.0))
	var emblem := k.device("crest", "", -36.0, -4.0, F0)
	emblem.triggered.connect(func():
		if Game.opened.has("d7_flip"):
			Game.opened.erase("d7_flip")
		else:
			Game.opened["d7_flip"] = true
		Game.say("신전이 뒤집힌다!", 2.0)
		Game.shake(0.6)
		k.main.call("travel_to", Game.DUNGEON_BASE + 7))
	corridor(k, -32.7, 0.0, -hw - T, 0.0, F0)
	k.rooms.append({"rect": Rect2(-hw, -hw, hw * 2.0, hw * 2.0), "y": F0, "name": "뒤집히는 홀"})
	# 매달린 통로 = 뒤집힌 판의 바닥 (y 0~1). 바로 선 판에서는 천장(13~14)에 매달려 보인다
	var hang := [[-12.0, 0.0, 6.0, 12.0], [0.0, 0.0, 18.0, 3.0], [12.0, 0.0, 6.0, 12.0], [0.0, -8.0, 3.0, 13.0], [0.0, 6.5, 3.0, 3.0]]
	var door_y := F0
	if not flipped:
		k.slab(0.0, 0.0, F0, hw * 2.0, hw * 2.0, 2.0, stone)
		for hgt in hang:
			k.slab(hgt[0], hgt[1], H, hgt[2], hgt[3], 1.0, dark.lightened(0.1))
	else:
		door_y = F0 + 1.0
		for hgt in hang:
			k.slab(hgt[0], hgt[1], F0 + 1.0, hgt[2], hgt[3], 1.0, stone.lightened(0.08))
		k.slab(0.0, 0.0, H + 2.0, hw * 2.0, hw * 2.0, 2.0, dark)      # 원래 바닥 = 천장
		k.slab(-15.9, 0.0, F0 + 1.0, 1.4, 3.4, 1.0, stone)            # 서쪽 문 문턱 높이 맞춤
	var top_y := H + 2.0
	wall(k, -hw - T * 0.5, -hw - T * 0.5, hw + T * 0.5, -hw - T * 0.5, F0 - 2.0, top_y, [[hw + T * 0.5, door_y, door_y + DOOR_H, DOOR_W]], dark)
	wall(k, -hw - T * 0.5, -hw - T, -hw - T * 0.5, hw + T, F0 - 2.0, top_y, [[hw + T, F0, F0 + DOOR_H + 1.0, DOOR_W]], dark)
	wall(k, hw + T * 0.5, -hw - T, hw + T * 0.5, hw + T, F0 - 2.0, top_y, [[hw + T, door_y, door_y + DOOR_H, DOOR_W]], dark)
	wall(k, -hw - T, hw + T * 0.5, hw + T, hw + T * 0.5, F0 - 2.0, F0 + 0.6, [], k.shade(0.2))
	k._invisible_wall(0.0, hw + T * 0.5, F0, hw * 2.0 + T * 2.0, T)
	k._invisible_wall(0.0, hw + T * 0.5, F0 + 7.0, hw * 2.0 + T * 2.0, T)
	for p in [[-12.0, -4.0, door_y], [12.0, 4.0, door_y], [0.0, -12.0, door_y]]:
		k.path_light(p[0], p[1], p[2], 14.0)
	var arena := Vector3.ZERO
	var sol := []
	if not flipped:
		# ── 바로 선 판: 번개 회랑(북) · 자력 홀(동) ──
		corridor(k, 0.0, -hw - T, 0.0, -21.4, F0, 3.6)
		room(k, "번개 회랑", 0.0, -28.0, F0, 14.0, 12.0, [["s", 0.0]], 6.0, dark)
		for ai in 3:
			k.arc(-6.0, -24.5 - ai * 3.0, 6.0, -24.5 - ai * 3.0, F0, 3.0, ai * 1.0)
		k.chest(0.0, -32.5, F0, "key")
		k.mob(1, 4.0, -28.0, F0)
		corridor(k, hw + T, 0.0, 21.4, 0.0, F0, 3.6)
		room(k, "자력 홀", 30.0, 0.0, F0, 18.0, 12.0, [["w", 0.0]], 6.0, stone, true, false)
		k.slab(24.0, 0.0, F0, 6.0, 12.0, 2.0, stone)
		k.slab(37.0, 0.0, F0, 4.0, 12.0, 2.0, stone)
		k.lift(29.0, -2.0, F0, 33.0, -2.0, F0, Vector3(3.0, 0.4, 3.0), 2.0, 1.4, 0.0)
		k.chest(37.5, -3.0, F0, "key")
		k.chest(37.5, 3.0, F0, "map")
		k.mob(0, 0.0, 6.0, F0)
		sol = [
			["tp", Vector3(-38.0, F0, 2.0)], ["climb", Vector3(-30.0, F0, 0.0)], ["climb", Vector3(-13.0, F0, 0.0)],
			["climb", Vector3(0.0, F0, -13.0)], ["climb", Vector3(0.0, F0, -24.0)], ["climb", Vector3(0.0, F0, -31.2), 12.0],
			["int", Vector3(0.0, F0, -32.5)], ["expect", "key", 1],
			["climb", Vector3(0.0, F0, -18.0)], ["climb", Vector3(0.0, F0, -10.0)], ["climb", Vector3(13.0, F0, 0.0)],
			["climb", Vector3(25.0, F0, -1.0)],
			["ride_to", Vector3(29.0, F0, -2.0), Vector3(37.0, F0, -1.5), 10.0],
			["int", Vector3(37.5, F0, -3.0)], ["expect", "key", 2], ["int", Vector3(37.5, F0, 3.0)], ["expect", "map"],
			["ride_to", Vector3(33.0, F0, -2.0), Vector3(25.0, F0, -1.0), 10.0],
			["climb", Vector3(13.0, F0, 0.0)], ["climb", Vector3(-13.0, F0, 0.0)], ["climb", Vector3(-30.0, F0, 0.0)],
			["climb", Vector3(-37.0, F0, -2.6)], ["flip"],
		]
	else:
		# ── 뒤집힌 판: 북쪽 잠긴 문 → 거꾸로 선 수호자 → 보스 열쇠 · 동쪽 잠긴 문 → 보스 문 ──
		var Y := F0 + 1.0
		door(k, "key", "d7_n1", 0.0, -hw - T * 0.5, Y, true)
		corridor(k, 0.0, -hw - T, 0.0, -21.4, Y, 3.6)
		room(k, "거꾸로 선 수호자의 방", 0.0, -28.0, Y, 14.0, 12.0, [["s", 0.0]], 6.0, dark)
		var mb := elite(k, 2, 0.0, -27.0, Y, "거꾸로 선 수호자")
		var mg := k.mob(1, 3.0, -25.0, Y)
		clear_room(k, "d7_mb", [mb, mg])
		wall(k, -7.0, -31.4, 7.0, -31.4, Y, Y + 3.6, [[7.0, Y, Y + DOOR_H, DOOR_W]], stone)
		door(k, "bars", "d7_mb", 0.0, -31.4, Y, true)
		k.chest(0.0, -33.0, Y, "bosskey")
		k.chest(0.0, 6.5, Y, "hp")
		door(k, "key", "d7_e1", hw + T * 0.5, 0.0, Y, false)
		corridor(k, hw + T, 0.0, 25.2, 0.0, Y, 3.6)
		door(k, "boss", "d7_boss", 21.0, 0.0, Y, false)
		arena = boss_room(k, 37.2, Y)
		sol = [
			["tp", Vector3(-38.0, F0, 2.0)], ["climb", Vector3(-30.0, F0, 0.0)], ["climb", Vector3(-13.0, Y, 0.0)],
			["climb", Vector3(-1.0, Y, 0.0)], ["climb", Vector3(0.0, Y, -13.0)],
			["int", Vector3(0.0, Y, -hw - T * 0.5)], ["expect", "gate_open", "d7_n1"], ["expect", "key", 1],
			["climb", Vector3(0.0, Y, -25.0), 12.0], ["kill", Vector3(0.0, Y, -27.0), 9.0], ["expect", "opened", "d7_mb"],
			["climb", Vector3(0.0, Y, -32.6)], ["int", Vector3(0.0, Y, -33.0)], ["expect", "bkey"],
			["climb", Vector3(0.0, Y, -18.0), 12.0], ["climb", Vector3(0.0, Y, -1.0)], ["climb", Vector3(13.0, Y, 0.0)],
			["int", Vector3(hw + T * 0.5, Y, 0.0)], ["expect", "gate_open", "d7_e1"],
			["climb", Vector3(18.5, Y, 0.0)], ["int", Vector3(21.0, Y, 0.0)], ["expect", "gate_open", "d7_boss"],
			["climb", Vector3(35.0, Y, 0.0), 14.0], ["wait", 0.6], ["expect", "boss"],
		]
	if arena == Vector3.ZERO:
		# 바로 선 판에는 보스 구역이 없다 (발전소 탑은 뒤집힌 판의 보스 구역에 선다) → 화면 밖 자리
		k.layout["open_front"] = false
		arena = boss_room(k, 37.2, F0, -70.0)
	return {"arena": arena, "top": arena.y, "arrival": Vector3(-38.0, 0.2, 2.0), "exit": Vector3(-44.0, 0.0, -2.5), "solution": sol}
