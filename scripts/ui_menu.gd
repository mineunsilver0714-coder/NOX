extends CanvasLayer
## 타이틀 화면과 일시정지 메뉴 (지도 · 일지 · 설정 · 조작법)

var main: Node
var font: Font
var font_b: Font
var root: Control
var dim: ColorRect
var title_box: Control
var press_label: Label
var title_menu: VBoxContainer
var pause_box: Control
var tabs: HBoxContainer
var content: Control
var current_tab := ""
var is_open := false
var in_title := false
var _press_t := 0.0
var _waiting_press := false


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = load("res://fonts/Galmuri11.ttf")
	font_b = load("res://fonts/Galmuri11-Bold.ttf")
	var theme := Theme.new()
	theme.default_font = font_b
	theme.default_font_size = 22
	var normal := _style(Color(0.06, 0.07, 0.11, 0.92), Color(0.5, 0.55, 0.7, 0.6))
	var hover := _style(Color(0.12, 0.14, 0.22, 0.95), Color(1.0, 0.92, 0.6, 0.9))
	var pressed := _style(Color(0.2, 0.22, 0.32, 0.95), Color(1.0, 0.92, 0.6, 1.0))
	# 초점 표시는 테두리만 (터치로 누른 뒤 남는 초점이 '선택된 버튼'처럼 보이지 않게)
	var focus := _style(Color(0, 0, 0, 0), Color(1.0, 0.92, 0.6, 0.55))
	focus.set_border_width_all(2)
	var on_style := _style(Color(0.08, 0.15, 0.2, 0.95), Color(0.55, 0.85, 1.0, 0.85))
	for t in ["Button", "OptionButton", "CheckButton"]:
		theme.set_stylebox("normal", t, normal)
		theme.set_stylebox("hover", t, hover)
		theme.set_stylebox("focus", t, focus)
		theme.set_stylebox("pressed", t, pressed)
		theme.set_stylebox("hover_pressed", t, pressed)
		theme.set_stylebox("disabled", t, normal)
		theme.set_color("font_color", t, Color(0.9, 0.92, 1.0))
		theme.set_color("font_hover_color", t, Color(1.0, 0.95, 0.7))
		theme.set_color("font_focus_color", t, Color(1.0, 0.95, 0.7))
	# 켜짐/꺼짐 스위치: 켜진 상태는 푸른 테두리 (노란 테두리는 손가락·커서가 올라간 상태만)
	theme.set_stylebox("pressed", "CheckButton", on_style)
	theme.set_stylebox("hover_pressed", "CheckButton", on_style)
	theme.set_color("font_pressed_color", "CheckButton", Color(0.8, 0.95, 1.0))
	theme.set_color("font_hover_pressed_color", "CheckButton", Color(0.8, 0.95, 1.0))
	tab_on = _style(Color(0.16, 0.17, 0.26, 0.98), Color(1.0, 0.92, 0.6, 1.0))
	tab_on.set_border_width_all(2)
	tab_on.border_width_bottom = 4
	theme.set_color("font_color", "Label", Color(0.92, 0.94, 1.0))
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = theme
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	dim = ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.02, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	visible = false


var tab_on: StyleBoxFlat     # 지금 열린 탭 표시


func _style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_content_margin_all(10)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.set_corner_radius_all(8)
	return s


