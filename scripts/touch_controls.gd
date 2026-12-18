extends Control
## 터치 조작: 왼쪽 화면 어디든 누르면 생기는 가상 조이스틱 + 오른쪽 버튼 6개.
## 터치스크린 기기에서는 자동으로 보이고, PC에서는 F3으로 켜고 끌 수 있다.

const BUTTONS := [
	# [동작, 표시 글자, 오른쪽 아래 모서리에서 떨어진 위치, 반지름]
	["attack", "공격", Vector2(150, 150), 72.0],
	["roll", "구르기", Vector2(300, 95), 50.0],
	["jump", "점프", Vector2(110, 315), 50.0],
	["parry", "패리", Vector2(290, 245), 46.0],
	["interact", "조사", Vector2(230, 400), 40.0],
	["heal", "회복", Vector2(80, 450), 36.0],
	["tool", "축전", Vector2(370, 400), 34.0],
]
const STICK_RADIUS := 80.0

var stick_index := -1
var stick_origin := Vector2.ZERO
var stick_pos := Vector2.ZERO
var pressed := {}          # 손가락 번호 → 동작 이름
var interact_ready := false
var font: Font
var scale_factor := 1.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = load("res://fonts/Galmuri11-Bold.ttf")
	visible = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")


func set_scale_factor(v: float) -> void:
	scale_factor = v
	queue_redraw()


func _button_center(b: Array) -> Vector2:
	var size := get_viewport().get_visible_rect().size
	var off: Vector2 = b[2]
	return Vector2(size.x - off.x * scale_factor, size.y - off.y * scale_factor)


func _pause_center() -> Vector2:
	var size := get_viewport().get_visible_rect().size
	return Vector2(size.x * 0.5, 40)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F3:
		visible = not visible
		_release_all()
		return
	if event is InputEventScreenTouch:
		if not visible:
			visible = true
		if Game.device != "touch":
			Game.device = "touch"
			Game.device_changed.emit()
		var e := event as InputEventScreenTouch
		if e.pressed:
			_touch_down(e.index, e.position)
		else:
			_touch_up(e.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and visible:
		var d := event as InputEventScreenDrag
		if d.index == stick_index:
			stick_pos = d.position
			_apply_stick()
		get_viewport().set_input_as_handled()


func _touch_down(index: int, pos: Vector2) -> void:
	if pos.distance_to(_pause_center()) < 40:
		Input.action_press("pause")
		get_tree().create_timer(0.1, true).timeout.connect(func(): Input.action_release("pause"))
		return
	for b in BUTTONS:
		if b[0] == "tool" and not Game.has_tool():
			continue
		var r: float = b[3] * scale_factor
		if pos.distance_to(_button_center(b)) <= r * 1.15:
			pressed[index] = b[0]
			Input.action_press(b[0])
			queue_redraw()
			return
	var size := get_viewport().get_visible_rect().size
	if pos.x < size.x * 0.5 and stick_index == -1:
		stick_index = index
		stick_origin = pos
		stick_pos = pos
		_apply_stick()


func _touch_up(index: int) -> void:
	if pressed.has(index):
		Input.action_release(pressed[index])
		pressed.erase(index)
	if index == stick_index:
		stick_index = -1
		_apply_stick()
	queue_redraw()


func _release_all() -> void:
	for i in pressed:
		Input.action_release(pressed[i])
	pressed.clear()
	stick_index = -1
	_apply_stick()


func _apply_stick() -> void:
	var v := Vector2.ZERO
	if stick_index != -1:
		v = (stick_pos - stick_origin) / STICK_RADIUS
		if v.length() > 1.0:
			v = v.normalized()
		if v.length() < 0.15:
			v = Vector2.ZERO
	_set_axis("move_left", "move_right", v.x)
	_set_axis("move_up", "move_down", v.y)
	queue_redraw()


func _set_axis(neg: String, pos: String, value: float) -> void:
	if value < 0.0:
		Input.action_press(neg, -value)
		Input.action_release(pos)
	elif value > 0.0:
		Input.action_press(pos, value)
		Input.action_release(neg)
	else:
		Input.action_release(neg)
		Input.action_release(pos)


func set_interact_ready(on: bool) -> void:
	if on != interact_ready:
		interact_ready = on
		queue_redraw()


func _draw() -> void:
	if stick_index != -1:
		draw_circle(stick_origin, STICK_RADIUS, Color(1, 1, 1, 0.08))
		draw_arc(stick_origin, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.35), 2.0)
		var knob := stick_origin + (stick_pos - stick_origin).limit_length(STICK_RADIUS)
		draw_circle(knob, 34, Color(1, 1, 1, 0.35))
	else:
		var size := get_viewport().get_visible_rect().size
		var hint := Vector2(170, size.y - 160)
		draw_arc(hint, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.15), 2.0)
		draw_circle(hint, 30, Color(1, 1, 1, 0.1))
	var held := pressed.values()
	var pc := _pause_center()
	# 일시정지(메뉴) 버튼: 글꼴에 ☰ 글자가 없어 네모로 보이던 것을 선 세 개로 직접 그린다
	var pr := 28.0 * scale_factor
	draw_circle(pc, pr, Color(0.06, 0.07, 0.11, 0.55))
	draw_arc(pc, pr, 0, TAU, 40, Color(1, 1, 1, 0.55), 2.0)
	for i in 3:
		var yy := (i - 1) * pr * 0.32
		draw_line(pc + Vector2(-pr * 0.42, yy), pc + Vector2(pr * 0.42, yy), Color(1, 1, 1, 0.9), maxf(2.5, pr * 0.11), true)
	for b in BUTTONS:
		if b[0] == "tool" and not Game.has_tool():
			continue
		var c := _button_center(b)
		var r: float = b[3] * scale_factor
		var on: bool = held.has(b[0])
		var fill := Color(1, 1, 1, 0.32 if on else 0.12)
		if b[0] == "interact" and interact_ready:
			fill = Color(1.0, 0.9, 0.5, 0.4)
		draw_circle(c, r, fill)
		draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.45), 2.0)
		if font != null:
			var fs := 18 if r > 45.0 else 15
			var text: String = b[1]
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, c + Vector2(-w * 0.5, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.85))
