extends CharacterBody3D
## 주인공: 이동, 점프, 구르기(무적), 3연타, 모아베기(회전), 패리, 낙하·용암·물·바람 반응
## 보이는 것: 방향별 스프라이트, 발밑 방향 표시, 휘두른 궤적, 모으기 고리, 타격 불꽃·숫자·역경직

signal died(at: Vector3)

const Telegraph := preload("res://scripts/telegraph.gd")

const SPEED := 4.7
const JUMP_VELOCITY := 9.0
const GRAVITY := 22.0
const ROLL_SPEED := 9.4
const ROLL_TIME := 0.38
const ROLL_IFRAMES := 0.32
const HIT_AT := 0.08
const ATTACK_HALF_ANGLE := 1.32
const PARRY_TIME := 0.42
const PARRY_WINDOW := 0.2
const CHARGE_TIME := 0.55
const SAFE_FALL := 3.5
const VOID_Y := -30.0
const PIXEL := 0.046
## 플레이어 축소(0.68배)에 맞춘 사거리 배율. 아래 거리 수치는 축소 전 기준이고 여기에 곱한다.
const REACH_SCALE := 0.88
## 연타 단계별 (1타 횡베기 · 2타 찌르기 · 3타 회전 내려베기)
## reach 판정 거리(축소 전) · half 반각 · mult 피해 배율 · total 전체 시간 · hit_at 판정 시각 · lunge 전진 ·
## knock 밀어내기 · stop 히트스톱 · glow 타격 발광 배율 · shake 흔들림 · variant 리그 동작
const COMBO := [
	{"reach": 1.6, "half": 1.3, "mult": 1.0, "total": 0.26, "hit_at": 0.07, "lunge": 3.0, "knock": 4.0, "stop": 0.05, "glow": 1.0, "shake": 0.1, "variant": 0},
	{"reach": 2.3, "half": 0.4, "mult": 1.25, "total": 0.30, "hit_at": 0.06, "lunge": 7.5, "knock": 6.0, "stop": 0.07, "glow": 1.0, "shake": 0.14, "variant": 1},
	{"reach": 1.9, "half": 1.7, "mult": 1.7, "total": 0.65, "hit_at": 0.14, "lunge": 2.0, "knock": 10.0, "stop": 0.10, "glow": 1.4, "shake": 0.24, "variant": 2},
]
const SPIN_REACH := 2.4          # 모아 베기 (축소 전)
const AIM_REACH := 2.8           # 조준 보정 (축소 전)
const EXECUTE_TIME := 0.55
const EXECUTE_RANGE := 2.0

enum State { NORMAL, ROLL, ATTACK, PARRY, HURT, HEAL, DEAD, SPIN, EXECUTE }

var state := State.NORMAL
var state_t := 0.0
var anim_t := 0.0
var facing := Vector3(0, 0, 1)
var invuln := 0.0
var roll_cd := 0.0
var air_peak_y := 0.0
var was_on_floor := true
var attack_done := false
var combo := 0
var combo_t := 0.0
var queued := false
var hold_t := 0.0
var rig: PartRig
var glow_mod := Color.WHITE
var flash_t := 0.0
var ghost_t := 0.0
var dust_t := 0.0
var charged := false
var last_ground := Vector3.ZERO
var safe_ground := Vector3(0, 0.2, 3)
var safe_t := 0.0
var input_locked := false
var squash := 0.0
var push := Vector3.ZERO
var lift_v := 0.0
var slow := 1.0
var step_t := 0.0
var beat_t := 0.0

var frames: Dictionary
var sprite: Sprite3D
var xray: Sprite3D
var occluded := false
var lamp: Sprite3D            # (예전 등불 스프라이트, 이제 쓰지 않는다 — 랜턴 단검 dagger가 대신한다)
var dagger: LanternDagger
var dagger_pivot: Node3D       # 손 위치 (몸통 관절 아래)
var exec_target: Node3D = null
var carrying: Node3D = null    # 머리 위로 든 빛 소품 (전구·형광등)
var _dagger_k := 0.0
var _dagger_st := "idle"
var aura: OmniLight3D
var daylight_t := 0.0   # 보조 축전기 섬광이 남은 시간
var stamina_rest := 0.0  # 스태미나를 쓴 뒤 회복이 시작되기까지 남은 시간
var roll_hold := 0.0     # 구르기 버튼을 누르고 있는 시간 (길게 누르면 달리기)
var sprinting := false
# 수영: 맑은 물(Tide.clean) 속에서는 수면으로 떠오르고, 수위가 오르면 같이 올라간다
var water_y := -1000.0
var water_frame := -10
var swimming := false
var _ripple_t := 0.0
const SPRINT_MULT := 1.55
var flash: OmniLight3D
var marker: Node3D
var slash: Node3D
var guard: Node3D
var charge_ring: Node3D


func _ready() -> void:
	add_to_group("player")
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.24
	cap.height = 0.82
	shape.shape = cap
	shape.position.y = 0.41
	add_child(shape)
	floor_snap_length = 0.32
	floor_max_angle = deg_to_rad(50)
	floor_constant_speed = true
	floor_block_on_wall = true
	safe_margin = 0.015
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON

	frames = Art.player_frames()
	sprite = Art.sprite(frames["down_idle_0"], "base", PIXEL, false)
	add_child(sprite)
	# 가림 실루엣: 지형 뒤에 가려지면 깊이 검사 없이 푸른 윤곽으로 보인다
	xray = Art.sprite(frames["down_idle_0"], "base", PIXEL, false)
	xray.no_depth_test = true
	xray.render_priority = 20
	xray.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	xray.modulate = Color(0.45, 0.8, 1.25, 0.55)
	xray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	xray.visible = false
	add_child(xray)
	# 파츠 리그: 머리 / 몸통 / 양발 관절을 따로 움직인다 (원본 스프라이트는 상태 앵커로만 남는다)
	rig = PartRig.attach(self, frames["down_idle_0"], sprite, null, null, null, "walker", 0.40, 0.82, true)
	# 랜턴 단검: 몸통 관절 아래 손 피벗
	dagger_pivot = Node3D.new()
	(rig.joints["torso"] as Node3D).add_child(dagger_pivot)
	dagger = LanternDagger.new(PIXEL)
	dagger_pivot.add_child(dagger)

	aura = OmniLight3D.new()
	aura.position.y = 0.8
	aura.light_color = Color(0.9, 0.95, 1.0)
	add_child(aura)
	flash = OmniLight3D.new()
	flash.position = Vector3(0, 0.55, 0)
	flash.visible = false
	add_child(flash)

	marker = Telegraph.new()
	add_child(marker)
	marker.call("sector", 0.75, 0.42, 0.62)
	marker.call("show_at", Color(0.9, 0.95, 1.0, 0.55))
	marker.call("set_base_alpha", 0.5)
	slash = Telegraph.new()
	add_child(slash)
	guard = Telegraph.new()
	add_child(guard)
	guard.call("sector", 1.0, 1.05, 0.72)
	charge_ring = Telegraph.new()
	add_child(charge_ring)
	ContactShadow.attach(self, 0.34)
	charge_ring.call("circle", 1.9)

	apply_settings()
	_update_glow()
	Game.changed.connect(_update_glow)
	Game.settings_changed.connect(apply_settings)


