extends Node
## 게임 전체 상태 (자동 로드: Game): 진행 상황, 설정, 저장/불러오기

signal changed
signal message(text: String, duration: float)
signal device_changed
signal shake_requested(amount: float)
signal hurt_flash
signal hint(text: String)
signal settings_changed

const PLANT_COUNT := 8
const SAVE_KEY := "gwangja_save_v2"
const SETTINGS_KEY := "gwangja_settings_v2"
## 무기는 '랜턴 단검' 하나: 칼날이 유리 랜턴이고, 발전소를 깰수록 안의 광원이 바뀐다
const WEAPONS := ["랜턴 단검 · 횃불", "랜턴 단검 · 기름 등잔", "랜턴 단검 · 가스등", "랜턴 단검 · 카바이드", "랜턴 단검 · 아크등", "랜턴 단검 · 백열전구", "랜턴 단검 · 네온등", "랜턴 단검 · 형광등", "랜턴 단검 · LED"]
const WEAPON_COLORS := [
	Color(1.0, 0.55, 0.2), Color(1.0, 0.7, 0.35), Color(0.85, 0.95, 0.6),
	Color(1.0, 0.8, 0.5), Color(0.75, 0.85, 1.0), Color(1.0, 0.9, 0.7),
	Color(0.4, 0.8, 1.0), Color(0.9, 0.97, 1.0), Color(1.0, 1.0, 1.0),
]
## 몹 등급 8단계 색 (빨강은 회피 전용 예고에만 쓰므로 제외)
## 수집품 3종. id는 배치 순서와 무관한 고정 이름이다. [종류, 이름, 효과 키]
## 순수 빨강은 쓰지 않는다(몹 등급색·회피 예고와 겹치지 않게).
const GEAR := {
	"s0_cap_hydro": ["capacitor", "보조 축전기 · 섬광", "cap_hydro"],
	"s1_fil_thermal": ["filament", "전구 필라멘트 · 저장 한도 +25", "fil_thermal"],
	"s2_cap_wind": ["capacitor", "보조 축전기 · 광자 자석", "cap_wind"],
	"s3_fil_solar": ["filament", "전구 필라멘트 · 저장 한도 +25", "fil_solar"],
	"s4_prism_nuclear": ["prism", "분광 프리즘 · 균열과 숨은 사다리", "prism_nuclear"],
	"s5_prism_geo": ["prism", "분광 프리즘 · 완성", "prism_geo"],
	"s6_prism_tidal": ["prism", "분광 프리즘 · 낙하 경계", "prism_tidal"],
	"s7_fil_fusion": ["filament", "전구 필라멘트 · 시야 완화", "fil_fusion"],
}
const GEAR_COLOR := {
	"filament": Color(1.0, 0.74, 0.25),
	"prism": Color(0.3, 0.95, 0.9),
	"prism_alt": Color(0.7, 0.5, 1.0),
	"capacitor": Color(0.75, 0.92, 1.0),
}
const TOOL_COOLDOWN := 15.0
const GRADE_COLORS := [
	Color(0.62, 0.86, 0.5), Color(0.45, 0.66, 0.95), Color(0.7, 0.5, 0.95),
	Color(0.42, 0.42, 0.5), Color(0.9, 0.9, 0.96), Color(0.98, 0.8, 0.35),
	Color(0.35, 0.88, 0.84), Color(1.0, 1.0, 1.0),
]

