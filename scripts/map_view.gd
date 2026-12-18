class_name MapView
extends Control
## 일시정지 메뉴의 지도: 허브와 여덟 발전소, 보스·가동·일지 상태, 내 위치

var player_pos := Vector3.ZERO
var font: Font
var dungeon := -1              # 던전 안이면 던전 번호: 방 지도를 그린다
var rooms: Array = []
var seen := {}


func _ready() -> void:
	font = load("res://fonts/Galmuri11-Bold.ttf")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if dungeon >= 0:
		_draw_dungeon()
		return
	var size := get_rect().size
	var c := Vector2(size.x * 0.42, size.y * 0.5)
	# 넓어진 세계에 맞춘 축척: 허브 → 들판 → 스테이지 → 보스 구역까지
	# 구역별 레이아웃(Stages.layout)에서 보스 구역·곁길·쉼터 위치를 읽는다 (기본값이면 예전 지도와 같다)
	var R0: float = Kit.STAGE_R
	var far := 48.0
	var lays: Array = []
	for i in Game.PLANT_COUNT:
		var lay := Stages.layout(i)
		lays.append(lay)
		far = maxf(far, float(lay["arena_x"]))
	var scale := minf(size.x * 0.36, size.y * 0.36) / (R0 + far + 16.0)
	# 부채꼴 길
	for i in Game.PLANT_COUNT:
		var a := TAU * i / 8.0
		var d := Vector2(cos(a), sin(a))
		var info: Dictionary = WorldData.PLANTS[i]
		var col: Color = info["color"]
		var on: bool = Game.plant_active[i]
		var line_col := col.lightened(0.2) if on else Color(0.35, 0.37, 0.45)
		var lay: Dictionary = lays[i]
		var ax: float = float(lay["arena_x"])
		draw_line(c + d * 10.0 * scale, c + d * (R0 + ax - 6.0) * scale, line_col, 4.0)
		var side := Vector2(-sin(a), cos(a))
		# 들판 중간 쉼터 + 스테이지 안 쉼터 (흰 점)
		draw_circle(c + d * (10.0 + Kit.WILDS * 0.5) * scale, 3.5, Color(0.902, 0.976, 1.0, 0.7))
		for r in lay["rests"]:
			var rp: Vector2 = r
			draw_circle(c + (d * (R0 + rp.x) + side * rp.y) * scale, 3.5, Color(0.902, 0.976, 1.0, 0.7))
		# 곁길 (암도 2~8): 오른쪽으로 갈라져 내려간다
		var tl: Array = lay["tiers"]
		for t in tl.size():
			var tp: Vector2 = tl[t]
			var p := c + (d * (R0 + tp.x) + side * tp.y) * scale
			draw_circle(p, 1.5 + t * 0.2, Color(0.3, 0.32, 0.4, 0.4 + t * 0.06))
		# 발전소 (보스 구역)
		var arena := c + d * (R0 + ax) * scale
		draw_circle(arena, 14.0, Color(0, 0, 0, 0.7))
		if on:
			draw_circle(arena, 11.0, col.lightened(0.3))
		elif Game.boss_defeated[i]:
			draw_arc(arena, 11.0, 0, TAU, 24, col, 3.0)
		else:
			draw_arc(arena, 11.0, 0, TAU, 24, Color(0.5, 0.5, 0.55), 2.0)
			draw_string(font, arena + Vector2(-5, 6), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.541, 0.0))
		var label_pos := c + d * (R0 + ax) * scale + d * 30.0
		var name: String = info["name"].replace(" 발전소", "")
		var mark := "★" if Game.pages[i] else "☆"
		draw_string(font, label_pos + Vector2(-40, 6), "%s %s" % [name, mark], HORIZONTAL_ALIGNMENT_CENTER, 80, 18, Color(1, 1, 1, 0.9) if on else Color(0.75, 0.78, 0.85))
	# 허브
	draw_circle(c, maxf(10.0 * scale, 12.0), Color(0.15, 0.16, 0.22))
	draw_arc(c, maxf(10.0 * scale, 12.0), 0, TAU, 32, Color(0.7, 0.75, 0.9), 2.0)
	draw_string(font, c + Vector2(-20, maxf(10.0 * scale, 12.0) + 22), "허브", HORIZONTAL_ALIGNMENT_CENTER, 40, 18, Color(1, 1, 1))
	# 내 위치
	var me := c + Vector2(player_pos.x, player_pos.z) * scale
	draw_circle(me, 8.0, Color(1, 1, 1))
	draw_circle(me, 5.0, Color(0.96, 0.722, 0.318))
	# 범례
	var lx := size.x * 0.78
	var ly := size.y * 0.2
	var rows := [
		["● 가동한 발전소", Color(1.0, 0.95, 0.7)],
		["○ 보스를 쓰러뜨림", Color(0.85, 0.9, 1.0)],
		["! 보스가 지키는 중", Color(1.0, 0.541, 0.0)],
		["★ 일지를 찾음", Color(1, 1, 1)],
		["점 = 암도 2~8 곁길", Color(0.7, 0.72, 0.8)],
		["노란 점 = 나", Color(0.96, 0.722, 0.318)],
		["흰 점 = 들판 쉼터", Color(0.902, 0.976, 1.0)],
	]
	for i in rows.size():
		draw_string(font, Vector2(lx, ly + i * 34), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, rows[i][1])
	draw_string(font, Vector2(lx, ly + rows.size() * 34 + 20), "발전소 %d / 8" % Game.plants, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1))


