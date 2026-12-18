extends Node3D
## 게임의 흐름: 타이틀(허브) → 허브 게이트 → 구역(Stage 1~8) 씬 → 보스 → 발전소 가동 → 귀환 포탈 → 허브 → 최종전 → 엔딩
## 이 스크립트는 허브 씬(area = -1)과 구역 씬 8개(area = 0~7)가 함께 쓴다. 씬마다 자기 구역만 짓는다.

## -1: 허브, 0~7: 구역 (scenes/stage_1~8.tscn)
@export var area := -1
var dungeon := -1            # 던전 씬이면 구역 번호 (area - 10)
var dungeon_rooms: Array = []
var room_seen := {}          # 던전에서 들어가 본 방 (지도에 그린다)

const Player := preload("res://scripts/player.gd")
const Boss := preload("res://scripts/boss.gd")
const Pickup := preload("res://scripts/pickup.gd")
const Interactable := preload("res://scripts/interactable.gd")
const Hud := preload("res://scripts/hud.gd")
const Menu := preload("res://scripts/ui_menu.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")
const BG_SHADER := preload("res://scripts/background.gdshader")
const Spinner := preload("res://scripts/gimmicks/spinner.gd")

const HUB_SPAWN := Vector3(0, 0.2, 3)
const CAM_OFFSET := Vector3(0, 13.5, 16.0)

var world: Node3D
var player: CharacterBody3D
var camera: Camera3D
var cam_attr: CameraAttributesPractical
var env: Environment
var hud: CanvasLayer
var touch: Control
var menu: CanvasLayer
var hub_light: OmniLight3D
var bulb_core_mat: StandardMaterial3D
var hub_lamps: Array = []
var materials := {}
var stage_info: Array = [null, null, null, null, null, null, null, null]
var board_lamps: Array = []
var board_label: Label3D
var return_portal: Node3D
var arrival := Vector3.ZERO
var lavas: Array = []
var active_boss: Node3D = null
var active_boss_stage := -1
var carrier_enemy: Node3D = null
var warp_index := 0
var dying := false
var cinematic := false
var shake_amt := 0.0
var cam_zoom := 1.0
var cam_smooth := Vector3.INF       # 스냅 전 부드러운 카메라 위치
var pixel_post: MeshInstance3D      # 3D 화면 도트화 + 계단 외곽선 (설정 "픽셀 도트")
const PIXEL_POST := preload("res://scripts/pixel_post.gdshader")
const PIXEL_POST_WEB := preload("res://scripts/pixel_post_web.gdshader")
const PIXEL_LINES := [0.0, 360.0, 540.0]
var cam_punch := 0.0         # 처형 같은 순간의 살짝 줌 (0~1, 저절로 줄어든다)
var cam_focus = null
var mode := "title"
var current_stage := -2
var current_dark := 1
var _dither := {}        # 가리는 지형(dither_occluders) → 현재 디더 정도
var title_t := 0.0


func _ready() -> void:
	# 물리 보간: 세계 전체는 끄고, 물리로 움직이는 플레이어·몹·승강기만 켠다 (카메라는 _process에서 보간 위치를 따라감)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Engine.time_scale = 1.0
	get_tree().paused = false
	seed(20261219)
	PuzzleLink.reset()
	world = Node3D.new()
	add_child(world)
	_build_environment()
	Game.current_area = area
	dungeon = area - Game.DUNGEON_BASE if area >= Game.DUNGEON_BASE else -1
	if dungeon >= 0:
		_build_dungeon(dungeon)
	elif area < 0:
		_build_hub()
		arrival = HUB_SPAWN
	else:
		_build_stage(area)
	player = Player.new()
	world.add_child(player)
	player.global_position = arrival
	player.died.connect(_on_player_died)
	camera = Camera3D.new()
	camera.fov = 30.0
	# 가까운 면을 1m로: 깊이 정밀도가 좋아져 겹친 바닥이 번쩍이는(z-fighting) 일이 줄어든다
	camera.near = 1.0
	cam_attr = _camera_attributes()
	camera.attributes = cam_attr
	add_child(camera)
	camera.global_position = arrival + CAM_OFFSET
	camera.look_at(arrival + Vector3(0, 1, 0))
	_build_pixel_post()
	hud = Hud.new()
	add_child(hud)
	var touch_layer := CanvasLayer.new()
	touch_layer.layer = 5
	add_child(touch_layer)
	touch = TouchControls.new()
	touch_layer.add_child(touch)
	menu = Menu.new()
	menu.main = self
	add_child(menu)
	Game.shake_requested.connect(func(a: float): shake_amt = maxf(shake_amt, a))
	Game.settings_changed.connect(apply_graphics)
	apply_graphics()
	randomize()
	var start := Game.pending_start
	Game.pending_start = ""
	if start == "" and area >= 0:
		start = "travel"   # 구역 씬을 바로 실행했을 때
	if start == "":
		_enter_title()
	else:
		_start_game(start)


# ---------------------------------------------------------------- 타이틀·시작

func _enter_title() -> void:
	mode = "title"
	Game.in_game = false
	player.visible = false
	player.input_locked = true
	player.process_mode = Node.PROCESS_MODE_DISABLED
	hud.visible = false
	touch.visible = false
	touch.process_mode = Node.PROCESS_MODE_DISABLED
	Game.set_saturation_now(0.15)
	menu.call("show_title")
	Audio.play_track("title", 2.0)


## 새 게임·이어하기는 세계를 다시 지어야 하므로(주운 것·열린 문 반영) 장면을 다시 불러온다.
func request_start(kind: String) -> void:
	if kind == "new":
		Game.new_game()
		Game.delete_save()
	elif not Game.load_game():
		Game.new_game()
	Game.pending_start = kind
	get_tree().paused = false
	var target := Game.respawn_area if kind == "continue" else -1
	Game.current_area = target
	if Game.scene_host != null and is_instance_valid(Game.scene_host):
		Game.scene_host.call("host_travel", target)
		return
	get_tree().change_scene_to_file(Game.scene_for(target))


func _start_game(kind: String) -> void:
	mode = "game"
	Game.in_game = true
	player.visible = true
	player.input_locked = false
	player.process_mode = Node.PROCESS_MODE_INHERIT
	hud.visible = true
	touch.process_mode = Node.PROCESS_MODE_INHERIT
	touch.visible = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or Game.device == "touch"
	# 저장된 상태를 세계에 반영
	for i in Game.PLANT_COUNT:
		if Game.plant_active[i]:
			_light_stage(i, true)
	Game.set_saturation_now(1.0 if Game.final_state == 3 else Game.plants / 8.0)
	_apply_light_level()
	var spawn := _spawn_point(kind)
	player.global_position = spawn
	player.call("respawn", spawn)
	camera.global_position = spawn + CAM_OFFSET
	Game.hp = clampi(Game.hp, 1, Game.eff_max_hp())
	if kind == "travel":
		# 구역에 들어서면 입구가 부활 지점이 된다 (허브는 허브 쉼터 앞)
		Game.respawn_area = area
		Game.respawn_point = spawn if (dungeon < 0 and area >= 0) else arrival
		Game.save_game()
		(hud.get("fade") as ColorRect).color.a = 1.0
		hud.call("fade_to", 0.0, 0.7)
		if dungeon >= 0:
			hud.call("area_banner", WorldData.PLANTS[dungeon]["name"] + " · 내부", Dungeons.TITLES[dungeon])
		elif area >= 0:
			hud.call("area_banner", WorldData.PLANTS[area]["name"], WorldData.PLANTS[area]["area"])
	if Game.pending > 0 and Game.last_death_area == area:
		carrier_enemy = _nearest_enemy(Game.last_death_pos)
		if carrier_enemy != null:
			carrier_enemy.call("set_carrier", true)
	Audio.start_world(Game.plants if Game.final_state != 3 else 8)
	Game.changed.emit()
	if kind == "new":
		hud.call("big_title", "NOX", "빛을 잃은 세계. 광자를 모아 여덟 발전소를 되살려라.", 5.0)
		get_tree().create_timer(5.5).timeout.connect(func():
			Game.show_hint("move", "이동: %s  ·  공격: %s  ·  구르기: %s" % ["WASD / 왼쪽 스틱 / 화면 왼쪽" if Game.device != "touch" else "화면 왼쪽을 끌기", Game.key_label("attack"), Game.key_label("roll")]))
	elif kind == "continue":
		hud.call("big_title", "이어하기", "발전소 %d / 8 · 광자 %d" % [Game.plants, Game.photons], 2.5)
	if area < 0 and Game.plants == 8 and Game.final_state == 0:
		get_tree().create_timer(2.0).timeout.connect(_final_sequence)