func apply_settings() -> void:
	aura.shadow_enabled = bool(Game.settings.get("shadows", false))


## 광자를 들고 있을수록 주인공이 밝아지고 시야가 넓어진다.
func _update_glow() -> void:
	var p := float(Game.photons)
	var pv := float(Game.vision_photons())
	var bright := float(Game.settings.get("brightness", 1.0))
	aura.omni_range = clampf(9.0 + sqrt(pv) * 1.15, 9.0, 22.0) * (0.85 + 0.15 * bright)
	aura.light_energy = (1.2 + minf(p * 0.01, 1.2)) * bright
	if daylight_t > 0.0:
		# 보조 축전기 섬광: 3초 동안 대낮처럼 넓고 밝게 (끝 0.5초는 서서히 돌아온다)
		var k := clampf(daylight_t / 0.5, 0.0, 1.0)
		aura.omni_range = lerpf(aura.omni_range, 30.0, k)
		aura.light_energy = lerpf(aura.light_energy, 4.5 * bright, k)
	var b := 0.85 + minf(p * 0.012, 2.0)
	glow_mod = Color(b, b, b * 1.04)
	if state != State.DEAD:
		sprite.modulate = glow_mod


# ---------------------------------------------------------------- 외부에서 주는 힘 (바람·물·간헐천)

func add_push(v: Vector3) -> void:
	push += v


func add_lift(v: float) -> void:
	lift_v = maxf(lift_v, v)


func add_slow(m: float) -> void:
	slow = minf(slow, m)


func launch(vy: float) -> void:
	velocity.y = vy
	air_peak_y = global_position.y + vy * vy / (2.0 * GRAVITY)
	squash = -0.3
	Fx.ring(get_parent(), global_position, Color(0.5, 0.95, 1.0), 2.0, 0.3)


## 피할 수 없는 지형 피해 (불 웅덩이, 차가운 물)
func hazard_damage(dmg: int, text: String) -> void:
	if state == State.DEAD or invuln > 0.0:
		return
	if text != "":
		Game.say(text, 1.2)
	_apply_damage(dmg, Vector3.ZERO, true)
	invuln = maxf(invuln, 0.8)


## 용암·낭떠러지: 마지막 안전한 자리로 돌아오고 체력을 잃는다.
func hazard_return(dmg: int, text: String) -> void:
	if state == State.DEAD:
		return
	teleport(safe_ground + Vector3(0, 0.3, 0))
	Game.say(text, 1.5)
	Audio.play("sizzle" if text.contains("용암") else "hurt", -2.0)
	invuln = 0.0
	_apply_damage(dmg, Vector3.ZERO, true)
	invuln = 1.0