func _button(text: String, cb: Callable, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(300, 52)
	b.pressed.connect(func():
		Audio.play("ui_ok", -4.0)
		cb.call())
	b.focus_entered.connect(func(): Audio.play("ui_move", -8.0))
	parent.add_child(b)
	return b


func _clear(c: Node) -> void:
	for ch in c.get_children():
		ch.queue_free()


# ---------------------------------------------------------------- 타이틀

func show_title() -> void:
	in_title = true
	visible = true
	dim.color.a = 0.25
	title_box = Control.new()
	title_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title_box)
	var logo := Label.new()
	logo.text = "N O X"
	logo.add_theme_font_override("font", font_b)
	logo.add_theme_font_size_override("font_size", 132)
	logo.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	logo.add_theme_color_override("font_outline_color", Color(0.35, 0.55, 0.9, 0.85))
	logo.add_theme_constant_override("outline_size", 18)
	logo.add_theme_color_override("font_shadow_color", Color(0.5, 0.8, 1.0, 0.5))
	logo.add_theme_constant_override("shadow_offset_y", 6)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.set_anchors_preset(Control.PRESET_TOP_WIDE)
	logo.offset_top = 70
	logo.offset_bottom = 230
	title_box.add_child(logo)
	var sub := Label.new()
	sub.text = "빛을 잃은 세계, 여덟 개의 발전소"
	sub.add_theme_font_size_override("font_size", 24)
	sub.modulate = Color(0.8, 0.85, 1.0, 0.85)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.set_anchors_preset(Control.PRESET_TOP_WIDE)
	sub.offset_top = 240
	sub.offset_bottom = 280
	title_box.add_child(sub)
	press_label = Label.new()
	press_label.text = "화면을 누르거나 아무 키나 누르세요"
	press_label.add_theme_font_size_override("font_size", 24)
	press_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	press_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	press_label.offset_top = -170
	press_label.offset_bottom = -130
	title_box.add_child(press_label)
	var foot := Label.new()
	foot.text = "Godot 4.5 · 그래픽·소리·음악은 모두 코드로 생성 · 글꼴 갈무리(OFL)"
	foot.add_theme_font_size_override("font_size", 16)
	foot.modulate = Color(1, 1, 1, 0.45)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -40
	foot.offset_bottom = -14
	title_box.add_child(foot)
	_waiting_press = true


func _open_title_menu() -> void:
	_waiting_press = false
	press_label.visible = false
	Audio.play("ui_ok", -2.0)
	title_menu = VBoxContainer.new()
	title_menu.add_theme_constant_override("separation", 10)
	title_menu.set_anchors_preset(Control.PRESET_CENTER)
	title_menu.position = Vector2(-150, -40)
	title_box.add_child(title_menu)
	var first: Button
	if Game.has_save():
		first = _button("이어하기", func(): main.call("request_start", "continue"), title_menu)
	var nb := _button("새 게임", _confirm_new, title_menu)
	if first == null:
		first = nb
	_button("설정", func(): _open_panel("설정", _build_settings), title_menu)
	_button("조작법", func(): _open_panel("조작법", _build_controls), title_menu)
	_button("만든 사람들", func(): _open_panel("만든 사람들", _build_credits), title_menu)
	first.grab_focus()


func _confirm_new() -> void:
	if not Game.has_save():
		main.call("request_start", "new")
		return
	_open_panel("새 게임", func(box: VBoxContainer):
		var l := Label.new()
		l.text = "저장된 진행이 지워집니다. 새로 시작할까요?"
		box.add_child(l)
		var b := _button("새로 시작", func(): main.call("request_start", "new"), box)
		b.grab_focus())


## 타이틀 위에 띄우는 판 (설정 등)
func _open_panel(heading: String, builder: Callable) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color(0.03, 0.04, 0.07, 0.96), Color(0.6, 0.65, 0.85, 0.7)))
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 80
	panel.offset_right = -80
	panel.offset_top = 50
	panel.offset_bottom = -50
	root.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	var h := Label.new()
	h.text = heading
	h.add_theme_font_size_override("font_size", 34)
	v.add_child(h)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)
	builder.call(box)
	var back := _button("돌아가기", func():
		panel.queue_free()
		if title_menu and is_instance_valid(title_menu) and title_menu.get_child_count() > 0:
			(title_menu.get_child(0) as Button).grab_focus(), v)
	back.set_meta("back", true)
	panel.set_meta("back_button", back)
	if box.get_child_count() == 0 or not _focus_first(box):
		back.grab_focus()


func _focus_first(c: Node) -> bool:
	for ch in c.get_children():
		if ch is Control and (ch as Control).focus_mode != Control.FOCUS_NONE and ch is BaseButton or ch is Slider:
			(ch as Control).grab_focus()
			return true
		if _focus_first(ch):
			return true
	return false


# ---------------------------------------------------------------- 일시정지

func toggle_pause() -> void:
	if in_title:
		return
	if is_open:
		close_pause()
	else:
		open_pause()