func quit_to_title() -> void:
	if mode == "game" and not dying:
		Game.save_game()
	Game.pending_start = ""
	get_tree().paused = false
	Engine.time_scale = 1.0
	Game.current_area = -1
	if Game.scene_host != null and is_instance_valid(Game.scene_host):
		Game.scene_host.call("host_travel", -1)
		return
	get_tree().change_scene_to_file(Game.HUB_SCENE)


## 이 씬에서 어디에 서서 시작하는가
func _spawn_point(kind: String) -> Vector3:
	if kind == "travel":
		var cf := Game.came_from - Game.DUNGEON_BASE if Game.came_from >= Game.DUNGEON_BASE else Game.came_from
		if area < 0 and cf >= 0:
			var a := TAU * cf / 8.0
			return Vector3(cos(a), 0, sin(a)) * 6.6 + Vector3(0, 0.2, 0)
		# 던전에서 나오면 발전소 문 앞
		if area >= 0 and dungeon < 0 and Game.came_from == Game.DUNGEON_BASE + area and stage_info[area] != null:
			var kk: Kit = stage_info[area]["kit"]
			return kk.P(kk.arena_x + kk.arena_size * 0.5 - 4.0, 0.0, float(stage_info[area]["top"]) + 0.2)
		return arrival
	if kind == "new":
		return arrival
	if Game.respawn_area == area:
		return Game.respawn_point
	return arrival


## 게이트·귀환 포탈: 화면을 어둡게 한 뒤 다른 씬으로 넘어간다
func travel_to(target: int) -> void:
	if cinematic or dying or mode != "game":
		return
	if Game.final_state == 1 or Game.final_state == 2:
		return
	cinematic = true
	player.input_locked = true
	Audio.play("warp")
	hud.call("fade_to", 1.0, 0.45)
	await get_tree().create_timer(0.5).timeout
	Game.travel(target)


# ---------------------------------------------------------------- 환경·그래픽 설정

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.008, 0.012)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.7)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.glow_enabled = true
	env.glow_intensity = 0.75
	env.glow_strength = 0.95
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(1, 1.0)
	env.set_glow_level(3, 1.0)
	env.set_glow_level(5, 0.6)
	env.fog_enabled = true
	env.fog_light_color = Color(0.03, 0.03, 0.05)
	env.fog_density = 0.0094
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


## 화면 전체를 덮는 판: 3D만 도트화한다 (HUD·글자는 CanvasLayer라 그대로 선명하다)
func _build_pixel_post() -> void:
	pixel_post = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	pixel_post.mesh = qm
	var m := ShaderMaterial.new()
	# 웹(Compatibility)은 깊이 텍스처를 읽으면 버퍼를 못 만드는 기기가 있어 외곽선 없는 판을 쓴다
	m.shader = PIXEL_POST_WEB if RenderingServer.get_current_rendering_method() == "gl_compatibility" else PIXEL_POST
	m.render_priority = -128
	pixel_post.material_override = m
	pixel_post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pixel_post.extra_cull_margin = 16384.0
	pixel_post.position = Vector3(0, 0, -1.0)
	camera.add_child(pixel_post)


## 카메라를 도트 격자 단위로 맞춘다 (움직일 때 가장자리가 떨리지 않게)
func _snap_camera() -> void:
	if pixel_post == null or not pixel_post.visible:
		return
	var vp_h := float(get_viewport().get_visible_rect().size.y)
	var lines: float = PIXEL_LINES[clampi(int(Game.settings.get("pixel", 1)), 0, 2)]
	if lines <= 0.0 or vp_h <= 0.0:
		return
	var dist := CAM_OFFSET.length() * cam_zoom
	var world_px := 2.0 * dist * tan(deg_to_rad(camera.fov * 0.5)) / lines
	var b := camera.global_basis
	var p := camera.global_position
	var rx := snappedf(p.dot(b.x), world_px)
	var uy := snappedf(p.dot(b.y), world_px)
	var fz := p.dot(b.z)
	camera.global_position = b.x * rx + b.y * uy + b.z * fz


func _camera_attributes() -> CameraAttributesPractical:
	var ca := CameraAttributesPractical.new()
	ca.dof_blur_far_enabled = true
	ca.dof_blur_far_distance = 33.0
	ca.dof_blur_far_transition = 18.0
	ca.dof_blur_near_enabled = false
	ca.dof_blur_amount = 0.025
	return ca


func apply_graphics() -> void:
	var s := Game.settings
	var vp := get_viewport()
	vp.scaling_3d_scale = clampf(float(s.get("render_scale", 1.0)), 0.5, 1.0)
	var msaa := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X]
	vp.msaa_3d = msaa[clampi(int(s.get("msaa", 0)), 0, 2)]
	# 픽셀 도트: 가장자리가 계단처럼 보이도록 안티에일리어싱을 끄고 화면을 저해상도 블록으로
	var pxl := clampi(int(s.get("pixel", 1)), 0, 2)
	if pixel_post != null:
		pixel_post.visible = pxl > 0
		if pxl > 0:
			(pixel_post.material_override as ShaderMaterial).set_shader_parameter("target_h", PIXEL_LINES[pxl])
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	env.glow_enabled = bool(s.get("bloom", true))
	cam_attr.dof_blur_far_enabled = bool(s.get("dof", true))
	env.tonemap_exposure = 1.1 * float(s.get("brightness", 1.0))
	# 채도·대비 (화면 전체 보정, 게임의 '색이 돌아오는' 채도 연출과는 별개로 그 위에 곱해진다)
	var sat := float(s.get("saturation", 1.0))
	var con := float(s.get("contrast", 1.0))
	env.adjustment_enabled = absf(sat - 1.0) > 0.001 or absf(con - 1.0) > 0.001
	env.adjustment_brightness = 1.0
	env.adjustment_saturation = sat
	env.adjustment_contrast = con
	Audio.apply_volumes()
	if hud:
		hud.call("set_fps_visible", bool(s.get("show_fps", false)))
	if touch:
		touch.call("set_scale_factor", float(s.get("touch_scale", 1.0)))
	_apply_light_level()


func _apply_light_level() -> void:
	if hub_light == null:
		return
	var p := 0 if Game.final_state == 1 or Game.final_state == 2 else Game.plants
	if Game.final_state == 3:
		p = 10
	var depth_dim := 1.0 - (current_dark - 1) * 0.09
	env.ambient_light_energy = (0.12 + 0.035 * p) * depth_dim * float(Game.settings.get("brightness", 1.0))
	hub_light.light_energy = 0.6 + 0.12 * p


func bg_mat(c: Color, rim := true) -> ShaderMaterial:
	var key := c.to_html() + ("r" if rim else "n")
	if not materials.has(key):
		var m := ShaderMaterial.new()
		m.shader = BG_SHADER
		m.set_shader_parameter("albedo_color", c)
		m.set_shader_parameter("rim_strength", (0.6 if OS.has_feature("web") else 0.3) if rim else 0.0)
		if TileTex.enabled:
			var tiles: Dictionary = TileTex.atlas(Game.current_area + 1)
			m.set_shader_parameter("tile_albedo", tiles["albedo"])
			m.set_shader_parameter("tile_normal", tiles["normal"])
			m.set_shader_parameter("tile_mix", 1.0)
		materials[key] = m
	return materials[key]


func add_lava(mesh: MeshInstance3D, size: Vector2, y: float) -> void:
	lavas.append([mesh, size * 0.5, y])


# ---------------------------------------------------------------- 허브

const SECRET_RAIL := 5   # 247.5° (먼 쪽) 난간


## 허브 비밀 방: 열린 난간 → 소프트 랜딩 턱(-2.5) → 방(-5). 반 칸 계단으로 언제나 되돌아올 수 있다.
func _build_hub_secret(k: Kit) -> void:
	var a := TAU * (SECRET_RAIL + 0.5) / 8.0
	var d := Vector2(cos(a), sin(a))
	var stone := Color(0.42, 0.42, 0.48)
	var l1 := d * 12.8
	var room := d * 17.2
	k.stairs(d.x * 10.0 - 1.2 * d.y * 0.0, d.y * 10.0, 0.0, d.x * 11.4, d.y * 11.4, -2.5, 3.0)
	k.slab(l1.x, l1.y, -2.5, 3.6, 3.6, 2.0, stone.darkened(0.1))
	k.ledge_stairs(Vector2(l1.x, l1.y + signf(d.y) * 1.8), Vector2(0, signf(d.y)), -2.5, -5.0, 3.0, 1.2)
	k.slab(room.x, room.y, -5.0, 6.5, 6.5, 2.0, stone.darkened(0.25))
	var page := Pickup.new()
	page.setup(Pickup.Kind.PAGE, 1)
	page.id = "hub_page"
	page.page = 8
	page.position = Vector3(room.x, -5.0, room.y)
	world.add_child(page)
	k.photons(room.x + 1.5, room.y, -5.0, 3, 2, 1.0)
	k.cue(room.x, room.y, -5.0, Color(0.902, 0.976, 1.0), "page")