# ---------------------------------------------------------------- 매 프레임

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		push = Vector3.ZERO
		return
	state_t += delta
	anim_t += delta
	invuln = maxf(invuln - delta, 0.0)
	roll_cd = maxf(roll_cd - delta, 0.0)
	Game.tool_cd = maxf(Game.tool_cd - delta, 0.0)
	if daylight_t > 0.0:
		daylight_t = maxf(daylight_t - delta, 0.0)
		_update_glow()
	combo_t = maxf(combo_t - delta, 0.0)
	if combo_t <= 0.0 and state != State.ATTACK:
		combo = 0
	_update_stamina(delta)

	var input := Vector2.ZERO
	if not input_locked:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector3(input.x, 0, input.y)
	if dir.length() > 1.0:
		dir = dir.normalized()

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
		air_peak_y = maxf(air_peak_y, global_position.y)
	else:
		last_ground = global_position
	if lift_v > 0.0:
		velocity.y = maxf(velocity.y, lift_v)
		air_peak_y = global_position.y
	_update_swim(delta)

	_update_charge(delta)

	match state:
		State.NORMAL:
			if dir.length() > 0.1:
				facing = dir.normalized()
			var spd := SPEED * slow * (0.55 if hold_t > 0.2 else 1.0) * (0.85 if carrying != null else 1.0)
			# 달리기: 구르기 버튼을 길게 누르고 움직이면 빨라진다 (스태미나를 계속 쓴다)
			sprinting = not input_locked and roll_hold > 0.3 and dir.length() > 0.1 and is_on_floor() and not Game.exhausted
			if sprinting:
				spd *= SPRINT_MULT
				Game.use_stamina("sprint_tick", Game.SPRINT_DRAIN * delta)
				stamina_rest = 0.5
			velocity.x = dir.x * spd
			velocity.z = dir.z * spd
			if not input_locked:
				_read_actions(dir)
		State.ROLL:
			velocity.x = facing.x * ROLL_SPEED * slow
			velocity.z = facing.z * ROLL_SPEED * slow
			if state_t >= ROLL_TIME:
				_set_state(State.NORMAL)
				roll_cd = 0.12
		State.ATTACK:
			var c: Dictionary = COMBO[combo]
			var hat: float = c["hit_at"]
			velocity.x = move_toward(velocity.x, 0, 25 * delta)
			velocity.z = move_toward(velocity.z, 0, 25 * delta)
			if state_t >= hat and not attack_done:
				attack_done = true
				_do_hit(float(c["reach"]) * strike_reach(), c["half"], c["mult"], c["knock"], false)
			if Input.is_action_just_pressed("attack"):
				queued = true
			# 공격이 끝나 갈 때 구르기로 끊을 수 있다
			if state_t > hat + 0.06 and Input.is_action_just_pressed("roll") and not input_locked and _pay("roll"):
				_start_roll(dir)
			elif state_t >= float(c["total"]):
				if queued and _find_executable() != null:
					_start_execute(_find_executable())
				elif queued and combo < 2 and _pay("attack3" if combo == 1 else "attack"):
					combo += 1
					_start_attack()
				else:
					combo_t = 0.35 if combo < 2 else 0.0
					if combo >= 2:
						combo = 0
					_set_state(State.NORMAL)
		State.SPIN:
			velocity.x = move_toward(velocity.x, 0, 20 * delta)
			velocity.z = move_toward(velocity.z, 0, 20 * delta)
			if state_t >= 0.12 and not attack_done:
				attack_done = true
				_do_hit(SPIN_REACH * strike_reach(), PI, 2.0, 8.0, true)
			if state_t >= 0.5:
				_set_state(State.NORMAL)
		State.PARRY, State.HEAL:
			velocity.x = move_toward(velocity.x, 0, 40 * delta)
			velocity.z = move_toward(velocity.z, 0, 40 * delta)
			var dur := PARRY_TIME if state == State.PARRY else 0.6
			if state == State.PARRY and state_t > PARRY_WINDOW and guard.visible and not guard.get("flashing"):
				guard.call("flash_out", 0.12)
			if state_t >= dur:
				_set_state(State.NORMAL)
		State.HURT:
			velocity.x = move_toward(velocity.x, 0, 20 * delta)
			velocity.z = move_toward(velocity.z, 0, 20 * delta)
			if state_t >= 0.3:
				_set_state(State.NORMAL)
		State.EXECUTE:
			_tick_execute()

	velocity.x += push.x
	velocity.z += push.z
	push = Vector3.ZERO
	lift_v = 0.0
	slow = 1.0
	move_and_slide()

	# 착지: 찌그러짐 + 낙하 피해
	if is_on_floor() and not was_on_floor:
		var drop := air_peak_y - global_position.y
		squash = clampf(drop * 0.08, 0.12, 0.35)
		Fx.dust(get_parent(), global_position + Vector3(0, 0.05, 0), 4 + int(minf(drop, 5.0)), Color(0.75, 0.75, 0.8), 1.4)
		Audio.play("land", -8.0 + minf(drop, 6.0), 1.0)
		if drop > SAFE_FALL:
			var dmg := int(ceil((drop - SAFE_FALL) / 2.0))
			Game.say("낙하 피해 -%d" % dmg, 1.5)
			_apply_damage(dmg, Vector3.ZERO, true)
	if is_on_floor():
		air_peak_y = global_position.y
	was_on_floor = is_on_floor()

	if global_position.y < VOID_Y:
		hazard_return(1, "낭떠러지로 떨어졌다")
	elif is_on_floor() and state == State.NORMAL:
		safe_t -= delta
		if safe_t <= 0.0:
			safe_t = 0.2
			if _ground_all_around():
				safe_ground = global_position

	# 발소리와 낮은 체력 심장 소리
	if is_on_floor() and state == State.NORMAL and Vector2(velocity.x, velocity.z).length() > 1.0:
		step_t -= delta
		if step_t <= 0.0:
			step_t = 0.3
			Audio.play("step", -14.0, 1.0, 0.15)
	if Game.hp == 1 and Game.in_game:
		beat_t -= delta
		if beat_t <= 0.0:
			beat_t = 1.0
			Audio.play("heartbeat", -6.0, 1.0, 0.0)
	_animate(delta)


func _update_charge(delta: float) -> void:
	if carrying != null:
		hold_t = 0.0
		return
	# 공격 버튼을 누르고 있으면 모은다. 다 모으면 놓을 때 회전 베기
	if state == State.NORMAL and Input.is_action_pressed("attack") and not input_locked:
		hold_t += delta
		if hold_t > 0.2:
			var k := clampf((hold_t - 0.2) / CHARGE_TIME, 0.0, 1.0)
			if not charge_ring.visible:
				charge_ring.call("show_at", Game.weapon_color())
				charge_ring.call("set_base_alpha", 0.05)
				Audio.play("charging", -10.0, 1.0, 0.0)
			charge_ring.call("set_progress", k)
			if k >= 1.0 and not charged:
				charged = true
				Audio.play("charge_ready", -4.0, 1.0, 0.0)
				Fx.ring(get_parent(), global_position, Game.weapon_color(), 2.1, 0.25)
				Game.show_hint("charge", "다 모았다 — 놓으면 회전 베기")
	elif hold_t > 0.0:
		if charged and state == State.NORMAL and _pay("spin"):
			_start_spin()
		hold_t = 0.0
		charged = false
		if charge_ring.visible:
			charge_ring.visible = false


# ---------------------------------------------------------------- 행동

