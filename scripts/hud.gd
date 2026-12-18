extends CanvasLayer
## 화면 표시: 체력(하트)·플라스크·광자·무기, 발전소 8개 불빛, 암도, 지역 이름, 보스 약점,
## 도움말, 큰 제목, 무기 강화 카드, 엔딩 크레딧, FPS

var font: Font
var font_b: Font
var root: Control
var hearts: Control
var info: Label
var tool_label: Label   # 보조 축전기 쿨다운 (작게)
var plants_row: Control
var dark_label: Label
var prompt: Label
var msg: Label
var hint_box: PanelContainer
var hint_label: Label
var banner: Label
var banner_sub: Label
var title_label: Label
var title_sub: Label
var boss_box: Control
var boss_name: Label
var boss_pips: Control
var fps_label: Label
var fade: ColorRect
var hurt: ColorRect
var card: PanelContainer
var credits_box: Control
var _msg_t := 0.0
var _hint_t := 0.0
var _banner_t := 0.0
var _title_t := 0.0
var _boss_done := 0
var _boss_total := 0
var _ghost := -1.0
var _hp_prev := -1
var _ghost_tw: Tween

const AMBER := Color(0.96, 0.722, 0.318)
const PHOTON := Color(0.902, 0.976, 1.0)
const CIRCUIT := Color(0.8, 0.86, 1.0, 0.75)


func _ready() -> void:
	font = load("res://fonts/Galmuri11.ttf")
	font_b = load("res://fonts/Galmuri11-Bold.ttf")
	var theme := Theme.new()
	theme.default_font = font_b
	theme.default_font_size = 22
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	add_child(root)

	hurt = _rect(Color(0, 0, 0, 0))
	fade = _rect(Color(0, 0, 0, 0))

	# 왼쪽 위: 하트 + 정보
	hearts = Control.new()
	hearts.position = Vector2(22, 18)
	hearts.size = Vector2(400, 30)
	hearts.draw.connect(_draw_hearts)
	root.add_child(hearts)
	info = _label(Vector2(22, 52), 22, HORIZONTAL_ALIGNMENT_LEFT)
	tool_label = _label(Vector2(22, 166), 16, HORIZONTAL_ALIGNMENT_LEFT)
	tool_label.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))
	tool_label.visible = false
	# 오른쪽 위: 발전소 8개
	plants_row = Control.new()
	plants_row.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	plants_row.position = Vector2(-300, 20)
	plants_row.size = Vector2(280, 60)
	plants_row.draw.connect(_draw_plants)
	root.add_child(plants_row)
	dark_label = _label(Vector2(0, 0), 22, HORIZONTAL_ALIGNMENT_RIGHT)
	dark_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	dark_label.position = Vector2(-300, 62)
	dark_label.size = Vector2(280, 30)
	# 가운데 아래: 상호작용
	prompt = _label(Vector2.ZERO, 22, HORIZONTAL_ALIGNMENT_CENTER)
	_center(prompt, -120, true)
	# 가운데: 메시지
	msg = _label(Vector2.ZERO, 26, HORIZONTAL_ALIGNMENT_CENTER)
	_center(msg, 120, false)
	# 위 가운데: 지역 이름
	banner = _label(Vector2.ZERO, 40, HORIZONTAL_ALIGNMENT_CENTER)
	_center(banner, 90, false, true)
	banner_sub = _label(Vector2.ZERO, 22, HORIZONTAL_ALIGNMENT_CENTER)
	_center(banner_sub, 140, false, true)
	banner_sub.modulate = Color(0.85, 0.9, 1.0, 0.0)
	banner.modulate.a = 0.0
	# 큰 제목 (보스 등장, 엔딩 등)
	title_label = _label(Vector2.ZERO, 66, HORIZONTAL_ALIGNMENT_CENTER)
	_center(title_label, -40, false)
	title_label.add_theme_constant_override("outline_size", 12)
	title_sub = _label(Vector2.ZERO, 24, HORIZONTAL_ALIGNMENT_CENTER)
	_center(title_sub, 30, false)
	title_label.modulate.a = 0.0
	title_sub.modulate.a = 0.0
	# 보스 막대
	boss_box = Control.new()
	boss_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	boss_box.position = Vector2(-300, -78)
	boss_box.size = Vector2(600, 60)
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(boss_box)
	boss_name = Label.new()
	boss_name.add_theme_font_size_override("font_size", 22)
	boss_name.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	boss_name.add_theme_constant_override("outline_size", 8)
	boss_name.size = Vector2(600, 26)
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_box.add_child(boss_name)
	boss_pips = Control.new()
	boss_pips.position = Vector2(0, 30)
	boss_pips.size = Vector2(600, 24)
	boss_pips.draw.connect(_draw_pips)
	boss_box.add_child(boss_pips)
	boss_box.visible = false
	# 도움말 상자
	hint_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.1, 0.82)
	sb.border_color = Color(0.8, 0.85, 1.0, 0.5)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(12)
	sb.set_corner_radius_all(4)
	hint_box.add_theme_stylebox_override("panel", sb)
	hint_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint_box.position = Vector2(-330, -196)
	hint_box.size = Vector2(660, 0)
	hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label = Label.new()
	hint_label.add_theme_font_size_override("font_size", 20)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.custom_minimum_size = Vector2(636, 0)
	hint_box.add_child(hint_label)
	hint_box.modulate.a = 0.0
	root.add_child(hint_box)
	fps_label = _label(Vector2(0, 0), 16, HORIZONTAL_ALIGNMENT_RIGHT)
	fps_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fps_label.position = Vector2(-140, -30)
	fps_label.size = Vector2(120, 20)
	fps_label.visible = false

	Game.message.connect(show_message)
	Game.changed.connect(refresh)
	Game.hurt_flash.connect(_on_hurt)
	Game.hint.connect(show_hint)
	Game.device_changed.connect(refresh)
	refresh()