func _build_hub() -> void:
	var k := Kit.new(self, world, -1)
	k.a = 0.0
	k.ex = Vector3.RIGHT
	k.ez = Vector3.BACK
	k.origin_r = 0.0
	var stone := Color(0.55, 0.55, 0.6)
	var hub := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 10.6
	cm.bottom_radius = 10.6
	cm.height = 6.0
	cm.radial_segments = 8
	mi.mesh = cm
	mi.material_override = bg_mat(stone, false)
	hub.add_child(mi)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 10.6
	cy.height = 6.0
	cs.shape = cy
	hub.add_child(cs)
	hub.position = Vector3(0, -3.0, 0)
	hub.rotation.y = TAU / 16.0
	world.add_child(hub)
	# 바닥 무늬 (원)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 5.2
	tm.outer_radius = 5.5
	ring.mesh = tm
	ring.scale = Vector3(1, 0.05, 1)
	ring.position.y = 0.01
	ring.material_override = Art.glow_material(Color(0.6, 0.7, 0.9), 0.3)
	world.add_child(ring)

	hub_light = OmniLight3D.new()
	hub_light.position = Vector3(0, 5, 0)
	hub_light.omni_range = 15.0
	hub_light.light_color = Color(0.8, 0.85, 1.0)
	world.add_child(hub_light)

	# 여덟 게이트: 각 구역(Stage 1~8) 씬으로 통한다. 게이트 위 전구는 그 발전소를 켜면 불이 들어온다.
	for i in Game.PLANT_COUNT:
		_build_gate(k, i)
	# 둘레 난간: 허브는 안전지대라 떨어질 수 없다 (게이트 사이만 막는다)
	for i in Game.PLANT_COUNT:
		var a := TAU * (i + 0.5) / 8.0
		var c := Vector3(cos(a), 0, sin(a)) * 9.55
		var rail := StaticBody3D.new()
		var rm := MeshInstance3D.new()
		var rb := BoxMesh.new()
		var rlen := 4.6
		if i == SECRET_RAIL:
			# 난간 한 칸만 반쯤 열어 둔다 → 아래의 비밀 방 (9번째 일지)
			rlen = 2.2
			c += Vector3(-sin(a), 0, cos(a)) * 1.2
		rb.size = Vector3(0.45, 0.9, rlen)
		rm.mesh = rb
		rm.material_override = bg_mat(stone.darkened(0.25), true)
		rail.add_child(rm)
		var rcs := CollisionShape3D.new()
		var rbs := BoxShape3D.new()
		rbs.size = Vector3(0.45, 3.0, rlen)
		rcs.shape = rbs
		rcs.position.y = 1.05
		rail.add_child(rcs)
		rail.position = c + Vector3(0, 0.45, 0)
		rail.rotation.y = -a
		world.add_child(rail)
		k.grass(c.x * 0.9, c.z * 0.9, 0.0, 5, Color(0.4, 0.6, 0.42))
	# 게이트 앞의 낮은 막이: 게이트를 지나 허공으로 걸어 나가지 않게
	for i in Game.PLANT_COUNT:
		var a := TAU * i / 8.0
		var wall := StaticBody3D.new()
		var wcs := CollisionShape3D.new()
		var wbs := BoxShape3D.new()
		wbs.size = Vector3(0.4, 3.0, 4.0)
		wcs.shape = wbs
		wall.add_child(wcs)
		wall.position = Vector3(cos(a), 0, sin(a)) * 10.4 + Vector3(0, 1.5, 0)
		wall.rotation.y = -a
		world.add_child(wall)
	# 공중 현황판: 여덟 표시등 + 상태 글 (Game.changed 때마다 갱신)
	board_lamps.clear()
	for i in Game.PLANT_COUNT:
		var a := TAU * i / 8.0
		var lamp := MeshInstance3D.new()
		var ls := SphereMesh.new()
		ls.radius = 0.22
		ls.height = 0.44
		lamp.mesh = ls
		var lmat := Art.glow_material(WorldData.PLANTS[i]["color"].lightened(0.3), 0.05)
		lamp.material_override = lmat
		lamp.position = Vector3(cos(a) * 1.5, 4.0, sin(a) * 1.5)
		world.add_child(lamp)
		board_lamps.append(lmat)
	var halo := MeshInstance3D.new()
	var hm := TorusMesh.new()
	hm.inner_radius = 1.44
	hm.outer_radius = 1.52
	halo.mesh = hm
	halo.position = Vector3(0, 4.0, 0)
	halo.material_override = Art.glow_material(Color(0.7, 0.8, 1.0), 0.35)
	world.add_child(halo)
	board_label = Label3D.new()
	board_label.font = Fx.font()
	board_label.font_size = 32
	board_label.outline_size = 10
	board_label.pixel_size = 0.0072
	board_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	board_label.position = Vector3(0, 5.25, 0)
	board_label.modulate = Color(0.902, 0.976, 1.0)
	world.add_child(board_label)
	Game.changed.connect(_update_board)
	_update_board()
	# 아늑함: 벤치와 화분
	for b in [Vector2(-2.4, -4.8), Vector2(2.4, -4.8)]:
		k.slab(b.x, b.y, 0.45, 1.6, 0.5, 0.45, stone.darkened(0.35))
	for g in [Vector2(-3.4, 3.4), Vector2(3.4, 3.4), Vector2(-5.0, 0.2), Vector2(5.0, 0.2)]:
		k.rocks(g.x, g.y, 0.0, 2, stone.darkened(0.4))
		k.grass(g.x, g.y, 0.0, 6, Color(0.38, 0.62, 0.4))

	# 쉼터
	var beacon := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.25
	bc.bottom_radius = 0.4
	bc.height = 1.6
	beacon.mesh = bc
	beacon.material_override = Art.glow_material(Color(0.9, 0.9, 1.0), 1.5)
	beacon.position = Vector3(0, 0.8, -4)
	world.add_child(beacon)
	_interact(Vector3(0, 0, -4), func(): return "쉬기 (E) — 체력·플라스크 회복, 저장, 몹 재배치", _rest)
	# 허브의 9번째 일지: 반쯤 열린 난간 너머, 아래의 숨은 방 (id "hub_page"는 예전 세이브와 같다)
	_build_hub_secret(k)

	# 전구 저장소
	var glass := MeshInstance3D.new()
	var gs := SphereMesh.new()
	gs.radius = 0.9
	gs.height = 1.8
	glass.mesh = gs
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.8, 0.9, 1.0, 0.18)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.05
	glass.material_override = gm
	glass.position = Vector3(-4.6, 2.2, -2.6)
	world.add_child(glass)
	k.slab(-4.6, -2.6, 1.3, 0.7, 0.7, 1.3, stone.darkened(0.3))
	var core := MeshInstance3D.new()
	var cs2 := SphereMesh.new()
	cs2.radius = 0.35
	cs2.height = 0.7
	core.mesh = cs2
	bulb_core_mat = Art.glow_material(Color(1.0, 0.95, 0.8), 0.0)
	core.material_override = bulb_core_mat
	core.position = Vector3(-4.6, 2.2, -2.6)
	world.add_child(core)
	_interact(Vector3(-4.6, 0, -2.6), _bulb_prompt, _bulb_action, 1.8)
	Game.changed.connect(_update_bulb)
	k.signpost(-4.6, -2.6, 3.6, "전구 저장소")

	# 상점
	k.slab(3.8, -2.4, 0.9, 1.0, 1.0, 0.9, stone.darkened(0.1))
	k.slab(5.4, -1.0, 0.9, 1.0, 1.0, 0.9, stone.darkened(0.1))
	_interact(Vector3(3.8, 0, -2.4), _shop_flask_prompt, _shop_flask, 1.2)
	_interact(Vector3(5.4, 0, -1.0), _shop_hp_prompt, _shop_hp, 1.2)
	k.signpost(4.6, -1.7, 2.6, "상점")