func _read_actions(dir: Vector3) -> void:
	# 소품을 들고 있으면: 공격·조사 = 던지기, 구르기 = 내려놓고 구르기 (깨진다)
	if carrying != null:
		if not is_instance_valid(carrying):
			carrying = null
		elif Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("interact"):
			throw_prop()
			return
		elif Input.is_action_just_pressed("roll") or swimming:
			drop_prop()
		else:
			if Input.is_action_just_pressed("jump") and is_on_floor():
				velocity.y = JUMP_VELOCITY
				squash = 0.25
			return
	if swimming:
		# 물속에서는 헤엄만: 수면 가까이서 점프하면 턱 위로 올라선다
		if Input.is_action_just_pressed("jump") and global_position.y > water_y - 0.85:
			velocity.y = 8.2
			Audio.play("splash", -6.0)
		return
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY
		squash = -0.2
		Audio.play("jump", -8.0)
	elif Input.is_action_just_pressed("roll") and roll_cd <= 0.0 and _pay("roll"):
		_start_roll(dir)
	elif Input.is_action_just_pressed("attack") and _find_executable() != null:
		_start_execute(_find_executable())
	elif Input.is_action_just_pressed("attack"):
		if combo_t <= 0.0:
			combo = 0
		_pay("attack")
		_start_attack()
	elif Input.is_action_just_pressed("parry") and is_on_floor() and _pay("parry"):
		_set_state(State.PARRY)
		guard.call("aim", facing)
		guard.call("show_at", Color(0.9, 0.95, 1.0, 1.0))
		guard.call("set_progress", 1.0)
		guard.call("set_alpha", 0.8)
		Audio.play("swing2", -10.0, 1.5)
	elif Input.is_action_just_pressed("tool") and Game.has_tool():
		use_tool()
	elif Input.is_action_just_pressed("heal") and Game.flasks > 0 and Game.hp < Game.eff_max_hp():
		Game.flasks -= 1
		Game.hp = mini(Game.hp + 2, Game.eff_max_hp())
		Game.changed.emit()
		Audio.play("heal", -2.0)
		Fx.number(get_parent(), global_position + Vector3(0, 1.4, 0), "+2", Color(0.6, 1.0, 0.7))
		_set_state(State.HEAL)


func _start_roll(dir: Vector3) -> void:
	if dir.length() > 0.1:
		facing = dir.normalized()
	_set_state(State.ROLL)
	combo = 0
	invuln = maxf(invuln, ROLL_IFRAMES)
	Audio.play("roll", -6.0)
	Fx.ring(get_parent(), global_position, Color(0.8, 0.85, 0.95, 0.6), 0.9, 0.25)


func _start_attack() -> void:
	_aim_assist()
	attack_done = false
	queued = false
	var lunge: float = COMBO[combo]["lunge"]
	velocity.x = facing.x * lunge
	velocity.z = facing.z * lunge
	_set_state(State.ATTACK)
	Audio.play("swing%d" % (combo + 1), -4.0)


func _start_spin() -> void:
	attack_done = false
	_set_state(State.SPIN)
	Audio.play("spin", -2.0)


## 공격 방향 보정: 바라보는 쪽 70° 안의 가장 가까운 적을 향한다.
func _aim_assist() -> void:
	var best: Node3D = null
	var best_d := AIM_REACH * strike_reach()
	var targets := get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("weak_points") + get_tree().get_nodes_in_group("hittables")
	for t in targets:
		var n := t as Node3D
		if n == null or not n.is_visible_in_tree() or n.get("is_prop"):
			continue
		if n.has_method("is_alive") and not n.call("is_alive"):
			continue
		var to := n.global_position - global_position
		var flat := Vector3(to.x, 0, to.z)
		var dist := flat.length()
		if dist < 0.05 or dist > best_d or absf(to.y) > 2.5:
			continue
		if flat.normalized().dot(facing) > 0.34:
			best = n
			best_d = dist
	if best != null:
		var to := best.global_position - global_position
		facing = Vector3(to.x, 0, to.z).normalized()


func _set_state(s: State) -> void:
	state = s
	state_t = 0.0
	if s != State.PARRY and guard.visible and not guard.get("flashing"):
		guard.visible = false


## 무기는 타격 순간에만 빛난다. 바닥에 휘두른 궤적(공격 범위)이 그려진다.
func _do_hit(reach: float, half: float, mult: float, knock: float, spin: bool) -> void:
	var col := Game.weapon_color()
	var w := Game.weapon_index()
	var c: Dictionary = COMBO[combo]
	var variant: int = 3 if spin else int(c["variant"])
	slash.call("sector", reach, half, 0.25 if not spin else 0.4)
	slash.call("aim", facing)
	slash.call("show_at", Color(col.r, col.g, col.b, 1.0))
	slash.call("set_progress", 1.0)
	var from := -half
	var to := half + 0.1
	# 1타는 좌→우, 3타 회전은 반대로 크게 돈다
	slash.call("set_sweep_sign", -1.0 if variant == 2 else 1.0)
	slash.call("set_sweep", from)
	var tw := create_tween()
	tw.tween_method(func(v): slash.call("set_sweep", v), from, to, (0.05 if variant == 1 else 0.07) if not spin else 0.15)
	tw.tween_method(func(v): slash.call("set_alpha", v), 1.0, 0.0, 0.16)
	tw.tween_callback(slash.hide)

	var dmg := mult * Game.weapon_mult()
	Game.rumble(0.15, 0.0, 0.06)
	var origin := global_position
	var landed := false
	var cos_limit := cos(half)
	for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("hittables"):
		var n := e as Node3D
		if n == null or not n.has_method("take_hit"):
			continue
		if n.has_method("is_alive") and not n.call("is_alive"):
			continue
		var tgt := n.global_position - origin
		var flat := Vector3(tgt.x, 0, tgt.z)
		var hit_r := reach + (0.4 if n.is_in_group("hittables") else 0.0)
		if absf(tgt.y) < 1.8 and flat.length() < hit_r and (spin or flat.length() < 0.5 or flat.normalized().dot(facing) > cos_limit):
			var push_dir := flat.normalized() if spin and flat.length() > 0.01 else facing
			n.call("take_hit", dmg, push_dir * (knock / 4.0))
			landed = true
	for wp in get_tree().get_nodes_in_group("weak_points"):
		var n := wp as Node3D
		if n == null:
			continue
		var tgt := n.global_position - (origin + Vector3(0, 0.8, 0))
		if tgt.length() < reach + 0.4 and (spin or Vector3(tgt.x, 0, tgt.z).normalized().dot(facing) > 0.0):
			n.call("take_hit", dmg)
			landed = true
	# 랜턴 단검: 맞힌 순간에만 풀 발광, 허공은 25%의 희미한 불꽃 (어둠 속 방향 확인용)
	var gl: float = (float(c["glow"]) if not spin else 1.2) if landed else 0.25
	_weapon_flash(gl, 0.0)
	flash.position = Vector3(facing.x * 0.7, 0.55, facing.z * 0.7) if not spin else Vector3(0, 0.55, 0)
	if variant == 2:
		# 3타: 바닥 충격 링
		Fx.ring(get_parent(), global_position + facing * 0.6, Color(col.r, col.g, col.b, 0.8), 1.9 * strike_reach(), 0.3)
		Fx.ghost(get_parent(), sprite, Color(col.r, col.g, col.b, 0.4), 0.3)
	elif variant == 1:
		# 2타: 칼끝을 따라 곧게 뻗는 스파크
		for i in 3:
			Fx.sparks(get_parent(), global_position + Vector3(0, 0.55, 0) + facing * (0.5 + i * reach * 0.3), facing, col, 3 if landed else 1)
		Fx.ghost(get_parent(), sprite, Color(0.6, 0.85, 1.4, 0.35), 0.18)
	if landed:
		Fx.sparks(get_parent(), global_position + Vector3(0, 0.6, 0) + facing * 0.8, facing, col, 8 + 2 * w)
		var stop: float = float(c["stop"]) if not spin else 0.1
		Fx.hitstop(get_tree(), stop)
		Game.shake(float(c["shake"]) if not spin else 0.22)
		Game.rumble(0.4, 0.2 + 0.1 * variant, 0.08)