# ---------------------------------------------------------------- 진행 상황
var photons := 0
var banked := 0
var pending := 0
var deaths := 0
var plants := 0
var plant_active: Array[bool] = []
var boss_defeated: Array[bool] = []
var pages: Array[bool] = []
var max_hp := 5
## 마지막으로 쉰 곳 (허브 또는 들판의 중간 쉼터). 쓰러지면 여기서 다시 시작한다
var respawn_point := Vector3(0, 0.2, 3)
var hp := 5
var flask_max := 2
var flasks := 2
var shop_hp_bought := 0
var shop_flask_bought := 0
var final_state := 0      # 0 진행 중, 1 연출, 2 최종 보스, 3 엔딩 이후
var collected := {}       # 주운 광자·아이템 id
var opened := {}          # 열린 지름길·문·풀린 퍼즐
var gear := {}            # 수집품 3종(필라멘트·프리즘·축전기): 고정 id → true
# 던전 (발전소 내부): 작은 열쇠 수, 보스 열쇠, 지도. 키는 던전 번호(0~7)를 문자열로
var dkeys := {}
var bkeys := {}
var dmaps := {}
var tool_cd := 0.0        # 보조 축전기 쿨다운(초, 저장하지 않음)
# 스태미나: 구르기·달리기·회전베기·패리·공격이 쓴다. 다 쓰면 잠깐 지친다(구르기·달리기·회전베기 불가). 저장하지 않는다.
var stamina := 100.0
var exhausted := false
const STAMINA_COST := {"roll": 24.0, "parry": 10.0, "spin": 30.0, "attack": 7.0, "attack3": 11.0}
const SPRINT_DRAIN := 20.0   # 초당
var hints_seen := {}
var last_death_pos := Vector3.ZERO
var play_time := 0.0
var kills := 0
var in_game := false
var pending_start := ""   # 장면을 다시 불러온 뒤 바로 시작할지: new / continue / travel

# ---------------------------------------------------------------- 씬 구조 (허브 1 + 구역 8)
const HUB_SCENE := "res://scenes/hub.tscn"
## 지금 있는 곳: -1 허브, 0~7 구역(Stage 1~8)
var current_area := -1
## 방금 떠나온 곳 (허브에서는 그 게이트 앞에 도착한다)
var came_from := -1
## 마지막으로 쉰 곳의 구역과 위치. 쓰러지면 여기서 다시 시작한다
var respawn_area := -1
## 광자를 빼앗긴 곳의 구역 (그 구역에 들어가면 빛나는 적이 다시 나타난다)
var last_death_area := -1
## 테스트가 씬 전환을 대신 처리할 때 쓰는 연결점 (게임에서는 비어 있다)
var scene_host: Node = null


## 던전(발전소 내부)은 area 10~17 (구역 번호 + 10)
const DUNGEON_BASE := 10


func scene_for(area: int) -> String:
	if area >= DUNGEON_BASE:
		return "res://scenes/dungeon_%d.tscn" % (area - DUNGEON_BASE + 1)
	return HUB_SCENE if area < 0 else "res://scenes/stage_%d.tscn" % (area + 1)


func dkey(d: int) -> int:
	return int(dkeys.get(str(d), 0))


func has_bkey(d: int) -> bool:
	return bool(bkeys.get(str(d), false))


## 다른 구역으로 이동: 진행도를 저장하고 씬을 바꾼다. 새 씬은 pending_start == "travel"로 시작한다.
func travel(target: int) -> void:
	came_from = current_area
	current_area = target
	pending_start = "travel"
	save_game()
	if scene_host != null and is_instance_valid(scene_host):
		scene_host.call("host_travel", target)
		return
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(scene_for(target))

var saturation := 0.0
var saturation_target := 0.0
var saturation_speed := 0.4
var device := "kb"

# ---------------------------------------------------------------- 설정
const DEFAULT_SETTINGS := {
	"vol_master": 0.9, "vol_music": 0.75, "vol_sfx": 0.9,
	"quality": "high", "render_scale": 1.0, "shadows": true, "bloom": true, "dof": true,
	"msaa": 1, "brightness": 1.0, "particles": 1.0, "show_fps": false,
	"shake": true, "easy": false, "touch_scale": 1.0, "hints": true, "pixel": 1, "saturation": 1.0, "contrast": 1.0,
}
var settings := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	settings = DEFAULT_SETTINGS.duplicate()
	if OS.has_feature("web") or OS.has_feature("mobile"):
		apply_preset("medium", false)
	load_settings()
	new_game()
	_setup_input()
	RenderingServer.global_shader_parameter_set("world_saturation", 0.0)