## 허브 게이트 하나: 기둥 둘 + 상인방 + 빛나는 막 + 전구 + 이름
func _build_gate(k: Kit, i: int) -> void:
	var a := TAU * i / 8.0
	var d := Vector3(cos(a), 0, sin(a))
	var side := Vector3(-sin(a), 0, cos(a))
	var col: Color = WorldData.PLANTS[i]["color"]
	var at := d * 9.2
	for sgn in [-1.0, 1.0]:
		var post := StaticBody3D.new()
		var pm := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.5, 3.4, 0.5)
		pm.mesh = pb
		pm.material_override = bg_mat(Color(0.42, 0.42, 0.48), true)
		post.add_child(pm)
		var pcs := CollisionShape3D.new()
		var pbs := BoxShape3D.new()
		pbs.size = pb.size
		pcs.shape = pbs
		post.add_child(pcs)
		post.position = at + side * (1.55 * sgn) + Vector3(0, 1.7, 0)
		post.rotation.y = -a
		world.add_child(post)
	var lintel := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.6, 0.45, 3.6)
	lintel.mesh = lb
	lintel.material_override = bg_mat(Color(0.42, 0.42, 0.48), true)
	lintel.position = at + Vector3(0, 3.55, 0)
	lintel.rotation.y = -a
	world.add_child(lintel)
	var veil := MeshInstance3D.new()
	var vq := QuadMesh.new()
	vq.size = Vector2(2.6, 3.2)
	veil.mesh = vq
	var vm := StandardMaterial3D.new()
	vm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var vc := Color(0.75, 0.82, 1.0).lerp(col, 0.3)
	vm.albedo_color = Color(vc.r, vc.g, vc.b, 0.12)
	vm.cull_mode = BaseMaterial3D.CULL_DISABLED
	veil.material_override = vm
	veil.position = at + Vector3(0, 1.65, 0)
	veil.rotation.y = -a + PI * 0.5
	world.add_child(veil)
	var bulb := MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 0.25
	bs.height = 0.5
	bulb.mesh = bs
	var bmat := Art.glow_material(col.lightened(0.3), 0.05)
	bulb.material_override = bmat
	bulb.position = at + Vector3(0, 4.1, 0)
	world.add_child(bulb)
	hub_lamps.append(bmat)
	var l := Label3D.new()
	l.text = "%d  %s" % [i + 1, WorldData.PLANTS[i]["name"]]
	l.font = Fx.font()
	l.font_size = 36
	l.outline_size = 10
	l.pixel_size = 0.0075
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color(1, 0.95, 0.85, 0.9)
	l.position = at + Vector3(0, 4.7, 0)
	l.visibility_range_end = 39.0
	world.add_child(l)
	_interact(d * 8.3, _gate_prompt.bind(i), travel_to.bind(i), 2.0)


func _gate_prompt(i: int) -> String:
	if Game.final_state == 1 or Game.final_state == 2:
		return ""
	var info: Dictionary = WorldData.PLANTS[i]
	var st := "가동 중" if Game.plant_active[i] else ("보스 쓰러뜨림" if Game.boss_defeated[i] else "보스: %s" % info["boss"])
	return "%d구역 %s · %s (%s) — 들어가기 (E)" % [i + 1, info["area"], info["name"], st]


func _update_board() -> void:
	if board_label == null or not is_instance_valid(board_label):
		return
	for i in board_lamps.size():
		(board_lamps[i] as StandardMaterial3D).emission_energy_multiplier = 4.0 if Game.plant_active[i] else 0.05
	board_label.text = "발전소 %d / 8\n최대 체력 %d · 광자 %d · 저장소 %d\n%s ×%.2f" % [Game.plants, Game.eff_max_hp(), Game.photons, Game.banked, Game.weapon_name(), Game.weapon_mult()] + " · 사거리 ×%.2f" % Game.weapon_reach()


func _interact(pos: Vector3, prompt: Callable, action: Callable, radius := 2.2) -> Node3D:
	var it := Interactable.new()
	it.prompt = prompt
	it.action = action
	it.radius = radius
	it.position = pos
	world.add_child(it)
	return it


func _update_bulb() -> void:
	var cap := float(Game.bank_cap())
	bulb_core_mat.emission_energy_multiplier = 6.0 * float(Game.banked) / cap if cap > 0 else 0.0


func _bulb_prompt() -> String:
	if Game.photons > 0 and Game.banked < Game.bank_cap():
		return "광자 맡기기 (E) — 맡긴 광자는 죽어도 잃지 않는다"
	if Game.banked > 0:
		return "광자 %d개 꺼내기 (E)" % Game.banked
	if Game.photons > 0:
		return "전구 저장소가 가득 찼다 (발전소를 켜면 한도 증가)"
	return "전구 저장소 (비어 있음)"


func _bulb_action() -> void:
	if Game.photons > 0 and Game.banked < Game.bank_cap():
		var n := mini(Game.photons, Game.bank_cap() - Game.banked)
		Game.photons -= n
		Game.banked += n
		Game.say("광자 %d개를 맡겼다" % n, 1.5)
		Audio.play("bank")
	elif Game.banked > 0:
		Game.photons += Game.banked
		Game.say("광자 %d개를 꺼냈다" % Game.banked, 1.5)
		Game.banked = 0
		Audio.play("photon_big")
	Game.changed.emit()


func _shop_flask_cost() -> int:
	return 20 + 10 * Game.shop_flask_bought


func _shop_flask_prompt() -> String:
	if Game.plants < 1:
		return "상점 (발전소 1개를 가동하면 열린다)"
	return "회복 플라스크 +1 — 광자 %d (E)" % _shop_flask_cost()


func _shop_flask() -> void:
	var cost := _shop_flask_cost()
	if Game.plants >= 1 and Game.photons >= cost:
		Game.photons -= cost
		Game.shop_flask_bought += 1
		Game.flask_max += 1
		Game.flasks = Game.flask_max
		Game.say("회복 플라스크 +1", 1.5)
		Audio.play("coin")
		Game.changed.emit()
	elif Game.plants >= 1:
		Audio.play("ui_back")


func _shop_hp_cost() -> int:
	return 25 + 15 * Game.shop_hp_bought


func _shop_hp_prompt() -> String:
	if Game.plants < 1:
		return "상점 (발전소 1개를 가동하면 열린다)"
	return "최대 체력 +1 — 광자 %d (E)" % _shop_hp_cost()


func _shop_hp() -> void:
	var cost := _shop_hp_cost()
	if Game.plants >= 1 and Game.photons >= cost:
		Game.photons -= cost
		Game.shop_hp_bought += 1
		Game.max_hp += 1
		Game.hp = Game.eff_max_hp()
		Game.say("최대 체력 +1", 1.5)
		Audio.play("coin")
		Game.changed.emit()
	elif Game.plants >= 1:
		Audio.play("ui_back")


func _active_plants() -> Array[int]:
	var out: Array[int] = []
	for i in Game.PLANT_COUNT:
		if Game.plant_active[i]:
			out.append(i)
	return out


func _warp_prompt() -> String:
	if Game.plants < 2:
		return "워프 (발전소 2개를 가동하면 열린다)"
	var list := _active_plants()
	return "워프: %s로 (E)" % WorldData.PLANTS[list[warp_index % list.size()]]["name"]


func _warp_action() -> void:
	if Game.plants < 2 or Game.final_state == 1 or Game.final_state == 2:
		return
	var list := _active_plants()
	var i: int = list[warp_index % list.size()]
	warp_index += 1
	travel_to(i)


func _rest() -> void:
	if area < 0:
		Game.respawn_area = -1
		Game.respawn_point = HUB_SPAWN
	Game.hp = Game.eff_max_hp()
	Game.flasks = Game.flask_max
	Game.changed.emit()
	_reset_enemies()
	Audio.play("respawn")
	Fx.ring(world, Vector3(0, 0, -4), Color(0.9, 0.9, 1.0), 4.0, 0.6)
	var ok := Game.save_game()
	Game.say("쉬었다. 몹이 다시 깨어났다.%s" % ("\n(저장됨)" if ok else ""), 2.5)


# ---------------------------------------------------------------- 발전소 스테이지

func _build_stage(i: int) -> void:
	var k := Kit.new(self, world, i)
	k.origin_r = Kit.STAGE_R
	var r: Dictionary = Stages.build(k)
	k.wilds()
	var top: float = r["top"]
	var site := _build_plant_site(k, i, top, false)
	# 도착 발판과 돌아가는 게이트 (언제든 허브로 물러날 수 있다)
	var start_x := -Kit.WILDS - 0.5
	k.slab(start_x - 3.0, 0.0, 0.0, 7.0, 7.0, 4.0, k.shade(0.05))
	arrival = k.P(start_x - 2.2, 1.2, 0.2)
	_portal(k.P(start_x - 5.6, 0.0, 0.0), Color(0.75, 0.8, 0.95))
	_interact(k.P(start_x - 5.0, 0.0, 0.0), func(): return "허브로 돌아가기 (E)" if Game.final_state == 0 else "", func(): travel_to(-1), 1.6)
	k.signpost(start_x - 2.0, 3.0, 1.5, "%d구역 · %s\n%s" % [i + 1, WorldData.PLANTS[i]["area"], WorldData.PLANTS[i]["name"]])
	k.edge_marks()
	site.merge({"kit": k, "arena": r["arena"], "top": top, "lights": k.lights, "layout": k.layout, "seals": [], "no_boss": true})
	stage_info[i] = site