## 랜턴 단검과 타격 광원을 함께 번쩍인다. level: 1 = 맞힘, 0.25 = 허공. white: 패리 흰 섬광
func _weapon_flash(level: float, white: float) -> void:
	var w := Game.weapon_index()
	var col := Game.weapon_color().lerp(Color(1, 1, 1), white)
	flash.light_color = col
	flash.light_energy = (2.0 + w * 0.4) * level
	flash.omni_range = (4.0 + w * 0.5) * REACH_SCALE * strike_reach() * (0.6 if level < 0.5 else 1.0)
	flash.visible = true
	var dur := 0.10 + 0.012 * w
	get_tree().create_timer(dur).timeout.connect(func(): flash.visible = false)
	if dagger != null:
		dagger.flash(level, white)


## 판정 거리 배율: 플레이어 축소 × 발전소 성장
func strike_reach() -> float:
	return REACH_SCALE * Game.weapon_reach()


## 가동한 무기 단계의 번쩍임을 미리 보여 준다 (무기 카드와 함께)
func preview_weapon() -> void:
	if dagger != null:
		dagger.rebuild()
	_weapon_flash(1.0, 0.0)


# ---------------------------------------------------------------- 처형

## 2.0m 안의 그로기(처형 가능) 몹
func _find_executable() -> Node3D:
	var best: Node3D = null
	var bd := EXECUTE_RANGE
	for e in get_tree().get_nodes_in_group("enemies"):
		var n := e as Node3D
		if n == null or not n.get("executable") or not n.call("is_alive"):
			continue
		var d := Vector2(n.global_position.x - global_position.x, n.global_position.z - global_position.z).length()
		if d < bd and absf(n.global_position.y - global_position.y) < 1.6:
			bd = d
			best = n
	return best


func _start_execute(t: Node3D) -> void:
	exec_target = t
	var to := t.global_position - global_position
	to.y = 0
	if to.length() > 0.05:
		facing = to.normalized()
	combo = 0
	attack_done = false
	invuln = maxf(invuln, EXECUTE_TIME + 0.05)
	_set_state(State.EXECUTE)
	Audio.play("swing2", -2.0, 0.8)


func _tick_execute() -> void:
	var t := exec_target
	if state_t < 0.12 and t != null and is_instance_valid(t):
		# 0.12초 동안 몹 앞까지 다가간다
		var to := t.global_position - global_position
		to.y = 0
		var gap := maxf(to.length() - 0.7, 0.0)
		var v := to.normalized() * (gap / maxf(0.12 - state_t, 0.02))
		velocity.x = v.x
		velocity.z = v.z
	else:
		velocity.x = move_toward(velocity.x, 0, 40 * get_physics_process_delta_time())
		velocity.z = move_toward(velocity.z, 0, 40 * get_physics_process_delta_time())
	if state_t >= 0.12 and not attack_done:
		attack_done = true
		if t != null and is_instance_valid(t) and t.call("is_alive"):
			t.call("execute")
		var col := Game.weapon_color()
		_weapon_flash(1.4, 0.3)
		Fx.ring(get_parent(), global_position + facing * 0.7, Color(col.r, col.g, col.b, 0.9), 2.6, 0.35)
		Fx.ring(get_parent(), global_position + facing * 0.7, Color(1, 1, 1, 0.8), 1.4, 0.25)
		Fx.sparks(get_parent(), global_position + Vector3(0, 0.6, 0) + facing * 0.8, facing, col, 24)
		Fx.number(get_parent(), global_position + Vector3(0, 1.5, 0), "처형!", Color(0.9, 0.95, 1.0), 64)
		Fx.hitstop(get_tree(), 0.15)
		Game.shake(0.3)
		Game.rumble(0.7, 0.5, 0.15)
		Audio.play("crit", 0.0, 0.8)
		var m: Node = get_parent()
		while m != null and m.get("cam_punch") == null:
			m = m.get_parent()
		if m != null:
			m.set("cam_punch", 0.6)
	if state_t >= EXECUTE_TIME:
		exec_target = null
		_set_state(State.NORMAL)


