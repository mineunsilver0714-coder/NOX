class_name Fx
## 타격 효과: 불꽃, 피해 숫자, 퍼지는 고리, 역경직(히트스톱)

const Telegraph := preload("res://scripts/telegraph.gd")

static var _font: Font
static var _stop_depth := 0


static func font() -> Font:
	if _font == null:
		_font = load("res://fonts/Galmuri11-Bold.ttf")
	return _font


static func sparks(parent: Node, pos: Vector3, dir: Vector3, color: Color, amount := 12) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = maxi(2, int(amount * Game.particles_mult()))
	p.lifetime = 0.32
	p.direction = dir if dir.length() > 0.01 else Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.5
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var m := SphereMesh.new()
	m.radius = 0.05
	m.height = 0.1
	m.radial_segments = 4
	m.rings = 2
	p.mesh = m
	p.material_override = Art.glow_material(color, 5.0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.get_tree().create_timer(1.0, false).timeout.connect(p.queue_free)


## 발밑 먼지: 작은 회색 알갱이가 옆으로 퍼지며 사라진다.
static func dust(parent: Node, pos: Vector3, amount := 4, color := Color(0.75, 0.75, 0.8), spread := 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = maxi(2, int(amount * Game.particles_mult()))
	p.lifetime = 0.4
	p.direction = Vector3(0, 0.6, 0)
	p.spread = 80.0
	p.initial_velocity_min = 0.6 * spread
	p.initial_velocity_max = 1.6 * spread
	p.gravity = Vector3(0, -1.5, 0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var m := SphereMesh.new()
	m.radius = 0.07
	m.height = 0.14
	m.radial_segments = 4
	m.rings = 2
	p.mesh = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r, color.g, color.b, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.get_tree().create_timer(0.9, false).timeout.connect(p.queue_free)


## 구르기·돌진 잔상: 현재 모습을 그 자리에 남기고 서서히 사라진다.
static func ghost(parent: Node, src: Sprite3D, tint := Color(0.6, 0.85, 1.4, 0.45), life := 0.28) -> void:
	if parent == null or src == null or src.texture == null:
		return
	var g := Sprite3D.new()
	g.texture = src.texture
	g.pixel_size = src.pixel_size
	g.offset = src.offset
	g.flip_h = src.flip_h
	g.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	g.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	g.shaded = false
	g.transparent = true
	g.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	g.modulate = tint
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(g)
	g.global_position = src.global_position
	g.scale = src.scale
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, life)
	tw.parallel().tween_property(g, "scale", Vector3(src.scale.x * 0.9, src.scale.y * 1.06, 1.0), life)
	tw.tween_callback(g.queue_free)


## 죽은 몸: 찌그러지며 사라지고, 파편과 연기가 튄다.
static func corpse(parent: Node, src: Sprite3D, tint: Color, flip_dir: float, smoke := true) -> void:
	if parent == null or src == null or src.texture == null or not parent.is_inside_tree():
		return
	var g := Sprite3D.new()
	g.texture = src.texture
	g.pixel_size = src.pixel_size
	g.offset = src.offset
	g.flip_h = src.flip_h
	g.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	g.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	g.shaded = false
	g.transparent = true
	g.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	g.modulate = Color(2.2, 2.2, 2.2, 1.0)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(g)
	g.global_position = src.global_position
	g.scale = src.scale
	var sc := src.scale
	var tw := g.create_tween()
	tw.tween_property(g, "modulate", Color(tint.r, tint.g, tint.b, 0.9), 0.06)
	tw.set_parallel(true)
	tw.tween_property(g, "scale", Vector3(sc.x * 1.45, sc.y * 0.12, 1.0), 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.06)
	tw.tween_property(g, "rotation:z", 0.35 * flip_dir, 0.32).set_delay(0.06)
	tw.tween_property(g, "modulate:a", 0.0, 0.3).set_delay(0.12)
	tw.chain().tween_callback(g.queue_free)
	if smoke:
		dust(parent, src.global_position + Vector3(0, 0.3, 0), 10, Color(0.45, 0.45, 0.5), 1.6)


static func number(parent: Node, pos: Vector3, text: String, color: Color, size := 52) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = font()
	l.font_size = size
	l.outline_size = 14
	l.modulate = color
	l.outline_modulate = Color(0, 0, 0, 0.95)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.011
	l.render_priority = 10
	l.outline_render_priority = 9
	parent.add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.2, 0.2), 0, 0)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y + 0.9, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.25).set_delay(0.35)
	tw.tween_callback(l.queue_free)


static func ring(parent: Node, pos: Vector3, color: Color, radius: float, time := 0.3) -> void:
	var t := Telegraph.new()
	parent.add_child(t)
	t.global_position = pos
	t.circle(1.0)
	t.show_at(color)
	t.set_base_alpha(0.0)
	t.set_progress(0.0)
	t.scale = Vector3(0.2, 1, 0.2)
	var tw := t.create_tween()
	tw.tween_property(t, "scale", Vector3(radius, 1, radius), time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(t.set_alpha, 1.5, 0.0, time)
	tw.tween_callback(t.queue_free)


## 타격 순간 아주 잠깐 시간을 멈춰 손맛을 준다.
static func hitstop(tree: SceneTree, seconds: float) -> void:
	_stop_depth += 1
	Engine.time_scale = 0.05
	tree.create_timer(seconds, true, false, true).timeout.connect(func():
		_stop_depth -= 1
		if _stop_depth <= 0:
			_stop_depth = 0
			Engine.time_scale = 1.0)