## 발전소 탑·코어·빛기둥·귀환 포탈. inside = 던전 안(보스 구역, 가동 장치 있음) / 밖 = 구역 끝 입구 광장(던전 입구 문)
func _build_plant_site(k: Kit, i: int, top: float, inside: bool) -> Dictionary:
	# 발전소 탑
	# 보스 구역 좌표는 레이아웃(arena_x, arena_size)에서 파생한다 (기본 48·15 → 예전과 같은 53.8 / 49.2, -3.2)
	var ax: float = k.arena_x
	var s15: float = k.arena_size / 15.0
	var tower_x := ax + 5.8 * s15
	var az: float = k.arena_z
	var base := k.P(tower_x, az, top)
	k.slab(tower_x, az, top + 3.2, 2.4, 2.4, 3.2, k.shade(0.35))
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.75
	sm.height = 1.5
	core.mesh = sm
	var core_mat := Art.glow_material(WorldData.PLANTS[i]["color"].lightened(0.4), 0.05)
	core.material_override = core_mat
	core.position = base + Vector3(0, 4.1, 0)
	world.add_child(core)
	var plant_fx := Node3D.new()
	plant_fx.set_script(preload("res://scripts/gimmicks/plant_fx.gd"))
	world.add_child(plant_fx)
	plant_fx.call("setup", core, core_mat, WorldData.PLANTS[i]["color"])
	var pillar_mat := Art.glow_material(WorldData.PLANTS[i]["color"].lightened(0.35), 1.7)
	var beam := MeshInstance3D.new()
	beam.mesh = k.cyl(0.5, 0.8, 30.0, 10)
	beam.material_override = pillar_mat
	beam.position = base + Vector3(0, 19.0, 0)
	beam.visible = false
	world.add_child(beam)
	if inside:
		_interact(k.P(ax + 3.6 * s15, az, top), _plant_prompt.bind(i), _plant_action.bind(i), 2.0)
	else:
		_build_temple_gate(k, i, top)
	# 귀환 포탈: 발전소를 복구하면 탑 앞에 열린다
	var portal_at := k.P(ax + 1.2 * s15, az - 3.2 * s15, top)
	return_portal = _portal(portal_at, WorldData.PLANTS[i]["color"])
	return_portal.visible = Game.plant_active[i]
	_interact(portal_at, func(): return "허브로 귀환 (E)" if Game.plant_active[i] and Game.final_state == 0 else "", func():
		if Game.plant_active[i]:
			travel_to(-1), 1.6)
	return {"core": core_mat, "beam": beam, "tower": base, "fx": plant_fx}


## 구역 끝의 발전소 건물 정면: 문으로 들어가면 던전(발전소 내부)을 따로 불러온다
func _build_temple_gate(k: Kit, i: int, top: float) -> void:
	var ax: float = k.arena_x
	var h: float = k.arena_size * 0.5
	var col: Color = WorldData.PLANTS[i]["color"]
	# 건물 덩어리 (보스 구역 먼 쪽 절반 위로 솟는다)
	k.slab(ax + h + 5.0, 0.0, top + 14.0, 10.0, k.arena_size + 6.0, 16.0, k.shade(-0.1))
	k.slab(ax + h - 0.2, -7.0, top + 9.0, 1.2, 3.0, 9.0, k.shade(0.1))
	k.slab(ax + h - 0.2, 7.0, top + 9.0, 1.2, 3.0, 9.0, k.shade(0.1))
	var door := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.3, 4.6, 5.0)
	door.mesh = dm
	door.material_override = Art.glow_material(col.lightened(0.2), 0.9)
	door.position = k.P(ax + h - 0.4, 0.0, top + 2.3)
	door.rotation.y = k.yaw()
	world.add_child(door)
	k.signpost(ax + h - 3.0, -4.0, top + 2.4, "%s\n발전소 내부 (던전)" % WorldData.PLANTS[i]["name"], col.lightened(0.3))
	_interact(k.P(ax + h - 1.6, 0.0, top), func():
		return "발전소 안으로 들어가기 (E)" if Game.final_state == 0 else ""
		, func(): travel_to(Game.DUNGEON_BASE + i), 2.6)


## 던전 씬: 방·복도·퍼즐은 Dungeons가 짓고, 맨 안쪽 보스 구역에 발전소 탑·코어를 둔다
func _build_dungeon(d: int) -> void:
	var k := Kit.new(self, world, d, true)
	k.origin_r = 0.0
	var r: Dictionary = Dungeons.build(k, d)
	var top: float = r["top"]
	arrival = r["arrival"]
	var site := _build_plant_site(k, d, top, true)
	site.merge({"kit": k, "arena": r["arena"], "top": top, "lights": k.lights, "layout": k.layout, "seals": _build_seals(k)})
	stage_info[d] = site
	dungeon_rooms = k.rooms
	current_stage = d
	set_meta("solution", r.get("solution", []))
	# 입구의 나가는 문
	var out: Vector3 = r["exit"]
	_portal(out, Color(0.75, 0.8, 0.95))
	_interact(out, func(): return "밖으로 나가기 (E)" if Game.final_state == 0 else "", func(): travel_to(d), 1.8)
	k.edge_marks()
	# 빛 소품은 지형이 물리 공간에 들어간 뒤에 자리를 고른다
	get_tree().physics_frame.connect(k.scatter_room_props, CONNECT_ONE_SHOT)


## 빛나는 고리 모양 포탈 (충돌 없음)
func _portal(at: Vector3, col: Color) -> Node3D:
	var root := Spinner.new()
	root.speed = 0.6
	root.position = at
	world.add_child(root)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.05
	tm.outer_radius = 1.25
	ring.mesh = tm
	ring.rotation_degrees = Vector3(90, 0, 0)
	ring.position.y = 1.4
	ring.material_override = Art.glow_material(col.lightened(0.3), 1.3)
	root.add_child(ring)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 1.0
	dm.bottom_radius = 1.0
	dm.height = 0.04
	disc.mesh = dm
	disc.rotation_degrees = Vector3(90, 0, 0)
	disc.position.y = 1.4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col.r, col.g, col.b, 0.3)
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://scripts/portal.gdshader")
	pm.set_shader_parameter("tint", Color(col.r, col.g, col.b, 1.0))
	pm.set_shader_parameter("base_alpha", 0.3)
	disc.material_override = pm
	root.add_child(disc)
	var fx := Node3D.new()
	fx.set_script(preload("res://scripts/gimmicks/portal_fx.gd"))
	root.add_child(fx)
	fx.call("setup", ring, disc, col)
	return root


func _light_stage(i: int, on: bool) -> void:
	if stage_info[i] != null:
		var info: Dictionary = stage_info[i]
		for l in info["lights"]:
			l.visible = on
		info["core"].emission_energy_multiplier = 7.0 if on else 0.05
		info["beam"].visible = on
		if info.has("fx"):
			info["fx"].call("set_active", on)
	if i < hub_lamps.size():
		hub_lamps[i].emission_energy_multiplier = 4.0 if on else 0.05
	if i < board_lamps.size():
		board_lamps[i].emission_energy_multiplier = 4.0 if on else 0.05


func _plant_prompt(i: int) -> String:
	if Game.final_state == 1 or Game.final_state == 2:
		return ""
	var name: String = WorldData.PLANTS[i]["name"]
	if not Game.boss_defeated[i]:
		return "%s — %s 지키고 있다" % [name, Game.josa(WorldData.PLANTS[i]["boss"], "이", "가")]
	if not Game.plant_active[i]:
		return "%s 가동 — 광자 %d 필요 (보유 %d) (E)" % [name, Game.plant_cost(), Game.photons]
	return "%s 가동 중 · 귀환 포탈이 열렸다" % name


func _plant_action(i: int) -> void:
	if Game.final_state == 1 or Game.final_state == 2 or not Game.boss_defeated[i]:
		return
	if Game.plant_active[i]:
		return
	var cost := Game.plant_cost()
	if Game.photons < cost:
		Game.say("광자가 %d개 부족하다" % (cost - Game.photons), 2.0)
		Audio.play("ui_back")
		return
	Game.photons -= cost
	_activate_plant(i, true)