## 몹 공격을 받는다. "parried" / "dodged" / "hit" 를 돌려준다.
## 빨갛게 빛난 뒤의 공격은 패리할 수 없고 회피만 가능하다.
func receive_attack(attacker: Node3D, dmg: int, red: bool) -> String:
	if state == State.DEAD:
		return "dodged"
	if invuln > 0.0:
		if state == State.ROLL:
			Fx.number(get_parent(), global_position + Vector3(0, 1.33, 0), "회피", Color(0.8, 0.9, 1.0), 40)
			Audio.play("blink", -8.0, 1.4)
		return "dodged"
	if state == State.PARRY and state_t <= PARRY_WINDOW and not red:
		Game.rumble(0.3, 0.0, 0.1)
		Audio.play("parry", 0.0)
		# 패리 섬광: 흰빛 + 랜턴 단검 풀 발광. 무기 단계에 따라 커진다
		var w := Game.weapon_index()
		if dagger != null:
			dagger.flash(1.0, 0.7)
		flash.light_color = Color(1, 1, 1)
		flash.light_energy = 3.0 + 0.5 * w
		flash.omni_range = (4.0 + 0.5 * w) * REACH_SCALE
		flash.visible = true
		get_tree().create_timer(0.12 + 0.012 * w).timeout.connect(func(): flash.visible = false)
		# 연속 패리 리듬: 남은 패리 시간을 0.1초로 줄여 곧바로 다시 막을 수 있게
		state_t = maxf(state_t, PARRY_TIME - 0.1)
		var at := global_position + facing * 0.7
		Fx.ring(get_parent(), at, Color(1, 1, 1), 2.2, 0.3)
		Fx.sparks(get_parent(), at + Vector3(0, 0.6, 0), facing, Color(1, 1, 1), 16)
		Fx.number(get_parent(), global_position + Vector3(0, 1.4, 0), "패리!", Color(1, 1, 1), 60)
		Fx.hitstop(get_tree(), 0.12)
		Game.shake(0.2)
		return "parried"
	var pd := Vector3.ZERO
	if attacker != null:
		pd = global_position - attacker.global_position
		pd.y = 0
		pd = pd.normalized()
	_apply_damage(dmg, pd, false)
	return "hit"


func _apply_damage(dmg: int, pd: Vector3, from_fall: bool) -> void:
	flash_t = 0.1
	drop_prop()
	Game.hp -= dmg
	Game.changed.emit()
	Game.rumble(0.6, 0.8, 0.25)
	Game.shake(0.35)
	Game.hurt_flash.emit()
	Audio.play("hurt", -2.0)
	Fx.number(get_parent(), global_position + Vector3(0, 1.4, 0), "-%d" % dmg, Color(1.0, 0.75, 0.45), 56)
	Fx.sparks(get_parent(), global_position + Vector3(0, 0.6, 0), pd + Vector3(0, 0.5, 0), Color(1, 1, 1), 10)
	hold_t = 0.0
	charged = false
	charge_ring.visible = false
	if Game.hp <= 0:
		_die()
		return
	invuln = 0.7
	if not from_fall:
		Fx.hitstop(get_tree(), 0.08)
		velocity = pd * 7.0 + Vector3(0, 3.0, 0)
		_set_state(State.HURT)


func _die() -> void:
	if state == State.DEAD:
		return
	drop_prop()
	_set_state(State.DEAD)
	velocity = Vector3.ZERO
	Audio.play("death", 0.0)
	sprite.modulate = Color(0.35, 0.35, 0.35)
	sprite.visible = true
	marker.visible = false
	var d: Array = Art.dir_of(facing)
	sprite.texture = frames["%s_hurt_0" % d[0]]["base"]
	var tw := create_tween()
	tw.tween_property(sprite, "rotation:z", -PI * 0.5 if not d[1] else PI * 0.5, 0.4)
	var at := safe_ground if global_position.y < VOID_Y else global_position
	died.emit(at)


func respawn(at: Vector3) -> void:
	Game.stamina = Game.stamina_max()
	Game.exhausted = false
	global_position = at
	reset_physics_interpolation()
	safe_ground = at
	velocity = Vector3.ZERO
	air_peak_y = at.y
	invuln = 1.5
	facing = Vector3(0, 0, 1)
	sprite.rotation.z = 0.0
	combo = 0
	_set_state(State.NORMAL)
	_update_glow()
	Audio.play("respawn", -2.0)


func teleport(at: Vector3) -> void:
	global_position = at
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	air_peak_y = at.y


# ---------------------------------------------------------------- 애니메이션

func _animate(delta: float) -> void:
	var d: Array = Art.dir_of(facing)
	var dname: String = d[0]
	var flip: bool = d[1]
	var key := "%s_idle_%d" % [dname, int(anim_t * 2.0) % 2]
	var moving := Vector2(velocity.x, velocity.z).length() > 0.5
	match state:
		State.NORMAL:
			if not is_on_floor():
				key = "%s_air_0" % dname
			elif hold_t > 0.2:
				key = "%s_atk_0" % dname
			elif moving:
				key = "%s_walk_%d" % [dname, int(anim_t * 10.0) % 4]
		State.ROLL:
			key = "roll_%d" % (int(state_t / ROLL_TIME * 4.0) % 4)
			flip = facing.x < -0.1
		State.ATTACK:
			var hat: float = COMBO[combo]["hit_at"]
			if state_t < hat:
				key = "%s_atk_0" % dname
			elif state_t < hat + 0.16 + (0.12 if combo == 2 else 0.0):
				key = "%s_atk_1" % dname
		State.EXECUTE:
			key = "%s_atk_0" % dname if state_t < 0.12 else "%s_atk_1" % dname
		State.SPIN:
			# 회전 베기: 방향이 빙글 돈다
			var spin_dirs := ["down", "side", "up", "side"]
			var i := int(state_t * 16.0) % 4
			key = "%s_atk_1" % spin_dirs[i]
			flip = i == 3
		State.PARRY:
			key = "%s_parry_0" % dname
		State.HEAL:
			key = "%s_heal_0" % dname
		State.HURT, State.DEAD:
			key = "%s_hurt_0" % dname
	var fr: Dictionary = frames[key]
	sprite.texture = fr["base"]
	sprite.flip_h = flip
	squash = move_toward(squash, 0.0, delta * 1.6)
	var sx := 1.0 + squash
	var sy := 1.0 - squash
	if not is_on_floor() and velocity.y > 2.0:
		sx = 0.9
		sy = 1.12
	sprite.scale = Vector3(sx, sy, 1)
	marker.call("aim", facing)
	marker.visible = state != State.DEAD and state != State.ROLL
	var blink := invuln > 0.0 and state != State.ROLL and state != State.HURT and int(Time.get_ticks_msec() / 60) % 2 == 0
	sprite.visible = not blink
	_drive_rig(delta)
	_pose_dagger(dname, flip, key)
	_sync_xray()