func _rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(r)
	return r


func _label(pos: Vector2, size: int, align: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	return l


## 화면 가운데에 걸친 넓은 글상자 (from_bottom이면 아래쪽 기준, top이면 위쪽 기준)
func _center(l: Label, y: float, from_bottom: bool, top := false) -> void:
	if from_bottom:
		l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_left = 0
		l.offset_right = 0
		l.offset_top = y - 40
		l.offset_bottom = y
	elif top:
		l.set_anchors_preset(Control.PRESET_TOP_WIDE)
		l.offset_left = 0
		l.offset_right = 0
		l.offset_top = y
		l.offset_bottom = y + 60
	else:
		l.set_anchors_preset(Control.PRESET_CENTER)
		l.anchor_left = 0.0
		l.anchor_right = 1.0
		l.offset_left = 0
		l.offset_right = 0
		l.offset_top = -y - 40
		l.offset_bottom = -y + 40
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


# ---------------------------------------------------------------- 그리기

func _draw_hearts() -> void:
	# 전구 곡선(폐쇄 캡슐) 안에 호박색 게이지, 줄어들면 0.25초 뒤 따라오는 잔상 바
	var total := maxi(Game.eff_max_hp(), 1)
	var w := clampf(total * 26.0, 120.0, 380.0)
	var h := 11.0
	var top := 8.0
	var r := h * 0.5
	var cur := clampf(float(Game.hp) / total, 0.0, 1.0)
	var gh := clampf((_ghost if _ghost >= 0.0 else float(Game.hp)) / total, 0.0, 1.0)
	hearts.draw_rect(Rect2(r, top + 2.0, w - h, h - 4.0), Color(0, 0, 0, 0.45))
	if gh > cur:
		hearts.draw_rect(Rect2(r, top + 2.0, (w - h) * gh, h - 4.0), Color(AMBER.r, AMBER.g, AMBER.b, 0.38))
	hearts.draw_rect(Rect2(r, top + 2.0, (w - h) * cur, h - 4.0), AMBER)
	if total <= 24:
		for i in range(1, total):
			var tx := r + (w - h) * i / float(total)
			hearts.draw_line(Vector2(tx, top + 2.0), Vector2(tx, top + h - 2.0), Color(0, 0, 0, 0.55), 1.0)
	# 스태미나: HP 아래 얇은 막대 (지치면 주황으로 깜빡인다)
	var sm := Game.stamina_max()
	var sw := clampf(sm * 1.6, 120.0, 300.0)
	var sk := clampf(Game.stamina / sm, 0.0, 1.0)
	var scol := Color(0.62, 0.92, 0.55) if not Game.exhausted else Color(1.0, 0.541, 0.0, 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.008)))
	hearts.draw_rect(Rect2(r, top + h + 4.0, sw, 4.0), Color(0, 0, 0, 0.45))
	hearts.draw_rect(Rect2(r, top + h + 4.0, sw * sk, 4.0), scol)
	hearts.draw_arc(Vector2(r, top + r), r, PI * 0.5, PI * 1.5, 12, CIRCUIT, 1.5)
	hearts.draw_arc(Vector2(w - r, top + r), r, -PI * 0.5, PI * 0.5, 12, CIRCUIT, 1.5)
	hearts.draw_line(Vector2(r, top), Vector2(w - r, top), CIRCUIT, 1.5)
	hearts.draw_line(Vector2(r, top + h), Vector2(w - r, top + h), CIRCUIT, 1.5)
	# 회로선 꼬리
	hearts.draw_line(Vector2(w + 2, top + r), Vector2(w + 18, top + r), Color(CIRCUIT.r, CIRCUIT.g, CIRCUIT.b, 0.4), 1.0)