func open_pause() -> void:
	if main == null or main.get("mode") != "game" or main.get("cinematic") or main.get("dying"):
		return
	is_open = true
	visible = true
	get_tree().paused = true
	Audio.play("ui_ok", -4.0)
	dim.color.a = 0.72
	_set_game_ui(false)
	pause_box = Control.new()
	pause_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(pause_box)
	var head := Label.new()
	head.text = "일시정지"
	head.add_theme_font_size_override("font_size", 34)
	head.position = Vector2(60, 34)
	pause_box.add_child(head)
	var stats := Label.new()
	var mins := int(Game.play_time / 60.0)
	stats.text = "발전소 %d / 8 · 일지 %d / 9 · 플레이 %d분 · 쓰러짐 %d" % [Game.plants, Game.pages.count(true), mins, Game.deaths]
	stats.add_theme_font_size_override("font_size", 18)
	stats.modulate = Color(1, 1, 1, 0.7)
	stats.position = Vector2(64, 82)
	pause_box.add_child(stats)
	# 수집품 3종 (한 줄만 더한다)
	var gear_line := Label.new()
	gear_line.text = "필라멘트 %d / %d · 프리즘 %d / %d · 축전기 %d / %d" % [Game.gear_count("filament"), Game.gear_total("filament"), Game.gear_count("prism"), Game.gear_total("prism"), Game.gear_count("capacitor"), Game.gear_total("capacitor")]
	gear_line.add_theme_font_size_override("font_size", 16)
	gear_line.modulate = Color(1, 1, 1, 0.6)
	gear_line.position = Vector2(64, 104)
	pause_box.add_child(gear_line)
	tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	tabs.position = Vector2(60, 130)
	pause_box.add_child(tabs)
	var first := _tab_button("계속하기", close_pause)
	_tab_button("지도", func(): _show_tab("지도"))
	_tab_button("일지", func(): _show_tab("일지"))
	_tab_button("설정", func(): _show_tab("설정"))
	_tab_button("조작법", func(): _show_tab("조작법"))
	_tab_button("타이틀로", func():
		close_pause()
		main.call("quit_to_title"))
	content = Control.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 60
	content.offset_right = -60
	content.offset_top = 190
	content.offset_bottom = -40
	pause_box.add_child(content)
	_show_tab("지도")
	first.grab_focus()


var _ui_was := {}


func _set_game_ui(on: bool) -> void:
	for n in ["hud", "touch"]:
		var c = main.get(n) if main else null
		if c == null:
			continue
		if on:
			c.visible = _ui_was.get(n, true)
		else:
			_ui_was[n] = c.visible
			c.visible = false


func _tab_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(130, 50)
	b.pressed.connect(func():
		Audio.play("ui_ok", -4.0)
		cb.call())
	b.focus_entered.connect(func(): Audio.play("ui_move", -8.0))
	tabs.add_child(b)
	return b


func close_pause() -> void:
	if not is_open:
		return
	is_open = false
	Audio.play("ui_back", -4.0)
	get_tree().paused = false
	_set_game_ui(true)
	if pause_box and is_instance_valid(pause_box):
		pause_box.queue_free()
	dim.color.a = 0.0
	visible = in_title


func _show_tab(name: String) -> void:
	# 지금 열린 탭 버튼을 표시한다
	if tabs != null:
		for b in tabs.get_children():
			if b is Button:
				if (b as Button).text == name:
					(b as Button).add_theme_stylebox_override("normal", tab_on)
					(b as Button).add_theme_color_override("font_color", Color(1.0, 0.95, 0.7))
				else:
					(b as Button).remove_theme_stylebox_override("normal")
					(b as Button).remove_theme_color_override("font_color")
	current_tab = name
	_clear(content)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color(0.03, 0.04, 0.07, 0.9), Color(0.5, 0.55, 0.75, 0.5)))
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.add_child(panel)
	match name:
		"지도":
			var m := MapView.new()
			m.player_pos = main.get("player").global_position if main.get("player") else Vector3.ZERO
			if int(main.get("dungeon")) >= 0:
				m.dungeon = int(main.get("dungeon"))
				m.rooms = main.get("dungeon_rooms")
				m.seen = main.get("room_seen")
			panel.add_child(m)
		"일지":
			_build_journal(panel)
		_:
			var scroll := ScrollContainer.new()
			scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			panel.add_child(scroll)
			var box := VBoxContainer.new()
			box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			box.add_theme_constant_override("separation", 10)
			scroll.add_child(box)
			if name == "설정":
				_build_settings(box)
			else:
				_build_controls(box)


func _process(delta: float) -> void:
	if _waiting_press and press_label:
		_press_t += delta
		press_label.modulate.a = 0.45 + 0.55 * absf(sin(_press_t * 2.2))
	if Input.is_action_just_pressed("pause") and not in_title:
		toggle_pause()
	elif is_open and Input.is_action_just_pressed("ui_cancel") and not Input.is_action_just_pressed("pause"):
		close_pause()