## 절차적 모션: 리그에 현재 상태를 넘기고, 먼지·잔상·피격 번쩍임을 만든다.
func _drive_rig(delta: float) -> void:
	flash_t = maxf(flash_t - delta, 0.0)
	if state != State.DEAD:
		sprite.modulate = Color(3.2, 3.2, 3.2) if flash_t > 0.0 else glow_mod
	if rig == null:
		return
	var vflat := Vector2(velocity.x, velocity.z)
	var on_floor := is_on_floor()
	rig.set_enabled(state != State.ROLL)
	rig.speed = clampf(vflat.length() / SPEED, 0.0, 1.0) if on_floor and state == State.NORMAL else 0.0
	var fx := facing.x
	if vflat.length() > 0.5:
		fx = velocity.x / vflat.length()
	rig.dirx = clampf(fx, -1.0, 1.0)
	var st := "idle"
	var kk := 0.0
	match state:
		State.NORMAL:
			if not on_floor:
				st = "air"
				kk = clampf(velocity.y / 6.0, -1.0, 1.0)
			elif hold_t > 0.2:
				st = "windup"
				kk = clampf((hold_t - 0.2) / CHARGE_TIME, 0.0, 1.0)
			elif rig.speed > 0.05:
				st = "move"
		State.ATTACK:
			var c: Dictionary = COMBO[combo]
			var hat: float = c["hit_at"]
			var send: float = hat + (0.16 if combo < 2 else 0.28)
			if state_t < hat:
				st = "windup"
				kk = clampf(state_t / hat, 0.0, 1.0)
			elif state_t < send:
				st = "strike"
				kk = clampf((state_t - hat) / (send - hat), 0.0, 1.0)
			else:
				st = "recover"
				kk = clampf((state_t - send) / maxf(float(c["total"]) - send, 0.05), 0.0, 1.0)
		State.EXECUTE:
			st = "windup" if state_t < 0.12 else "strike"
			kk = clampf(state_t / 0.12, 0.0, 1.0) if state_t < 0.12 else clampf((state_t - 0.12) / 0.3, 0.0, 1.0)
		State.SPIN:
			st = "windup" if state_t < 0.12 else "strike"
			kk = clampf(state_t / 0.12, 0.0, 1.0) if state_t < 0.12 else clampf((state_t - 0.12) / 0.4, 0.0, 1.0)
		State.PARRY:
			st = "windup"
			kk = 0.7
		State.HURT:
			st = "hurt"
			kk = clampf(state_t / 0.3, 0.0, 1.0)
			rig.hit_x = signf(velocity.x) if absf(velocity.x) > 0.1 else rig.hit_x
	rig.state = st
	rig.k = kk
	rig.variant = int(COMBO[combo]["variant"]) if state == State.ATTACK else (1 if state == State.EXECUTE else 0)
	_dagger_k = kk
	_dagger_st = st
	# 발밑 먼지 (걸을 때) · 구르기·회전 잔상
	if on_floor and state == State.NORMAL and rig.speed > 0.4:
		dust_t -= delta
		if dust_t <= 0.0:
			dust_t = 0.17
			Fx.dust(get_parent(), global_position + Vector3(0, 0.05, 0), 3, Color(0.75, 0.75, 0.8), 0.8)
	if state == State.ROLL or state == State.SPIN:
		ghost_t -= delta
		if ghost_t <= 0.0:
			ghost_t = 0.05
			Fx.ghost(get_parent(), sprite, Color(0.55, 0.85, 1.4, 0.42), 0.26)


func set_occluded(on: bool) -> void:
	occluded = on


func _sync_xray() -> void:
	if xray == null:
		return
	xray.visible = occluded and sprite.visible and state != State.DEAD
	if not xray.visible:
		return
	xray.texture = sprite.texture
	xray.flip_h = sprite.flip_h
	xray.offset = sprite.offset
	xray.scale = sprite.scale
	xray.position = sprite.position
	xray.rotation = sprite.rotation


## 사방 0.6m 안에 땅이 있으면 안전한 자리로 기억한다.
func _ground_all_around() -> bool:
	var space := get_world_3d().direct_space_state
	for off in [Vector3(0.6, 0, 0), Vector3(-0.6, 0, 0), Vector3(0, 0, 0.6), Vector3(0, 0, -0.6)]:
		var from: Vector3 = global_position + off + Vector3(0, 0.35, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -1.5, 0), 1)
		q.exclude = [get_rid()]
		if space.intersect_ray(q).is_empty():
			return false
	# 움직이는 발판 위는 안전한 자리로 치지 않는다
	var down := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position + Vector3(0, -0.6, 0), 1)
	down.exclude = [get_rid()]
	var hit := space.intersect_ray(down)
	if not hit.is_empty() and hit.collider is AnimatableBody3D:
		return false
	return true


## 보조 축전기(액티브 도구 하나): 섬광(cap_hydro) + 광자 자석(cap_wind). 쿨다운을 함께 쓴다.
func use_tool() -> bool:
	if not Game.has_tool():
		return false
	if Game.tool_cd > 0.0:
		Audio.play("ui_back", -10.0)
		return false
	Game.tool_cd = Game.TOOL_COOLDOWN
	var col: Color = Game.GEAR_COLOR["capacitor"]
	if Game.has_gear("cap_hydro"):
		daylight_t = 3.0
		_update_glow()
		Fx.ring(get_parent(), global_position, col, 6.0, 0.5)
		Audio.play("zap", -4.0, 1.3)
	if Game.has_gear("cap_wind"):
		for n in get_tree().get_nodes_in_group("pickups"):
			if n.get("kind") == 0 and (n as Node3D).global_position.distance_to(global_position) < 12.0:
				n.call("magnet", 1.5)
		Fx.ring(get_parent(), global_position, col.lerp(Color(1, 1, 1), 0.4), 12.0, 0.6)
		Audio.play("photon_big", -6.0)
	Game.changed.emit()
	return true


# ---------------------------------------------------------------- 스태미나

## 행동 하나의 스태미나를 낸다. 지쳐서 못 하면 false (작은 소리로 알려 준다)
func _pay(kind: String) -> bool:
	if not Game.use_stamina(kind):
		Audio.play("ui_back", -12.0, 0.7)
		Game.changed.emit()
		return false
	stamina_rest = 0.9 if Game.exhausted else 0.55
	return true