## 발전소 가동: 빛기둥이 솟고, 색이 번지고, 무기가 강해진다.
func _activate_plant(i: int, show := true) -> void:
	Game.plant_active[i] = true
	Game.boss_defeated[i] = true
	Game.plants += 1
	Game.max_hp += 1
	Game.hp = Game.eff_max_hp()
	if player != null:
		Fx.number(world, player.global_position + Vector3(0, 2.4, 0), "최대 체력 +1", Color(0.96, 0.722, 0.318), 54)
	var old_weapon: String = Game.WEAPONS[Game.plants - 1]
	_light_stage(i, true)
	Game.set_saturation_target(Game.plants / 8.0, 0.25)
	_apply_light_level()
	_reset_enemies()
	Game.changed.emit()
	Game.save_game()
	var info: Dictionary = stage_info[i]
	if show:
		cinematic = true
		player.input_locked = true
		cam_focus = info["tower"] + Vector3(0, 2.0, 0)
		Audio.play("plant_on", 0.0)
		var beam: MeshInstance3D = info["beam"]
		beam.scale = Vector3(1, 0.01, 1)
		var tw := create_tween()
		tw.tween_property(beam, "scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		for n in 3:
			get_tree().create_timer(0.6 + n * 0.45).timeout.connect(func():
				Fx.ring(world, info["tower"], WorldData.PLANTS[i]["color"].lightened(0.4), 10.0 + n * 6.0, 1.2))
		Game.shake(0.3)
		await get_tree().create_timer(2.2).timeout
		hud.call("weapon_card", old_weapon, Game.weapon_name(), Game.weapon_color(), WorldData.PLANTS[i]["name"])
		if player != null and is_instance_valid(player) and player.has_method("preview_weapon"):
			player.call("preview_weapon")
		Audio.play("upgrade", 0.0)
		Audio.set_layers(Game.plants, 4.0)
		await get_tree().create_timer(2.6).timeout
		cam_focus = null
		cinematic = false
		player.input_locked = false
	else:
		Audio.set_layers(Game.plants, 2.0)
	if return_portal != null and is_instance_valid(return_portal):
		return_portal.visible = true
		Fx.ring(world, return_portal.global_position, WorldData.PLANTS[i]["color"].lightened(0.4), 3.0, 0.8)
	var extra := "\n탑 옆에 허브로 가는 귀환 포탈이 열렸다"
	if Game.plants == 1:
		extra += "\n허브에 상점이 열렸다"
	if Game.plants == Game.PLANT_COUNT:
		extra = "\n여덟 발전소가 모두 깨어났다 — 허브로 돌아가자"
	Game.say("%s 가동! 몹이 강해졌다%s" % [WorldData.PLANTS[i]["name"], extra], 3.5)
	if Game.plants == Game.PLANT_COUNT and area < 0:
		_final_sequence()


# ---------------------------------------------------------------- 진행

func _process(delta: float) -> void:
	if mode == "title":
		title_t += delta
		var a := title_t * 0.08
		camera.global_position = Vector3(cos(a) * 24.0, 15.0, sin(a) * 24.0)
		camera.look_at(Vector3(0, 0.5, 0))
		return
	if player == null:
		return
	Audio.listener = player.global_position
	_update_camera(delta)
	_update_area()
	_update_interaction()
	_update_boss_trigger()
	if active_boss != null and is_instance_valid(active_boss):
		hud.call("set_boss", active_boss.get("name_text"), active_boss.call("weak_total") - active_boss.call("weak_left"), active_boss.call("weak_total"))
	else:
		hud.call("set_boss", "", 0, 0)
	if Input.is_action_just_pressed("debug_photons"):
		Game.add_photons(50)
	if Input.is_action_just_pressed("debug_plant") and Game.final_state == 0 and not cinematic:
		for i in Game.PLANT_COUNT:
			if not Game.plant_active[i]:
				if active_boss_stage == i:
					_clear_boss()
				_activate_plant(i, false)
				break


func _physics_process(_delta: float) -> void:
	if mode != "game" or player == null or player.get("state") == 6:
		return
	_check_occlusion()
	for lv in lavas:
		var mesh: MeshInstance3D = lv[0]
		var half: Vector2 = lv[1]
		var l := mesh.to_local(player.global_position)
		# 용암 면 바로 아래(2m)까지만: 그보다 깊은 곳의 다른 발판(곁길 칸)은 용암이 아니다
		if absf(l.x) < half.x and absf(l.z) < half.y and player.global_position.y < float(lv[2]) + 0.25 and player.global_position.y > float(lv[2]) - 2.0:
			player.call("hazard_return", 1, "앗 뜨거! 용암에 빠졌다")
			Fx.sparks(world, player.global_position, Vector3.UP, Color(1.0, 0.6, 0.2), 16)
			break


## 카메라와 플레이어 사이에 지형이 있으면 실루엣을 켠다 (머리·허리 두 줄로 검사)
func _check_occlusion() -> void:
	var space := world.get_world_3d().direct_space_state
	var from := camera.global_position
	var hidden := false
	var covers: Array = []
	for hgt in [0.34, 0.88]:
		var to: Vector3 = player.global_position + Vector3(0, hgt, 0)
		var ex: Array = [(player as CollisionObject3D).get_rid()]
		# 던전에서는 가리는 것을 최대 3겹까지 찾아 모두 디더로 뚫는다 (위층 복도·벽에 가려도 보이게)
		for layer in (3 if dungeon >= 0 else 1):
			var q := PhysicsRayQueryParameters3D.create(from, to, 1)
			q.exclude = ex
			var hit := space.intersect_ray(q)
			if hit.is_empty() or (hit.position as Vector3).distance_to(to) <= 0.3:
				break
			hidden = true
			if not covers.has(hit.collider):
				covers.append(hit.collider)
			ex.append(hit.rid)
		if hidden and dungeon < 0:
			break
	player.call("set_occluded", hidden)
	_update_dither(covers)


## Tunic식 시점 트릭: 플레이어를 가린 지형이 dither_occluders면 디더로 서서히 뚫고, 벗어나면 되돌린다.
## 던전에서는 가리는 지형 무엇이든 그 자리에서 디더 대상으로 만든다.
## (실루엣 투시는 그대로 같이 켜진다. 배경 셰이더의 채도 계산은 건드리지 않는다)
func _update_dither(covers: Array) -> void:
	for cover in covers:
		if cover == null or not is_instance_valid(cover):
			continue
		if dungeon >= 0 and not cover.is_in_group("dither_occluders") and cover is StaticBody3D and cover.get_child_count() > 0:
			var mi := (cover as Node).get_child(0) as MeshInstance3D
			if mi != null and mi.material_override is ShaderMaterial:
				mi.material_override = (mi.material_override as ShaderMaterial).duplicate()
				cover.add_to_group("dither_occluders")
		if cover.is_in_group("dither_occluders") and not _dither.has(cover):
			_dither[cover] = 0.0
	var dt := get_physics_process_delta_time()
	for n in _dither.keys():
		if not is_instance_valid(n):
			_dither.erase(n)
			continue
		var target := 1.0 if covers.has(n) else 0.0
		var v: float = move_toward(float(_dither[n]), target, dt * 3.0)
		_dither[n] = v
		var mi := (n as Node).get_child(0) as MeshInstance3D
		(mi.material_override as ShaderMaterial).set_shader_parameter("dither_fade", v)
		if v <= 0.0 and target == 0.0:
			_dither.erase(n)


## 들판 중간 쉼터: 쉬면 체력·플라스크 회복, 저장, 쓰러졌을 때 여기서 다시 시작
func add_rest_beacon(pos: Vector3, col: Color) -> void:
	var post := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = 0.22
	cm.height = 2.2
	post.mesh = cm
	post.material_override = bg_mat(Color(0.4, 0.4, 0.46), false)
	post.position = pos + Vector3(2.6, 1.1, 0)
	world.add_child(post)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.56
	orb.mesh = sm
	orb.material_override = Art.glow_material(col.lightened(0.5), 1.4)
	orb.position = pos + Vector3(2.6, 2.4, 0)
	world.add_child(orb)
	var spot := pos + Vector3(0, 0.2, 0)
	_interact(pos + Vector3(2.0, 0, 0), func(): return "쉼터에서 쉬기 (E) — 회복, 저장, 여기서 다시 시작", func():
		Game.respawn_area = area
		Game.respawn_point = spot
		_rest(), 2.4)


func _update_camera(delta: float) -> void:
	var focus: Vector3 = (player as Node3D).get_global_transform_interpolated().origin
	var zoom_target := 1.0
	if cam_focus != null:
		focus = cam_focus
		zoom_target = 1.4
	elif active_boss != null and is_instance_valid(active_boss):
		focus = focus.lerp(active_boss.global_position, 0.3)
		zoom_target = 1.22
	if cam_punch > 0.0:
		zoom_target *= 1.0 - cam_punch * 0.35
		cam_punch = move_toward(cam_punch, 0.0, delta * 1.1)
	cam_zoom = lerpf(cam_zoom, zoom_target, clampf(delta * (2.0 + cam_punch * 8.0), 0.0, 1.0))
	var target: Vector3 = focus + CAM_OFFSET * cam_zoom
	# 다른 곳(연출·순간이동)에서 카메라를 옮겼으면 부드러운 위치도 따라간다 (스냅 오차보다 크게 다르면)
	if cam_smooth == Vector3.INF or cam_smooth.distance_to(camera.global_position) > 0.5:
		cam_smooth = camera.global_position
	cam_smooth = cam_smooth.lerp(target, clampf(delta * 6.0, 0.0, 1.0))
	camera.global_position = cam_smooth
	shake_amt = move_toward(shake_amt, 0.0, delta * 1.8)
	camera.h_offset = randf_range(-1.0, 1.0) * shake_amt * 0.4
	camera.v_offset = randf_range(-1.0, 1.0) * shake_amt * 0.4
	cam_attr.dof_blur_far_distance = 33.0 * cam_zoom


## 지금 어느 발전소의 몇 암도에 있는지: 이름 표시, 음악 먹먹함, 어둡기, 안개 색
func _update_area() -> void:
	var p: Vector3 = player.global_position
	var r := Vector2(p.x, p.z).length()
	var st := -1
	if r > 10.5 and not (area < 0 and r < 22.0):   # 허브 바로 아래 비밀 방은 허브로 친다
		st = posmod(int(round(atan2(p.z, p.x) / (TAU / 8.0))), 8)
	if area >= 0:
		st = area if dungeon < 0 else dungeon
	var dk := 1
	if dungeon >= 0:
		dk = 2          # 던전 안: 방마다 등불이 있어 어둠은 일정하다
		for ri in dungeon_rooms.size():
			var rm: Dictionary = dungeon_rooms[ri]
			if not room_seen.has(ri) and (rm["rect"] as Rect2).has_point(Vector2(p.x, p.z)) and absf(p.y - float(rm["y"])) < 4.0:
				room_seen[ri] = true
	elif st >= 0:
		dk = Kit.dark_at(area, p.y)
	if st != current_stage:
		current_stage = st
		if st >= 0 and mode == "game":
			var info: Dictionary = WorldData.PLANTS[st]
			hud.call("area_banner", info["name"], info["area"])
		elif st == -1 and mode == "game":
			hud.call("area_banner", "허브", "여덟 개의 불빛")
	if dk != current_dark:
		current_dark = dk
		Audio.set_muffle((dk - 1) / 7.0 * 0.85)
		_apply_light_level()
		if dk >= 3:
			Game.show_hint("dark", "깊이 내려갈수록 어둡고(암도) 광자가 많다. 맨 아래에는 일지와 상자가 있다")
	hud.call("set_darkness", dk if st >= 0 else 0)
	var fog := Color(0.03, 0.03, 0.05)
	if st >= 0:
		fog = fog.lerp(WorldData.PLANTS[st]["fog"], Game.saturation)
	env.fog_light_color = env.fog_light_color.lerp(fog, 0.05)


func _update_interaction() -> void:
	var best: Node3D = null
	var best_d := 999.0
	if player.get("carrying") != null:
		touch.call("set_interact_ready", true)
		hud.call("set_prompt", "던지기 (%s / %s)" % [Game.key_label("attack"), Game.key_label("interact")])
		return
	if player.get("state") != 6 and not player.get("input_locked"):
		for it in get_tree().get_nodes_in_group("interact"):
			var n := it as Node3D
			var d := n.global_position.distance_to(player.global_position)
			if d < float(n.get("radius")) and d < best_d and n.call("get_prompt") != "":
				best = n
				best_d = d
	touch.call("set_interact_ready", best != null)
	if best == null:
		hud.call("set_prompt", "")
		return
	hud.call("set_prompt", best.call("get_prompt"))
	if Input.is_action_just_pressed("interact"):
		best.call("activate")


func _update_boss_trigger() -> void:
	if Game.final_state != 0 or dying or cinematic:
		return
	if active_boss != null and is_instance_valid(active_boss):
		if active_boss_stage >= 0:
			var c: Vector3 = stage_info[active_boss_stage]["arena"] if stage_info[active_boss_stage] != null else player.global_position
			if player.global_position.distance_to(c) > float(stage_info[active_boss_stage]["layout"]["boss_leave"]):
				_clear_boss()
				Audio.start_world(Game.plants)
		return
	for i in Game.PLANT_COUNT:
		if Game.boss_defeated[i] or stage_info[i] == null or stage_info[i].get("no_boss", false):
			continue
		var c: Vector3 = stage_info[i]["arena"]
		var flat := Vector2(player.global_position.x - c.x, player.global_position.z - c.z)
		if flat.length() < float(stage_info[i]["layout"]["boss_enter"]) and player.global_position.y > float(stage_info[i]["top"]) - 1.0:
			_spawn_boss(i)
			return


func _spawn_boss(i: int) -> void:
	var b := Boss.new()
	var info: Dictionary = WorldData.PLANTS[i]
	b.setup(info["key"], i, Game.plants, stage_info[i]["arena"], float(stage_info[i]["layout"]["boss_r"]))
	b.set_meta("title", info["boss"])
	world.add_child(b)
	b.set("name_text", info["boss"])
	b.defeated.connect(_on_boss_defeated.bind(i))
	active_boss = b
	active_boss_stage = i
	# 보스전 시작: 문이 닫히고(봉쇄), 바깥 몹은 덤비지 않으며, 보스가 솟아올라 포효한 뒤 이름이 뜬다
	_seal_arena(i, true)
	_calm_mobs(true)
	for s in get_tree().get_nodes_in_group("projectiles"):
		s.queue_free()
	Audio.play_track("boss")
	_boss_intro(b, info)


## 등장 연출: 카메라가 보스를 비추고 조작을 잠깐 멈춘다 (약 3초)
func _boss_intro(b: Node3D, info: Dictionary) -> void:
	player.set("input_locked", true)
	player.set("invuln", 4.0)
	player.set("velocity", Vector3.ZERO)
	cam_focus = b.global_position + Vector3(0, 1.5, 0)
	Audio.play("gate", 0.0)
	Game.shake(0.2)
	get_tree().create_timer(1.25, false).timeout.connect(func():
		if is_instance_valid(b) and active_boss == b:
			hud.call("big_title", info["boss"], info["boss_sub"], 2.6))
	get_tree().create_timer(float(b.get("intro_time")), false).timeout.connect(func():
		cam_focus = null
		if is_instance_valid(player):
			player.set("input_locked", false))


## 보스 구역 출입구 봉쇄 벽 (평소엔 꺼져 있다). 흰 빛살이 문을 막는다.
func _build_seals(k: Kit) -> Array:
	var out := []
	for g in k.arena_gaps:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(float(g[2]), 7.0, float(g[3]))
		cs.shape = bs
		cs.position.y = 3.5
		cs.disabled = true
		sb.add_child(cs)
		var long := maxf(float(g[2]), float(g[3]))
		var n := maxi(3, int(long / 0.7))
		for j in n:
			var bar := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.12, 3.2, 0.12)
			bar.mesh = bm
			var t := (float(j) + 0.5) / float(n) - 0.5
			bar.position = Vector3(t * float(g[2]) if g[2] > g[3] else 0.0, 1.6, t * float(g[3]) if g[3] >= g[2] else 0.0)
			bar.material_override = Art.glow_material(Color(0.85, 0.92, 1.0), 2.2)
			bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sb.add_child(bar)
		sb.position = k.P(float(g[0]), float(g[1]), float(g[4]))
		sb.rotation.y = k.yaw()
		sb.visible = false
		world.add_child(sb)
		out.append(sb)
	return out