func new_game() -> void:
	respawn_point = Vector3(0, 0.2, 3)
	respawn_area = -1
	current_area = -1
	came_from = -1
	last_death_area = -1
	photons = 0
	banked = 0
	pending = 0
	deaths = 0
	plants = 0
	plant_active.clear()
	boss_defeated.clear()
	pages.clear()
	for i in PLANT_COUNT:
		plant_active.append(false)
		boss_defeated.append(false)
		pages.append(false)
	pages.append(false)  # 9번째: 허브의 첫 쪽
	max_hp = 5
	hp = 5
	flask_max = 2
	flasks = 2
	shop_hp_bought = 0
	shop_flask_bought = 0
	final_state = 0
	collected = {}
	opened = {}
	gear = {}
	dkeys = {}
	bkeys = {}
	dmaps = {}
	tool_cd = 0.0
	stamina = 100.0
	exhausted = false
	hints_seen = {}
	last_death_pos = Vector3.ZERO
	play_time = 0.0
	kills = 0
	saturation = 0.0
	saturation_target = 0.0
	RenderingServer.global_shader_parameter_set("world_saturation", 0.0)


func _process(delta: float) -> void:
	if in_game and not get_tree().paused:
		play_time += delta
	if not is_equal_approx(saturation, saturation_target):
		saturation = move_toward(saturation, saturation_target, delta * saturation_speed)
		RenderingServer.global_shader_parameter_set("world_saturation", saturation)


func _input(event: InputEvent) -> void:
	var d := device
	if event is InputEventKey:
		d = "kb"
	elif event is InputEventMouseButton and (event as InputEventMouseButton).device != InputEvent.DEVICE_ID_EMULATION:
		d = "kb"
	elif event is InputEventJoypadButton:
		d = "pad"
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4:
		d = "pad"
	elif event is InputEventScreenTouch:
		d = "touch"
	if d != device:
		device = d
		device_changed.emit()
	# 마우스 버튼 = 공격/패리 (터치가 흉내 낸 마우스 입력은 무시한다)
	if event is InputEventMouseButton and (event as InputEventMouseButton).device != InputEvent.DEVICE_ID_EMULATION and in_game:
		var mb := event as InputEventMouseButton
		var action := ""
		if mb.button_index == MOUSE_BUTTON_LEFT:
			action = "attack"
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			action = "parry"
		if action != "" and not get_tree().paused:
			if mb.pressed:
				Input.action_press(action)
			else:
				Input.action_release(action)


# ---------------------------------------------------------------- 값 계산

func eff_max_hp() -> int:
	return max_hp + (2 if settings.get("easy", false) else 0)


## 쉬움 모드에서는 몹의 예고가 더 길다.
func windup_mult() -> float:
	return 1.35 if settings.get("easy", false) else 1.0


func weapon_index() -> int:
	return mini(plants, 8)


func weapon_name() -> String:
	return WEAPONS[weapon_index()]


func weapon_color() -> Color:
	return WEAPON_COLORS[weapon_index()]


## 사거리 배율: 발전소 하나마다 +4% (8개 = ×1.32)
func weapon_reach() -> float:
	return 1.0 + 0.04 * plants


## 광원 이름만 (예: "횃불")
func weapon_core_name() -> String:
	return weapon_name().get_slice(" · ", 1)


func weapon_mult() -> float:
	return 1.0 + 0.25 * plants


func bank_cap() -> int:
	return 30 + 30 * plants + (25 if has_gear("fil_thermal") else 0) + (25 if has_gear("fil_solar") else 0)


## 스태미나 최대치: 기본 100, 발전소 하나마다 +5
func stamina_max() -> float:
	return 100.0 + 5.0 * plants


## 스태미나를 쓴다. 모자라면 false (지친 상태에서는 구르기·달리기·회전베기를 못 한다)
func use_stamina(kind: String, amount := -1.0) -> bool:
	var cost: float = amount if amount >= 0.0 else float(STAMINA_COST.get(kind, 0.0))
	if exhausted and kind in ["roll", "spin", "sprint"]:
		return false
	stamina = maxf(stamina - cost, 0.0)
	if stamina <= 0.0 and not exhausted:
		exhausted = true
		say("지쳤다 — 잠깐 숨을 고르자", 1.2)
	return true