func _input(event: InputEvent) -> void:
	if _waiting_press:
		var go := false
		if event is InputEventKey and event.pressed:
			go = true
		elif event is InputEventMouseButton and event.pressed:
			go = true
		elif event is InputEventScreenTouch and event.pressed:
			go = true
		elif event is InputEventJoypadButton and event.pressed:
			go = true
		if go:
			get_viewport().set_input_as_handled()
			_open_title_menu()
		return
	if in_title and event.is_action_pressed("ui_cancel"):
		# 타이틀 위의 판 닫기
		for c in root.get_children():
			if c is PanelContainer:
				var b = c.get_meta("back_button", null)
				if b:
					(b as Button).pressed.emit()
					get_viewport().set_input_as_handled()
					return


# ---------------------------------------------------------------- 설정

func _build_settings(box: VBoxContainer) -> void:
	_section(box, "그래픽")
	_option(box, "그래픽 품질", ["낮음", "중간", "높음", "사용자 지정"], ["low", "medium", "high", "custom"].find(str(Game.settings.get("quality", "high"))), func(i):
		if i < 3:
			Game.apply_preset(["low", "medium", "high"][i])
			Game.save_settings()
			_refresh_settings(box))
	_slider(box, "렌더 해상도", "render_scale", 0.5, 1.0, 0.05, true)
	_check(box, "그림자", "shadows")
	_check(box, "블룸 (빛 번짐)", "bloom")
	_check(box, "피사계 심도 (먼 곳 흐림)", "dof")
	_option(box, "픽셀 도트 (계단 외곽선)", ["끔", "굵게", "가늘게"], int(Game.settings.get("pixel", 1)), func(i): Game.set_setting("pixel", i))
	_option(box, "안티에일리어싱", ["끔", "2배", "4배"], int(Game.settings.get("msaa", 0)), func(i): Game.set_setting("msaa", i))  # 픽셀 도트를 켜면 꺼진다
	_slider(box, "밝기", "brightness", 0.6, 1.6, 0.05, true)
	_slider(box, "채도 (색 진하기)", "saturation", 0.0, 2.0, 0.05, true)
	_slider(box, "대비", "contrast", 0.6, 1.6, 0.05, true)
	_slider(box, "파티클 양", "particles", 0.0, 1.0, 0.1, true)
	_check(box, "FPS 표시", "show_fps")
	_section(box, "소리")
	_slider(box, "전체 음량", "vol_master", 0.0, 1.0, 0.05, true)
	_slider(box, "음악", "vol_music", 0.0, 1.0, 0.05, true)
	_slider(box, "효과음", "vol_sfx", 0.0, 1.0, 0.05, true)
	_section(box, "게임")
	_check(box, "화면 흔들림", "shake")
	_check(box, "쉬움 모드 (공격 예고가 길고 체력 +2)", "easy")
	_check(box, "도움말 표시", "hints")
	_slider(box, "터치 버튼 크기", "touch_scale", 0.7, 1.4, 0.05, true)


func _refresh_settings(box: VBoxContainer) -> void:
	var parent := box.get_parent()
	_clear(box)
	await get_tree().process_frame
	_build_settings(box)
	if parent:
		_focus_first(box)