func _seal_arena(i: int, on: bool) -> void:
	if i < 0 or stage_info[i] == null or not stage_info[i].has("seals"):
		return
	for sb in stage_info[i]["seals"]:
		if not is_instance_valid(sb):
			continue
		var cs := (sb as Node).get_child(0) as CollisionShape3D
		cs.set_deferred("disabled", not on)
		(sb as Node3D).visible = true
		var tw := create_tween()
		if on:
			(sb as Node3D).scale = Vector3(1, 0.05, 1)
			tw.tween_property(sb, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK)
		else:
			tw.tween_property(sb, "scale", Vector3(1, 0.05, 1), 0.4)
			tw.tween_callback(func():
				if is_instance_valid(sb):
					(sb as Node3D).visible = false)


## 보스전 중 바깥 몹: 덤비지 않고 제자리로 돌아간다
func _calm_mobs(on: bool) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.get("summoned"):
			e.set("calm", on)


func _clear_boss() -> void:
	if active_boss_stage >= 0:
		_seal_arena(active_boss_stage, false)
	_calm_mobs(false)
	cam_focus = null
	if is_instance_valid(player):
		player.set("input_locked", false)
	if active_boss != null and is_instance_valid(active_boss):
		active_boss.queue_free()
	active_boss = null
	active_boss_stage = -1
	for s in get_tree().get_nodes_in_group("projectiles"):
		s.queue_free()
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.get("summoned"):
			e.queue_free()