func _heart(c: Control, at: Vector2, filled: bool) -> void:
	# 픽셀 하트 (7x6 칸 × 4px)
	var rows := [".XX.XX.", "XXXXXXX", "XXXXXXX", ".XXXXX.", "..XXX..", "...X..."]
	var col := AMBER if filled else Color(0.25, 0.25, 0.3)
	var outline := Color(0, 0, 0)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] == "X":
				c.draw_rect(Rect2(at + Vector2(x * 3.5 - 1, y * 3.5 - 1), Vector2(5.5, 5.5)), outline)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] == "X":
				c.draw_rect(Rect2(at + Vector2(x * 3.5, y * 3.5), Vector2(3.5, 3.5)), col)


func _draw_plants() -> void:
	for i in Game.PLANT_COUNT:
		var center := Vector2(16 + i * 34, 18)
		var col: Color = WorldData.PLANTS[i]["color"]
		var on: bool = Game.plant_active[i] if i < Game.plant_active.size() else false
		plants_row.draw_circle(center, 13, Color(0, 0, 0, 0.6))
		if on:
			plants_row.draw_circle(center, 10, col.lightened(0.35))
			plants_row.draw_circle(center, 5, Color(1, 1, 1, 0.9))
		else:
			plants_row.draw_arc(center, 10, 0, TAU, 20, col.darkened(0.3), 2.0)
			if Game.boss_defeated[i]:
				plants_row.draw_circle(center, 3, col)


func _draw_pips() -> void:
	if _boss_total <= 0:
		return
	var w := 26.0
	var start := 300.0 - _boss_total * w * 0.5
	for i in _boss_total:
		var c := Vector2(start + i * w + w * 0.5, 10)
		boss_pips.draw_circle(c, 9, Color(0, 0, 0, 0.7))
		if i < _boss_done:
			boss_pips.draw_arc(c, 7, 0, TAU, 16, Color(0.6, 0.6, 0.7), 2.0)
		else:
			boss_pips.draw_circle(c, 7, Color(0.85, 0.95, 1.0))


# ---------------------------------------------------------------- 갱신