func _section(box: VBoxContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	box.add_child(l)


func _row(box: VBoxContainer, label: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(380, 0)
	h.add_child(l)
	box.add_child(h)
	return h


func _check(box: VBoxContainer, label: String, key: String) -> void:
	var h := _row(box, label)
	var c := CheckButton.new()
	c.button_pressed = bool(Game.settings.get(key, false))
	c.text = "켜짐" if c.button_pressed else "꺼짐"
	c.toggled.connect(func(on: bool):
		c.text = "켜짐" if on else "꺼짐"
		Audio.play("ui_move", -6.0)
		Game.set_setting(key, on)
		if key == "easy":
			Game.changed.emit())
	h.add_child(c)


func _slider(box: VBoxContainer, label: String, key: String, lo: float, hi: float, step: float, percent: bool) -> void:
	var h := _row(box, label)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Game.settings.get(key, hi))
	s.custom_minimum_size = Vector2(320, 36)
	s.focus_mode = Control.FOCUS_ALL
	var v := Label.new()
	v.custom_minimum_size = Vector2(80, 0)
	v.text = "%d%%" % int(round(s.value * 100)) if percent else str(s.value)
	s.value_changed.connect(func(x: float):
		v.text = "%d%%" % int(round(x * 100)) if percent else str(x)
		Game.set_setting(key, x)
		if key.begins_with("vol_"):
			Audio.play("ui_move", -6.0))
	h.add_child(s)
	h.add_child(v)


func _option(box: VBoxContainer, label: String, items: Array, selected: int, cb: Callable) -> void:
	var h := _row(box, label)
	var o := OptionButton.new()
	for it in items:
		o.add_item(it)
	o.selected = maxi(0, selected)
	o.custom_minimum_size = Vector2(240, 44)
	o.item_selected.connect(func(i: int):
		Audio.play("ui_ok", -6.0)
		cb.call(i))
	h.add_child(o)


# ---------------------------------------------------------------- 조작법·일지·크레딧

func _build_controls(box: VBoxContainer) -> void:
	var rows := [
		["이동", "WASD / 방향키", "왼쪽 스틱 / 십자키", "화면 왼쪽을 끌기"],
		["점프", "Space", "A", "점프"],
		["구르기 (무적)", "Shift", "B", "구르기"],
		["공격 · 3연타", "J / 좌클릭 연타", "X / RB / RT", "공격 연타"],
		["모아베기 (회전)", "공격을 길게 눌렀다 놓기", "공격 길게", "공격 길게"],
		["패리", "K / 우클릭", "LB / LT", "패리"],
		["회복", "Q", "Select", "회복"],
		["상호작용", "E", "Y", "조사"],
		["보조 축전기 (얻은 뒤)", "R", "R3 (오른쪽 스틱 누르기)", "축전"],
		["일시정지", "Esc / P", "Start", "메뉴 버튼 (위 가운데)"],
	]
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 10)
	for h in ["동작", "키보드", "게임패드", "터치"]:
		var l := Label.new()
		l.text = h
		l.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
		grid.add_child(l)
	for r in rows:
		for c in r:
			var l := Label.new()
			l.text = c
			grid.add_child(l)
	box.add_child(grid)
	var tips := Label.new()
	tips.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tips.custom_minimum_size = Vector2(900, 0)
	tips.text = "\n흰 표시 = 패리 가능 · 빨간 표시 = 굴러서 피하기 · 퍼지는 고리 = 점프로 넘기\n흰 탄은 패리로 되받아칠 수 있다. 보스에게 맞히면 비틀거린다.\n보스는 비틀거릴 때 약점이 내려온다. 약점을 모두 터뜨리면 쓰러진다."
	tips.modulate = Color(0.85, 0.9, 1.0)
	box.add_child(tips)


func _build_journal(panel: PanelContainer) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	panel.add_child(h)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.custom_minimum_size = Vector2(280, 0)
	h.add_child(list)
	var text := RichTextLabel.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.bbcode_enabled = true
	text.add_theme_font_override("normal_font", font)
	text.add_theme_font_override("bold_font", font_b)
	text.add_theme_font_size_override("normal_font_size", 22)
	text.add_theme_font_size_override("bold_font_size", 30)
	h.add_child(text)
	var order := [8, 0, 1, 2, 3, 4, 5, 6, 7]
	var first: Button
	for i in order:
		var found: bool = Game.pages[i]
		var title: String = WorldData.PAGES[i][0] if found else "??? (%s)" % ("허브" if i == 8 else WorldData.PLANTS[i]["area"])
		var b := Button.new()
		b.text = title
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(280, 44)
		b.clip_text = true
		var idx: int = i
		var show := func():
			if Game.pages[idx]:
				text.text = "[b]%s[/b]\n\n%s" % [WorldData.PAGES[idx][0], WorldData.PAGES[idx][1]]
			else:
				text.text = "[b]아직 찾지 못했다[/b]\n\n%s" % ("허브 쉼터 근처를 살펴보자." if idx == 8 else "%s의 가장 깊은 곳(암도 8)에 있다." % WorldData.PLANTS[idx]["area"])
		b.pressed.connect(show)
		b.focus_entered.connect(show)
		list.add_child(b)
		if first == null:
			first = b
	if first:
		first.pressed.emit()


func _build_credits(box: VBoxContainer) -> void:
	for line in WorldData.CREDITS:
		var l := Label.new()
		l.text = line
		box.add_child(l)