## 수집품: 효과 키(cap_hydro 등)를 가졌는가
func has_gear(effect: String) -> bool:
	for id in gear:
		if GEAR.has(id) and GEAR[id][2] == effect:
			return true
	return false


func gear_count(kind: String) -> int:
	var n := 0
	for id in gear:
		if GEAR.has(id) and GEAR[id][0] == kind:
			n += 1
	return n


func gear_total(kind: String) -> int:
	var n := 0
	for id in GEAR:
		if GEAR[id][0] == kind:
			n += 1
	return n


## 시야(주인공 빛 반경) 계산에 쓰는 광자 수. 시야 완화 필라멘트가 있으면 +25 보정.
func vision_photons() -> int:
	return photons + (25 if has_gear("fil_fusion") else 0)


## 분광 프리즘으로 보이는 윤곽: edge(낙하 경계) / secret(균열 벽·숨은 사다리) / path(비밀 샛길)
func prism_sees(tag: String) -> bool:
	if has_gear("prism_geo"):
		return true
	match tag:
		"edge": return has_gear("prism_tidal")
		"secret": return has_gear("prism_nuclear")
	return false


func has_tool() -> bool:
	return has_gear("cap_hydro") or has_gear("cap_wind")


func plant_cost() -> int:
	return 25 + 10 * plants


func enemy_grade() -> int:
	return mini(plants, 7)


func round_half_up(x: float) -> int:
	return int(floor(x + 0.5))


func add_photons(n: int) -> void:
	photons += n
	changed.emit()


func say(text: String, duration := 3.0) -> void:
	message.emit(text, duration)


func shake(amount: float) -> void:
	if settings.get("shake", true):
		shake_requested.emit(amount)


## 한 번만 보여 주는 도움말
func show_hint(id: String, text: String) -> void:
	if hints_seen.has(id) or not settings.get("hints", true):
		return
	hints_seen[id] = true
	hint.emit(text)


## 사망 시 빼앗길 광자 수: 첫 사망은 전부, 이후로는 죽을 때마다 절반(반올림)
func process_death() -> int:
	var factor := 1.0 if deaths == 0 else 0.5
	deaths += 1
	pending = round_half_up(float(pending + photons) * factor)
	photons = 0
	hp = eff_max_hp()
	flasks = flask_max
	changed.emit()
	return pending


func recover_pending() -> void:
	if pending > 0:
		say("광자 %d개를 되찾았다" % pending)
		photons += pending
		pending = 0
		Audio.play("photon_big", 0.0, 0.8, 0.0)
		changed.emit()


func set_saturation_target(v: float, speed := 0.4) -> void:
	saturation_target = clampf(v, 0.0, 1.0)
	saturation_speed = speed


func set_saturation_now(v: float) -> void:
	saturation = v
	saturation_target = v
	RenderingServer.global_shader_parameter_set("world_saturation", v)


# ---------------------------------------------------------------- 키 안내

func key_label(action: String) -> String:
	var kb := {"attack": "J", "parry": "K", "roll": "Shift", "jump": "Space", "interact": "E", "heal": "Q", "pause": "Esc", "tool": "R"}
	var pad := {"attack": "X", "parry": "LB", "roll": "B", "jump": "A", "interact": "Y", "heal": "Select", "pause": "Start", "tool": "R3"}
	var touch := {"attack": "공격", "parry": "패리", "roll": "구르기", "jump": "점프", "interact": "조사", "heal": "회복", "pause": "메뉴 버튼", "tool": "축전"}
	match device:
		"pad": return pad.get(action, action)
		"touch": return touch.get(action, action)
	return kb.get(action, action)


func interact_hint() -> String:
	return "(%s)" % key_label("interact")


func rumble(weak: float, strong: float, sec: float) -> void:
	if device == "pad":
		for id in Input.get_connected_joypads():
			Input.start_joy_vibration(id, weak, strong, sec)


# ---------------------------------------------------------------- 설정