## 던전 지도: 지도 상자를 열었으면 모든 방, 아니면 들어가 본 방만. 층 높이에 따라 색이 다르다.
func _draw_dungeon() -> void:
	var size := get_rect().size
	var has_map := Game.dmaps.has(str(dungeon))
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	var ys: Array = []
	for rm in rooms:
		var r: Rect2 = rm["rect"]
		lo = Vector2(minf(lo.x, r.position.x), minf(lo.y, r.position.y))
		hi = Vector2(maxf(hi.x, r.end.x), maxf(hi.y, r.end.y))
		var yy: float = snappedf(float(rm["y"]), 1.0)
		if not ys.has(yy):
			ys.append(yy)
	ys.sort()
	if rooms.is_empty():
		return
	var span := hi - lo
	var area := Vector2(size.x * 0.66, size.y * 0.8)
	var sc := minf(area.x / maxf(span.x, 1.0), area.y / maxf(span.y, 1.0))
	var org := Vector2(size.x * 0.06, size.y * 0.1) + (area - span * sc) * 0.5 - lo * sc
	var title: String = Dungeons.TITLES[dungeon] if dungeon < Dungeons.TITLES.size() else "던전"
	draw_string(font, Vector2(size.x * 0.06, size.y * 0.07), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1))
	var here := -1
	for i in rooms.size():
		var rm: Dictionary = rooms[i]
		var r: Rect2 = rm["rect"]
		if r.has_point(Vector2(player_pos.x, player_pos.z)) and absf(player_pos.y - float(rm["y"])) < 4.0:
			here = i
	for i in rooms.size():
		var rm: Dictionary = rooms[i]
		var known := has_map or seen.has(i)
		if not known:
			continue
		var r: Rect2 = rm["rect"]
		var lvl := ys.find(snappedf(float(rm["y"]), 1.0))
		var t := float(lvl) / maxf(1.0, float(ys.size() - 1))
		var fill := Color(0.16, 0.2, 0.32).lerp(Color(0.36, 0.42, 0.6), t)
		if not seen.has(i):
			fill = fill.darkened(0.45)
		var rr := Rect2(org + r.position * sc, r.size * sc)
		draw_rect(rr, fill)
		var edge := Color(0.902, 0.976, 1.0, 0.9) if i == here else Color(0.6, 0.65, 0.8, 0.7)
		draw_rect(rr, edge, false, 3.0 if i == here else 1.5)
		var nm: String = rm["name"]
		if nm == "보스":
			draw_string(font, rr.get_center() + Vector2(-6, 8), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.541, 0.0))
		elif rr.size.x > 60.0:
			draw_string(font, rr.position + Vector2(4, 18), nm, HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - 8.0, 14, Color(1, 1, 1, 0.85))
	var me := org + Vector2(player_pos.x, player_pos.z) * sc
	draw_circle(me, 7.0, Color(1, 1, 1))
	draw_circle(me, 4.5, Color(0.96, 0.722, 0.318))
	var lx := size.x * 0.78
	var ly := size.y * 0.2
	var rows := [
		["열쇠 %d개" % Game.dkey(dungeon), Color(1, 1, 1)],
		["보스 열쇠: %s" % ("있음" if Game.has_bkey(dungeon) else "없음"), Color(1.0, 0.85, 0.5) if Game.has_bkey(dungeon) else Color(0.7, 0.72, 0.8)],
		["지도: %s" % ("있음" if has_map else "없음 (들어간 방만)"), Color(0.85, 0.9, 1.0)],
		["밝은 방 = 높은 층", Color(0.7, 0.72, 0.8)],
		["! = 보스", Color(1.0, 0.541, 0.0)],
		["노란 점 = 나", Color(0.96, 0.722, 0.318)],
	]
	for i in rows.size():
		draw_string(font, Vector2(lx, ly + i * 34), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, rows[i][1])