func _update_stamina(delta: float) -> void:
	if Input.is_action_pressed("roll") and not input_locked:
		roll_hold += delta
	else:
		roll_hold = 0.0
		sprinting = false
	if stamina_rest > 0.0:
		stamina_rest -= delta
		return
	if sprinting:
		return          # 달리는 동안은 차오르지 않는다
	var mx := Game.stamina_max()
	if Game.stamina < mx:
		# 막고 있거나(패리) 공격 중에는 천천히, 가만히 있으면 빨리 찬다
		var rate := 18.0 if state in [State.PARRY, State.ATTACK, State.SPIN] else 38.0
		Game.stamina = minf(Game.stamina + rate * delta, mx)
	if Game.exhausted and Game.stamina >= mx * 0.35:
		Game.exhausted = false


# ---------------------------------------------------------------- 수영

func _update_swim(delta: float) -> void:
	var fresh := Engine.get_physics_frames() - water_frame <= 2
	var target := water_y - 0.6
	if fresh and global_position.y < target + 0.25:
		if not swimming:
			swimming = true
			Audio.play("splash", -4.0)
			Fx.ring(get_parent(), Vector3(global_position.x, water_y + 0.02, global_position.z), Color(0.7, 0.9, 1.0, 0.7), 1.4, 0.4)
			if state in [State.ROLL, State.ATTACK, State.SPIN, State.PARRY]:
				_set_state(State.NORMAL)
		# 수면 쪽으로 뜬다 (빠르게 차오르는 물에도 따라 올라간다)
		if velocity.y < 7.0:
			velocity.y = clampf((target - global_position.y) * 5.0, -4.0, 5.0)
		air_peak_y = global_position.y
		slow = minf(slow, 0.62)
		_ripple_t -= delta
		if _ripple_t <= 0.0 and Vector2(velocity.x, velocity.z).length() > 0.5:
			_ripple_t = 0.45
			Fx.ring(get_parent(), Vector3(global_position.x, water_y + 0.02, global_position.z), Color(0.7, 0.9, 1.0, 0.45), 0.9, 0.5)
	else:
		swimming = false


# ---------------------------------------------------------------- 랜턴 단검 자세

## 손 위치(도트 좌표 → 몸통 관절 기준)와 칼날 각도를 상태·타별로 정한다.
## 칼날은 피벗의 +Y 방향. rotation.z = θ 이면 칼날 방향은 (-sinθ, cosθ).
func _pose_dagger(dname: String, flip: bool, key: String) -> void:
	if dagger_pivot == null or rig == null:
		return
	var pose := "idle"
	for pz in ["atk", "parry", "heal", "hurt", "air", "walk"]:
		if key.contains("_%s_" % pz):
			pose = pz
	var lp: Vector2i = Art._lamp_pos(dname, pose)
	if pose == "atk" and key.ends_with("_1"):
		lp = Art._player_atk_lamp(dname)
	var hx := float(lp.x + 1)
	var hy := float(lp.y - 1)
	var size: Vector2i = frames["down_idle_0"]["size"]
	var sc: int = int(frames["down_idle_0"].get("scale", 1))
	var tw := float(size.x) / sc
	var th := float(size.y) / sc
	var hand := Vector3((hx + 0.5 - tw * 0.5) * PIXEL, (th - hy - 0.5) * PIXEL, 0.0)
	var sx := -1.0 if flip else 1.0
	hand.x *= sx
	var torso_rest: Vector3 = rig._rest["torso"]
	# 뒤를 볼 때(위쪽 방향)는 몸 뒤로 가려진다
	var behind := dname == "up" and pose in ["idle", "walk", "air", "parry"]
	dagger_pivot.position = Vector3(hand.x - torso_rest.x, hand.y - torso_rest.y, -0.03 if behind else 0.03)
	var th_a := -2.7
	var k := _dagger_k
	var variant: int = int(COMBO[combo]["variant"])
	match state:
		State.ATTACK:
			match variant:
				0:
					th_a = lerpf(0.0, 0.7, k) if _dagger_st == "windup" else (lerpf(0.7, -2.4, k) if _dagger_st == "strike" else -2.4)
				1:
					th_a = lerpf(-1.4, 1.2, k) if _dagger_st == "windup" else -PI * 0.5
					if _dagger_st == "strike":
						dagger_pivot.position.x += sx * PIXEL * 4.0 * (1.0 - k * 0.5)
				_:
					th_a = lerpf(-0.4, 0.2, k) if _dagger_st == "windup" else (lerpf(0.2, -TAU - 2.2, k) if _dagger_st == "strike" else -2.2)
		State.SPIN:
			th_a = -state_t * 22.0
		State.EXECUTE:
			th_a = 1.3 if state_t < 0.12 else -PI * 0.5
			if state_t >= 0.12:
				dagger_pivot.position.x += sx * PIXEL * 5.0
		State.PARRY:
			th_a = -0.25
		State.HEAL:
			th_a = 0.0
		State.HURT:
			th_a = -2.0
		_:
			if not is_on_floor():
				th_a = -2.1
	dagger_pivot.rotation.z = th_a * sx


# ---------------------------------------------------------------- 빛 소품 들기·던지기

func carry_prop(prop: Node3D) -> void:
	if carrying != null or state != State.NORMAL or prop == null:
		return
	carrying = prop
	prop.reparent(self, false)
	prop.position = Vector3(0, 1.25, 0.02)
	prop.call("set_carried", true)
	Game.show_hint("carry", "든 전구는 %s로 던진다 — 몹을 맞히면 눈부셔서 비틀거린다" % Game.key_label("attack"))


func throw_prop() -> void:
	var pr := carrying
	carrying = null
	if pr == null or not is_instance_valid(pr):
		return
	var at := pr.global_position
	pr.reparent(get_parent(), true)
	pr.global_position = at
	pr.call("throw", facing, self)
	squash = 0.2


func drop_prop() -> void:
	var pr := carrying
	carrying = null
	if pr == null or not is_instance_valid(pr):
		return
	var at := pr.global_position
	pr.reparent(get_parent(), true)
	pr.global_position = at
	pr.call("shatter", false)