func apply_preset(q: String, emit := true) -> void:
	settings["quality"] = q
	match q:
		"low":
			settings.merge({"render_scale": 0.7, "shadows": false, "bloom": false, "dof": false, "msaa": 0, "particles": 0.4}, true)
		"medium":
			settings.merge({"render_scale": 0.85, "shadows": false, "bloom": true, "dof": false, "msaa": 0, "particles": 0.7}, true)
		"high":
			settings.merge({"render_scale": 1.0, "shadows": true, "bloom": true, "dof": true, "msaa": 1, "particles": 1.0}, true)
	if emit:
		settings_changed.emit()


func set_setting(key: String, value) -> void:
	settings[key] = value
	if key in ["render_scale", "shadows", "bloom", "dof", "msaa", "particles", "pixel"]:
		settings["quality"] = "custom"
	settings_changed.emit()
	save_settings()


func particles_mult() -> float:
	return float(settings.get("particles", 1.0))


# ---------------------------------------------------------------- 저장소 (웹 = localStorage, 그 외 = 파일)

func _store(key: String, text: String) -> bool:
	if OS.has_feature("web"):
		var js := "(function(){try{localStorage.setItem(%s,%s);return 1}catch(e){return 0}})()" % [JSON.stringify(key), JSON.stringify(text)]
		return int(JavaScriptBridge.eval(js, true)) == 1
	var f := FileAccess.open("user://%s.json" % key, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	return true


func _fetch(key: String) -> String:
	if OS.has_feature("web"):
		var js := "(function(){try{return localStorage.getItem(%s)||''}catch(e){return ''}})()" % JSON.stringify(key)
		var r = JavaScriptBridge.eval(js, true)
		return str(r) if r != null else ""
	var path := "user://%s.json" % key
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


func save_settings() -> void:
	_store(SETTINGS_KEY, JSON.stringify(settings))


func load_settings() -> void:
	var t := _fetch(SETTINGS_KEY)
	if t == "":
		return
	var d = JSON.parse_string(t)
	if d is Dictionary:
		for k in d:
			settings[k] = d[k]


func has_save() -> bool:
	return _fetch(SAVE_KEY) != ""


func save_game() -> bool:
	if final_state == 1 or final_state == 2:
		return false
	var d := {
		"v": 2, "photons": photons, "banked": banked, "pending": pending, "deaths": deaths,
		"plants": plants, "plant_active": plant_active, "boss_defeated": boss_defeated, "pages": pages,
		"max_hp": max_hp, "hp": hp, "flask_max": flask_max, "flasks": flasks,
		"shop_hp_bought": shop_hp_bought, "shop_flask_bought": shop_flask_bought, "final_state": final_state,
		"collected": collected.keys(), "opened": opened.keys(), "hints_seen": hints_seen.keys(), "gear": gear.keys(),
		"dkeys": dkeys, "bkeys": bkeys, "dmaps": dmaps,
		"last_death": [last_death_pos.x, last_death_pos.y, last_death_pos.z],
		"respawn": [respawn_point.x, respawn_point.y, respawn_point.z],
		"respawn_area": respawn_area, "last_death_area": last_death_area, "current_area": current_area,
		"play_time": play_time, "kills": kills,
	}
	return _store(SAVE_KEY, JSON.stringify(d))


func load_game() -> bool:
	var t := _fetch(SAVE_KEY)
	if t == "":
		return false
	var d = JSON.parse_string(t)
	if not (d is Dictionary):
		return false
	new_game()
	photons = int(d.get("photons", 0))
	banked = int(d.get("banked", 0))
	pending = int(d.get("pending", 0))
	deaths = int(d.get("deaths", 0))
	plants = int(d.get("plants", 0))
	for i in PLANT_COUNT:
		plant_active[i] = bool(d.get("plant_active", [])[i]) if i < d.get("plant_active", []).size() else false
		boss_defeated[i] = bool(d.get("boss_defeated", [])[i]) if i < d.get("boss_defeated", []).size() else false
	var pg: Array = d.get("pages", [])
	for i in pages.size():
		pages[i] = bool(pg[i]) if i < pg.size() else false
	max_hp = int(d.get("max_hp", 5))
	var rp: Array = d.get("respawn", [0, 0.2, 3])
	respawn_point = Vector3(float(rp[0]), float(rp[1]), float(rp[2])) if rp.size() == 3 else Vector3(0, 0.2, 3)
	hp = int(d.get("hp", max_hp))
	flask_max = int(d.get("flask_max", 2))
	flasks = int(d.get("flasks", flask_max))
	shop_hp_bought = int(d.get("shop_hp_bought", 0))
	shop_flask_bought = int(d.get("shop_flask_bought", 0))
	final_state = int(d.get("final_state", 0))
	for k in d.get("collected", []):
		collected[str(k)] = true
	for k in d.get("opened", []):
		opened[str(k)] = true
	for k in d.get("hints_seen", []):
		hints_seen[str(k)] = true
	for k in d.get("gear", []):
		gear[str(k)] = true
	dkeys = (d.get("dkeys", {}) as Dictionary).duplicate()
	bkeys = (d.get("bkeys", {}) as Dictionary).duplicate()
	dmaps = (d.get("dmaps", {}) as Dictionary).duplicate()
	var ld: Array = d.get("last_death", [0, 0, 0])
	last_death_pos = Vector3(ld[0], ld[1], ld[2])
	respawn_area = int(d.get("respawn_area", -1))
	last_death_area = int(d.get("last_death_area", -1))
	current_area = int(d.get("current_area", respawn_area))
	play_time = float(d.get("play_time", 0.0))
	kills = int(d.get("kills", 0))
	set_saturation_now(1.0 if final_state == 3 else plants / 8.0)
	return true


func delete_save() -> void:
	_store(SAVE_KEY, "")


# ---------------------------------------------------------------- 입력

func _setup_input() -> void:
	var keys := {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"jump": [KEY_SPACE], "roll": [KEY_SHIFT, KEY_L], "attack": [KEY_J],
		"parry": [KEY_K], "interact": [KEY_E], "heal": [KEY_Q], "pause": [KEY_ESCAPE, KEY_P, KEY_TAB], "tool": [KEY_R],
		"debug_photons": [KEY_F1], "debug_plant": [KEY_F2],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	var pads := {
		"jump": JOY_BUTTON_A, "roll": JOY_BUTTON_B, "attack": JOY_BUTTON_X,
		"parry": JOY_BUTTON_LEFT_SHOULDER, "interact": JOY_BUTTON_Y, "heal": JOY_BUTTON_BACK,
		"pause": JOY_BUTTON_START,
	}
	for action in pads:
		var jb := InputEventJoypadButton.new()
		jb.button_index = pads[action]
		InputMap.action_add_event(action, jb)
	var dpad := {"move_left": JOY_BUTTON_DPAD_LEFT, "move_right": JOY_BUTTON_DPAD_RIGHT,
		"move_up": JOY_BUTTON_DPAD_UP, "move_down": JOY_BUTTON_DPAD_DOWN,
		"attack": JOY_BUTTON_RIGHT_SHOULDER, "heal": JOY_BUTTON_LEFT_STICK, "tool": JOY_BUTTON_RIGHT_STICK}
	for action in dpad:
		var db := InputEventJoypadButton.new()
		db.button_index = dpad[action]
		InputMap.action_add_event(action, db)
	var triggers := {"attack": JOY_AXIS_TRIGGER_RIGHT, "parry": JOY_AXIS_TRIGGER_LEFT}
	for action in triggers:
		var tm := InputEventJoypadMotion.new()
		tm.axis = triggers[action]
		tm.axis_value = 1.0
		InputMap.action_add_event(action, tm)
	var axes := {"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0]}
	for action in axes:
		var jm := InputEventJoypadMotion.new()
		jm.axis = axes[action][0]
		jm.axis_value = axes[action][1]
		InputMap.action_add_event(action, jm)
	for action in ["move_left", "move_right", "move_up", "move_down"]:
		InputMap.action_set_deadzone(action, 0.2)


## 받침에 맞는 조사 (이/가, 을/를, 은/는)
func josa(word: String, with_final: String, without_final: String) -> String:
	if word.is_empty():
		return word
	var c := word.unicode_at(word.length() - 1)
	if c >= 0xAC00 and c <= 0xD7A3 and (c - 0xAC00) % 28 != 0:
		return word + with_final
	return word + without_final