func refresh() -> void:
	var cur := float(Game.hp)
	if _ghost < 0.0 or cur >= _ghost:
		if _ghost_tw != null and is_instance_valid(_ghost_tw):
			_ghost_tw.kill()
		_ghost = cur
	elif Game.hp < _hp_prev:
		if _ghost_tw != null and is_instance_valid(_ghost_tw):
			_ghost_tw.kill()
		_ghost_tw = create_tween()
		_ghost_tw.tween_interval(0.25)
		_ghost_tw.tween_method(_set_ghost, _ghost, cur, 0.4)
	_hp_prev = Game.hp
	hearts.queue_redraw()
	plants_row.queue_redraw()
	info.add_theme_color_override("font_color", PHOTON)
	var lines := [
		"● %d" % Game.photons + ("  (-%d)" % Game.pending if Game.pending > 0 else ""),
		"◇ %d/%d  [%s]" % [Game.flasks, Game.flask_max, Game.key_label("heal")],
		"%s ×%.2f" % [Game.weapon_name(), Game.weapon_mult()],
		"%d/%d" % [Game.banked, Game.bank_cap()],
	]
	# 던전 안: 작은 열쇠 수 · 보스 열쇠 · 지도
	if Game.current_area >= Game.DUNGEON_BASE:
		var dd := Game.current_area - Game.DUNGEON_BASE
		var dl := "열쇠 %d" % Game.dkey(dd)
		if Game.has_bkey(dd):
			dl += "  · 보스 열쇠"
		if Game.dmaps.has(str(dd)):
			dl += "  · 지도"
		lines.append(dl)
	info.text = "\n".join(lines)


func _set_ghost(v: float) -> void:
	_ghost = v
	if hearts != null and is_instance_valid(hearts):
		hearts.queue_redraw()


func set_darkness(dk: int) -> void:
	if dk <= 0:
		dark_label.text = ""
		return
	var bar := ""
	for i in 8:
		bar += "■" if i < dk else "□"
	dark_label.text = "암도 %d  %s" % [dk, bar]
	dark_label.modulate = Color(1, 1, 1, 0.55 + dk * 0.05)


func set_prompt(t: String) -> void:
	prompt.text = t.replace("(E)", Game.interact_hint())


func set_boss(n: String, done: int, total: int) -> void:
	if total <= 0:
		boss_box.visible = false
		return
	boss_box.visible = true
	boss_name.text = n
	if done != _boss_done or total != _boss_total:
		_boss_done = done
		_boss_total = total
		boss_pips.queue_redraw()


func set_fps_visible(on: bool) -> void:
	fps_label.visible = on


func show_message(t: String, duration: float) -> void:
	msg.text = t
	msg.modulate.a = 1.0
	_msg_t = duration


func show_hint(t: String) -> void:
	hint_label.text = t
	hint_box.modulate.a = 1.0
	_hint_t = 6.0
	Audio.play("message", -4.0)


func area_banner(n: String, sub: String) -> void:
	banner.text = n
	banner_sub.text = sub
	_banner_t = 3.2


func big_title(t: String, sub: String, duration: float) -> void:
	title_label.text = t
	title_sub.text = sub
	_title_t = duration


func fade_to(a: float, time: float) -> void:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", a, time)


## 맞았을 때 화면이 잠깐 어두워진다 (빨강은 회피 전용 예고에만 쓴다)
func _on_hurt() -> void:
	hurt.color = Color(0, 0, 0, 0.45)
	var tw := create_tween()
	tw.tween_property(hurt, "color:a", 0.0, 0.35)