func _on_boss_defeated(i: int) -> void:
	var at: Vector3 = active_boss.global_position if active_boss != null and is_instance_valid(active_boss) else stage_info[i]["arena"]
	active_boss = null
	active_boss_stage = -1
	_seal_arena(i, false)
	_calm_mobs(false)
	Game.boss_defeated[i] = true
	# 광자 대량 드랍: 발전소를 바로 가동할 수 있을 만큼 (가동 비용 + 여유)
	var reward := maxi(10 + 5 * Game.plants, Game.plant_cost()) + 15
	_burst_photons(at, reward)
	Audio.start_world(Game.plants)
	Game.save_game()
	hud.call("big_title", "%s 쓰러뜨림" % WorldData.PLANTS[i]["boss"], "흡수됐던 광자 %d개가 쏟아졌다 · 바로 탑에서 발전소를 가동하자 (광자 %d)" % [reward, Game.plant_cost()], 3.5)


## 보스가 품고 있던 광자가 사방으로 튀어나왔다가 주인공에게 빨려 든다 (저장되지 않는 줍기, 사라지지 않음)
func _burst_photons(at: Vector3, total: int) -> void:
	var n := clampi(total / 3, 8, 24)
	var left := total
	for j in n:
		var v := left / (n - j)
		left -= v
		var pk := Pickup.new()
		pk.setup(Pickup.Kind.PHOTON, v)
		var a := TAU * float(j) / float(n)
		pk.position = at + Vector3(cos(a), 0.0, sin(a)) * randf_range(1.0, 3.5)
		world.add_child(pk)
		pk.set("_pop", 0.35)
		get_tree().create_timer(1.0 + 0.04 * j, false).timeout.connect(func():
			if is_instance_valid(pk):
				pk.call("magnet", 4.0))
	Fx.ring(world, at, Color(0.902, 0.976, 1.0), 6.0, 0.6)
	Audio.play("photon_big", 0.0)


func _reset_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.get("summoned"):
			e.queue_free()
		else:
			e.call("reset")
	if Game.pending > 0 and carrier_enemy != null and is_instance_valid(carrier_enemy):
		carrier_enemy.call("set_carrier", true)


func _nearest_enemy(at: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.get("summoned"):
			continue
		var n := e as Node3D
		var d := (n.get("home") as Vector3).distance_to(at)
		if d < best_d:
			best = n
			best_d = d
	return best


# ---------------------------------------------------------------- 사망

func _on_player_died(at: Vector3) -> void:
	if dying:
		return
	dying = true
	var first := Game.deaths == 0
	Game.say("쓰러졌다", 1.5)
	hud.call("fade_to", 0.6, 1.2)
	await get_tree().create_timer(1.6).timeout
	var lost := Game.process_death()
	Game.last_death_pos = at
	Game.last_death_area = area
	_clear_boss()
	carrier_enemy = null
	_reset_enemies()
	if lost > 0:
		carrier_enemy = _nearest_enemy(at)
		if carrier_enemy != null:
			carrier_enemy.call("set_carrier", true)
		var note := "(첫 사망이라 전부 되찾을 수 있다)" if first else "(되찾기 전에 또 쓰러지면 절반으로 줄어든다)"
		Game.say("광자 %d개를 빼앗겼다\n밝게 빛나는 적을 처치하면 되찾는다\n%s" % [lost, note], 4.5)
	var back := Game.respawn_point if Game.respawn_area == area else arrival
	player.call("respawn", back)
	camera.global_position = back + CAM_OFFSET
	hud.call("fade_to", 0.0, 0.8)
	Audio.start_world(Game.plants if Game.final_state != 2 else 0)
	dying = false
	if Game.final_state == 2:
		Audio.play_track("final")
		_spawn_final_boss()
	else:
		Game.save_game()


# ---------------------------------------------------------------- 최종전·엔딩

func _final_sequence() -> void:
	Game.final_state = 1
	cinematic = true
	await get_tree().create_timer(4.0).timeout
	hud.call("big_title", "빛이 돌아왔다!", "여덟 발전소가 모두 깨어났다", 4.0)
	Audio.set_layers(8, 1.0)
	await get_tree().create_timer(4.5).timeout
	# 가짜 엔딩: 발전소가 모두 꺼지고 채도가 다시 낮아진다
	player.input_locked = true
	for i in Game.PLANT_COUNT:
		_light_stage(i, false)
	Game.set_saturation_target(0.0, 0.6)
	_apply_light_level()
	Audio.silence(1.0)
	Audio.play("boss_down", -4.0, 0.5)
	Game.say("……?", 2.0)
	await get_tree().create_timer(2.5).timeout
	player.call("teleport", HUB_SPAWN + Vector3(0, 0, 3))
	cam_focus = Vector3(0, 6, 0)
	var orb_pos := Vector3(0, 12, 0)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	orb.mesh = sm
	var orb_mat := Art.glow_material(Color(1, 1, 1), 8.0)
	orb.material_override = orb_mat
	orb.position = orb_pos
	orb.scale = Vector3.ONE * 0.05
	world.add_child(orb)
	Audio.play("water_rise", 0.0, 0.6)
	for i in 64:
		var bit := MeshInstance3D.new()
		var bs := SphereMesh.new()
		bs.radius = 0.15
		bs.height = 0.3
		bit.mesh = bs
		bit.material_override = Art.glow_material(WorldData.PLANTS[i % 8]["color"].lightened(0.4), 5.0)
		var ga := TAU * (i % 8) / 8.0
		var src: Vector3 = Vector3(cos(ga), 0, sin(ga)) * 30.0 + Vector3(randf_range(-3, 3), randf_range(1, 6), randf_range(-3, 3))
		bit.position = src
		world.add_child(bit)
		var tw := create_tween()
		tw.tween_interval(randf_range(0.0, 1.5))
		tw.tween_property(bit, "position", orb_pos, randf_range(1.5, 2.5)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(bit.queue_free)
	var grow := create_tween()
	grow.tween_property(orb, "scale", Vector3.ONE * 3.0, 4.0)
	await grow.finished
	var dark := create_tween()
	dark.tween_property(orb_mat, "emission_energy_multiplier", 0.0, 2.0)
	dark.parallel().tween_property(orb_mat, "albedo_color", Color(0, 0, 0), 2.0)
	await dark.finished
	hud.call("big_title", "빛이 삼켜졌다", "", 2.5)
	Audio.play("roar", 0.0, 0.7)
	await get_tree().create_timer(2.0).timeout
	var drop := create_tween()
	drop.tween_property(orb, "position", Vector3(0, 1.5, 0), 1.0)
	drop.parallel().tween_property(orb, "scale", Vector3.ONE * 0.2, 1.0)
	await drop.finished
	orb.queue_free()
	Game.final_state = 2
	cam_focus = null
	cinematic = false
	player.input_locked = false
	Audio.play_track("final", 0.5)
	_spawn_final_boss()
	hud.call("big_title", WorldData.FINAL_BOSS, WorldData.FINAL_SUB, 3.0)


func _spawn_final_boss() -> void:
	var b := Boss.new()
	b.setup("final", 7, 8, Vector3(0, 0, -2), 8.0)
	world.add_child(b)
	b.set("name_text", WorldData.FINAL_BOSS)
	b.defeated.connect(_on_final_defeated)
	active_boss = b
	active_boss_stage = -1


func _on_final_defeated() -> void:
	active_boss = null
	Game.final_state = 3
	for i in Game.PLANT_COUNT:
		_light_stage(i, true)
	Game.set_saturation_target(1.0, 0.25)
	_apply_light_level()
	Audio.start_world(8)
	Game.save_game()
	hud.call("big_title", "빛이 돌아왔다", "이번에는 진짜로.", 5.0)
	await get_tree().create_timer(5.5).timeout
	hud.call("credits", WorldData.CREDITS, Game.play_time, Game.deaths, Game.kills)