## 발전소 가동 직후의 무기 강화 카드
func weapon_card(old_name: String, new_name: String, col: Color, plant: String) -> void:
	if card != null and is_instance_valid(card):
		card.queue_free()
	card = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.09, 0.9)
	sb.border_color = col
	sb.set_border_width_all(3)
	sb.set_content_margin_all(22)
	card.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	var l1 := Label.new()
	l1.text = "%s 가동" % plant
	l1.add_theme_font_size_override("font_size", 20)
	l1.modulate = Color(0.8, 0.85, 0.95)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l1)
	# 무기 이름이 "랜턴 단검 · 광원"으로 길어져서 위에 무기 이름, 큰 글씨로는 광원만 보여 준다
	var lw := Label.new()
	lw.text = "랜턴 단검"
	lw.add_theme_font_size_override("font_size", 18)
	lw.add_theme_color_override("font_color", col.lightened(0.5))
	lw.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(lw)
	var l2 := Label.new()
	l2.text = "%s  →  %s" % [old_name.get_slice(" · ", old_name.get_slice_count(" · ") - 1), new_name.get_slice(" · ", new_name.get_slice_count(" · ") - 1)]
	l2.add_theme_font_size_override("font_size", 36)
	l2.add_theme_color_override("font_color", col.lightened(0.3))
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l2)
	var l3 := Label.new()
	l3.text = "공격력 ×%.2f · 화면에 색이 %d%% 돌아왔다" % [Game.weapon_mult(), int(Game.plants / 8.0 * 100)] + " · 사거리 ×%.2f" % Game.weapon_reach()
	l3.add_theme_font_size_override("font_size", 18)
	l3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l3.custom_minimum_size = Vector2(560, 0)
	v.add_child(l3)
	card.set_anchors_preset(Control.PRESET_CENTER)
	root.add_child(card)
	card.position = Vector2(-310, -40)
	card.size = Vector2(620, 0)
	card.modulate.a = 0.0
	card.scale = Vector2(0.9, 0.9)
	card.pivot_offset = Vector2(310, 60)
	var tw := create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.25)
	tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	tw.tween_interval(2.6)
	tw.tween_property(card, "modulate:a", 0.0, 0.5)
	tw.tween_callback(card.queue_free)


## 엔딩 크레딧이 아래에서 위로 흐른다
func credits(lines: Array, play_time: float, deaths: int, kills: int) -> void:
	if credits_box != null and is_instance_valid(credits_box):
		credits_box.queue_free()
	credits_box = Control.new()
	credits_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	credits_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(credits_box)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	credits_box.add_child(bg)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.set_anchors_preset(Control.PRESET_CENTER_TOP)
	v.size = Vector2(900, 0)
	v.position = Vector2(-450, get_viewport().get_visible_rect().size.y + 20)
	credits_box.add_child(v)
	var all := lines.duplicate()
	var mins := int(play_time / 60.0)
	all.append("")
	all.append("플레이 시간 %d시간 %d분 · 쓰러진 횟수 %d · 물리친 몹 %d" % [mins / 60, mins % 60, deaths, kills])
	for i in all.size():
		var l := Label.new()
		l.text = all[i]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 48 if i == 0 else 24)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		l.add_theme_constant_override("outline_size", 8)
		l.custom_minimum_size = Vector2(900, 0)
		v.add_child(l)
	var tw := create_tween()
	tw.tween_property(bg, "color:a", 0.55, 1.5)
	tw.parallel().tween_property(v, "position:y", -float(all.size() * 44 + 100), 34.0)
	tw.tween_property(credits_box, "modulate:a", 0.0, 1.5)
	tw.tween_callback(credits_box.queue_free)


func _process(delta: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= delta
		msg.modulate.a = clampf(_msg_t / 0.5, 0.0, 1.0)
	# 지역 이름(배너)이 떠 있는 동안은 메시지를 아래로 내려 겹치지 않게
	var push := 110.0 if _banner_t > 0.0 else 0.0
	msg.offset_top = -160.0 + push
	msg.offset_bottom = -80.0 + push
	if _hint_t > 0.0:
		_hint_t -= delta
		hint_box.modulate.a = clampf(_hint_t / 0.6, 0.0, 1.0)
	if _banner_t > 0.0:
		_banner_t -= delta
		var a := clampf(minf((3.2 - _banner_t) / 0.4, _banner_t / 0.8), 0.0, 1.0)
		banner.modulate.a = a
		banner_sub.modulate.a = a * 0.9
	if _title_t > 0.0:
		_title_t -= delta
		var a2 := clampf(_title_t / 0.6, 0.0, 1.0)
		title_label.modulate.a = a2
		title_sub.modulate.a = a2 * 0.9
	if fps_label.visible:
		fps_label.text = "FPS %d" % Engine.get_frames_per_second()
	if Game.stamina < Game.stamina_max() or Game.exhausted:
		hearts.queue_redraw()
	tool_label.visible = Game.has_tool()
	if tool_label.visible:
		tool_label.text = ("축전 [%s]" % Game.key_label("tool")) if Game.tool_cd <= 0.0 else ("축전 %d초" % int(ceil(Game.tool_cd)))
