extends CharacterBody3D
## 몹: 종(species)마다 움직임과 공격이 다르다. 발전소 수에 따라 등급(8색)과 강함이 오른다.
## 모든 공격은 바닥 표시가 먼저 나타나고, 표시가 다 차는 순간 들어온다. 흰색 = 패리 가능, 빨강 = 회피만.

enum State { IDLE, CHASE, WINDUP, ATTACK, RECOVER, STUN, RETURN, DEAD, HIDDEN, DYING }

const Telegraph := preload("res://scripts/telegraph.gd")
const Projectile := preload("res://scripts/projectile.gd")
const Pool := preload("res://scripts/gimmicks/pool.gd")
const Pickup := preload("res://scripts/pickup.gd")
## 잡몹 너프: 체력 [3, 7, 14] → [2.5, 5, 10], 공격력 [1, 1, 2] → [1, 1, 1] (등급 가산도 완만하게)
const BASE_HP := [2.5, 5.0, 10.0]
const BASE_DMG := [1, 1, 1]
const WHITE := Color(0.92, 0.96, 1.0)
const RED := Color(1.0, 0.16, 0.1)
const GRAVITY := 22.0

var species := "moss_drop"
var stage := 0
var home := Vector3.ZERO
var data: Dictionary
var role := 0
var bounty := 0          # 0이면 역할별 기본 드롭(1·2·3). 소프트 랜딩 최하단 몹은 많이 떨군다.
var hp := 1.0
var max_hp := 1.0
var dmg := 1
var state := State.IDLE
var state_t := 0.0
var anim_t := 0.0
var rig: PartRig
var shadow: ContactShadow
var dust_t := 0.0
var atk: Dictionary = {}
var red_attack := false
var carrier := false
var hit_flash := 0.0
var hit_squash := 0.0
var lunge_dir := Vector3.ZERO
var facing := Vector3(0, 0, 1)
var target := Vector3.ZERO
var resolved := false
var armor := 0
var hop_t := 0.0
var trail_t := 0.0
var strafe := 1.0
var dash_from := Vector3.ZERO
var summoned := false

var frames: Dictionary
var body: Sprite3D
var detail: Sprite3D
var eyes: Sprite3D
var glow: Sprite3D
var carry_light: OmniLight3D
var shape_node: CollisionShape3D
var tele: Node3D
var stars: Label3D
var mark: Label3D
var _asleep := false
var calm := false        # 보스전 중: 바깥 몹은 덤비지 않고 제자리로 돌아간다
var _sleep_t := 0
var beam_mesh: MeshInstance3D
# 패리 연쇄 → 그로기 → 처형
const PARRY_CHAIN := 8.0
var parry_stacks := 0
var parry_chain_t := 0.0
var executable := false      # 그로기: 플레이어가 가까이서 공격하면 처형된다
var exec_label: Label3D
var drop_mult := 1
var body_base := Color(1, 1, 1)


func setup(sp: String, st: int, at: Vector3) -> void:
	species = sp
	stage = st
	home = at


func _ready() -> void:
	add_to_group("enemies")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	data = Species.DATA[species]
	role = data["role"]
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = data["r"]
	cap.height = maxf(data["h"], cap.radius * 2.0 + 0.05)
	shape.shape = cap
	shape.position.y = cap.height * 0.5
	add_child(shape)
	shape_node = shape
	collision_layer = 2
	collision_mask = 1
	var pxs: float = data["px"]
	frames = MobArt.frames(species)
	var f0: Dictionary = frames["down_idle_0"]
	body = Art.sprite(f0, "base", pxs, true)
	add_child(body)
	detail = Art.sprite(f0, "fixed", pxs, true)
	detail.position.z = 0.005
	add_child(detail)
	eyes = Art.sprite(f0, "eyes", pxs, false)
	var ec: Color = data.get("eyes", Color.WHITE)
	eyes.modulate = Color(ec.r * 1.8, ec.g * 1.8, ec.b * 1.8)
	eyes.position.z = 0.01
	add_child(eyes)
	glow = Art.sprite(f0, "base", pxs, false)
	glow.transparent = true
	glow.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	glow.position.z = 0.02
	glow.visible = false
	add_child(glow)

	carry_light = OmniLight3D.new()
	carry_light.position.y = 1.0
	carry_light.omni_range = 5.0
	carry_light.light_energy = 1.5
	carry_light.light_color = Color(0.85, 0.95, 1.0)
	carry_light.visible = false
	add_child(carry_light)

	tele = Telegraph.new()
	add_child(tele)

	stars = Label3D.new()
	stars.text = "★  ★"
	stars.font = Fx.font()
	stars.font_size = 40
	stars.outline_size = 10
	stars.modulate = Color(1.6, 1.5, 0.9)
	stars.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	stars.pixel_size = 0.008
	stars.position.y = float(data["h"]) + 0.6
	stars.visible = false
	add_child(stars)
	# 처형 표식 (흰/청백색, 빨강을 쓰지 않는다)
	exec_label = Label3D.new()
	exec_label.font = Fx.font()
	exec_label.font_size = 44
	exec_label.outline_size = 10
	exec_label.outline_modulate = Color(0.02, 0.05, 0.12, 0.95)
	exec_label.modulate = Color(0.85, 0.95, 1.4)
	exec_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	exec_label.no_depth_test = true
	exec_label.pixel_size = 0.008
	exec_label.position.y = float(data["h"]) + 1.0
	exec_label.visible = false
	add_child(exec_label)
	# 예고 표식: 흰 "!" = 패리 가능, 붉은 "!!" + 떨림 = 굴러서 피하기 (채도 변화에서 제외)
	mark = Label3D.new()
	mark.font = Fx.font()
	mark.font_size = 56
	mark.outline_size = 12
	mark.outline_modulate = Color(0, 0, 0, 0.9)
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = true
	mark.render_priority = 5
	mark.pixel_size = 0.008
	mark.position.y = float(data["h"]) + 0.75
	mark.visible = false
	add_child(mark)
	shadow = ContactShadow.attach(self, clampf(float(data["r"]) * 1.5 + 0.2, 0.5, 1.4))
	strafe = 1.0 if randf() < 0.5 else -1.0
	reset()


## 등급(발전소 수)에 따라 체력·공격력을 다시 계산하고 제자리로 돌려보낸다.
func reset() -> void:
	var g := Game.enemy_grade()
	max_hp = BASE_HP[role] * (1.0 + 0.28 * g)
	hp = max_hp
	dmg = BASE_DMG[role] + g / 4
	armor = int(data.get("armor", 0))
	body.modulate = Game.GRADE_COLORS[g]
	body_base = body.modulate
	body.scale = Vector3.ONE
	global_position = home + Vector3(0, _hover(), 0)
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	visible = true
	shape_node.set_deferred("disabled", false)
	_set_state(State.HIDDEN if data["move"] == "ambush" else State.IDLE)
	set_carrier(false)


func _hover() -> float:
	return float(data.get("hover", 0.0)) if data["move"] == "fly" else 0.0


func set_carrier(on: bool) -> void:
	carrier = on
	carry_light.visible = on
	_update_glow()


func _update_glow() -> void:
	if hit_flash > 0.0:
		glow.visible = true
		glow.modulate = Color(3.0, 3.0, 3.0, 0.9)
	elif state == State.WINDUP or state == State.DYING:
		glow.visible = true
		var k := clampf(state_t / maxf(_wind_time(), 0.01), 0.0, 1.0)
		glow.modulate = Color(2.6, 0.15, 0.1, 0.3 + 0.4 * k) if red_attack else Color(1.8, 1.8, 2.0, 0.12 + 0.25 * k)
	elif carrier:
		glow.visible = true
		glow.modulate = Color(2.2, 2.4, 2.6, 0.6)
	else:
		glow.visible = false


func _wind_time() -> float:
	if state == State.DYING:
		return 0.9
	var base := 0.55 + 0.1 * role
	match atk.get("kind", "melee"):
		"breath", "beam", "roll", "spin", "slam", "pulse":
			base = 0.85
		"dive":
			base = 0.7
		"blink":
			base = 0.45
		"shoot":
			base = 0.6
	if red_attack:
		base += 0.15
	return base * 1.15 * Game.windup_mult()   # 너프: 선딜 +15%


func _set_state(s: State) -> void:
	state = s
	state_t = 0.0
	stars.visible = s == State.STUN
	if s != State.STUN and executable:
		executable = false
		exec_label.visible = false
		if body != null:
			body.modulate = body_base
	if s != State.WINDUP:
		mark.visible = false
	if s != State.WINDUP and s != State.ATTACK and tele.visible and not tele.get("flashing"):
		tele.visible = false
	_update_glow()


# ---------------------------------------------------------------- 매 프레임

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	# 넓은 맵 성능: 멀리서 쉬고 있는 몹은 처리하지 않는다 (청크 잠재우기)
	if state == State.IDLE or state == State.HIDDEN:
		_sleep_t -= 1
		if _sleep_t <= 0:
			_sleep_t = 20
			var pl := get_tree().get_first_node_in_group("player") as Node3D
			_asleep = pl != null and pl.global_position.distance_to(global_position) > 42.0
			if rig != null:
				rig.set_process(not _asleep)
		if _asleep:
			return
	else:
		if _asleep and rig != null:
			rig.set_process(true)
		_asleep = false
	if calm and not summoned and state in [State.CHASE, State.WINDUP, State.ATTACK, State.RECOVER, State.STUN]:
		_set_state(State.RETURN)
	state_t += delta
	anim_t += delta
	if parry_chain_t > 0.0:
		parry_chain_t -= delta
		if parry_chain_t <= 0.0:
			parry_stacks = 0
	if executable:
		# 그로기: 몸이 천천히 맥동한다
		var pulse := 0.5 + 0.5 * sin(anim_t * 5.0)
		exec_label.scale = Vector3.ONE * (1.0 + 0.1 * pulse)
		if body != null:
			body.modulate = body_base * Color(1.0 + 0.5 * pulse, 1.0 + 0.55 * pulse, 1.0 + 0.8 * pulse)
	if hit_flash > 0.0:
		hit_flash -= delta
		if hit_flash <= 0.0:
			_update_glow()
	var flying: bool = data["move"] == "fly"
	if not flying and not is_on_floor():
		velocity.y -= GRAVITY * delta
	if global_position.y < -40.0:
		global_position = home
		velocity = Vector3.ZERO

	var player := get_tree().get_first_node_in_group("player") as Node3D
	var to_p := Vector3.ZERO
	var dist := 999.0
	var player_ok := false
	if player != null and player.get("state") != 6:
		to_p = player.global_position - global_position
		dist = Vector3(to_p.x, 0, to_p.z).length()
		player_ok = absf(player.global_position.y - home.y) < 2.8
	var flat_dir := Vector3(to_p.x, 0, to_p.z).normalized() if dist > 0.01 else facing
	var speed: float = data["speed"]
	var mv: String = data["move"]

	match state:
		State.HIDDEN:
			_halt(delta)
			if player_ok and dist < 3.6 and not calm:
				Audio.play_at("splash", global_position, -3.0)
				Fx.ring(get_parent(), global_position, Color(1, 1, 1, 0.6), 1.6, 0.3)
				_set_state(State.CHASE)
		State.IDLE:
			_halt(delta)
			if player_ok and dist < float(data.get("range", 8.0)) and not calm:
				_set_state(State.CHASE)
				if role == 2:
					Audio.play_at("roar", global_position, -10.0, 1.6)
		State.CHASE:
			if flat_dir != Vector3.ZERO:
				facing = flat_dir
			if not player_ok or dist > 12.0 or Vector2(global_position.x - home.x, global_position.z - home.z).length() > 12.0:
				_set_state(State.RETURN)
			else:
				var choice := _pick_attack(dist)
				if not choice.is_empty():
					_begin_windup(choice, flat_dir, player.global_position)
				else:
					_approach(flat_dir, dist, speed, delta)
		State.WINDUP:
			_halt(delta)
			_windup_tick(player, flat_dir)
		State.ATTACK:
			_attack_tick(player, dist, flat_dir, delta)
		State.RECOVER:
			_halt(delta)
			if state_t >= 0.85:
				_set_state(State.CHASE)
		State.STUN:
			_halt(delta)
			stars.rotation.y = state_t * 6.0
			if state_t >= 1.6:
				_set_state(State.CHASE)
		State.RETURN:
			var to_home := home - global_position
			to_home.y = 0
			if to_home.length() < 0.5:
				_set_state(State.IDLE)
			else:
				facing = to_home.normalized()
				_move(facing, speed if speed > 0.0 else 2.0)
				if player_ok and dist < 5.0:
					_set_state(State.CHASE)
		State.DYING:
			_halt(delta)
			tele.call("set_progress", clampf(state_t / 0.9, 0.0, 1.0))
			_update_glow()
			if state_t >= 0.9:
				_explode()
				return

	if flying:
		var want := home.y + float(data.get("hover", 0.0)) + sin(anim_t * 2.0) * 0.15
		if state != State.ATTACK:
			velocity.y = (want - global_position.y) * 4.0
	move_and_slide()
	if data.get("trail", false) and Vector2(velocity.x, velocity.z).length() > 0.5:
		trail_t -= delta
		if trail_t <= 0.0:
			trail_t = 0.9
			_spawn_pool("burn", 0.8, 3.5, global_position)
	_animate(delta)


# ---------------------------------------------------------------- 움직임

func _approach(flat_dir: Vector3, dist: float, speed: float, delta: float) -> void:
	match data["move"]:
		"still", "ambush":
			_halt(delta)
		"hop":
			_halt(delta * 0.3)
			hop_t -= delta
			if hop_t <= 0.0 and is_on_floor():
				hop_t = 0.65
				if _ground_ahead(flat_dir):
					velocity.x = flat_dir.x * speed * 1.7
					velocity.z = flat_dir.z * speed * 1.7
					velocity.y = 4.5
					Audio.play_at("step", global_position, -6.0, 1.6)
		"side":
			var keep := float(data.get("keep", 2.4))
			var tangent := Vector3(-flat_dir.z, 0, flat_dir.x) * strafe
			var radial := flat_dir * clampf((dist - keep) * 0.8, -1.0, 1.0)
			var d := (tangent * 0.8 + radial).normalized()
			if not _ground_ahead(d):
				strafe = -strafe
			_move(d, speed)
		_:
			var keep := float(data.get("keep", 0.0))
			if keep > 0.0 and dist < keep - 0.5:
				_move(-flat_dir, speed * 0.7)
			else:
				_move(flat_dir, speed)


func _halt(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, 30 * delta)
	velocity.z = move_toward(velocity.z, 0, 30 * delta)


## 낭떠러지 앞에서는 멈춘다 (날거나 굴러가는 몹은 예외)
func _move(dir: Vector3, speed: float) -> void:
	if data["move"] != "fly" and dir != Vector3.ZERO and is_on_floor() and not _ground_ahead(dir):
		velocity.x = 0
		velocity.z = 0
		return
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed


func _ground_ahead(dir: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + dir * 0.8 + Vector3(0, 0.5, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -2.4 - _hover(), 0), 1)
	return not space.intersect_ray(q).is_empty()


# ---------------------------------------------------------------- 공격

## 거리에 맞는 공격을 고른다 (없으면 계속 다가간다)
func _pick_attack(dist: float) -> Dictionary:
	var options: Array = []
	var weights: Array = []
	for a in data["attacks"]:
		var ok := false
		match a["kind"]:
			"melee": ok = dist < float(a["reach"]) * 0.8
			"spin", "pulse": ok = dist < float(a["radius"]) * 0.8
			"slam": ok = dist < float(a["radius"]) * 0.9
			"breath": ok = dist < float(a["reach"]) * 0.85
			"shoot": ok = dist < 9.0 and dist > 2.0
			"beam": ok = dist < float(a["length"]) * 0.9
			"lunge", "roll": ok = dist < float(a["length"]) * 0.85 and dist > 1.5
			"dive": ok = dist < 6.0
			"blink": ok = dist < 7.0 and dist > 2.5
		if ok:
			options.append(a)
			weights.append(float(a.get("w", 1.0)))
	if options.is_empty():
		return {}
	var total := 0.0
	for w in weights:
		total += w
	var r := randf() * total
	for i in options.size():
		r -= weights[i]
		if r <= 0.0:
			return options[i]
	return options[0]


func _begin_windup(a: Dictionary, flat_dir: Vector3, player_pos: Vector3) -> void:
	atk = a
	# 패리 불가(빨간) 공격은 보스 전용: 잡몹은 언제나 패리 가능한 공격만 한다
	red_attack = false
	lunge_dir = flat_dir
	facing = flat_dir
	target = Vector3(player_pos.x, home.y, player_pos.z)
	var col := RED if red_attack else WHITE
	match a["kind"]:
		"melee", "blink":
			tele.call("sector", a["reach"], a["half"], 0.2)
			tele.call("aim", lunge_dir)
		"breath":
			tele.call("sector", a["reach"], a["half"], 0.15)
			tele.call("aim", lunge_dir)
		"spin", "pulse", "slam":
			tele.call("circle", a["radius"])
			tele.rotation = Vector3.ZERO
		"shoot":
			tele.call("rect", 0.5 + 0.3 * int(a.get("count", 1)), 7.0)
			tele.call("aim", lunge_dir)
		"beam", "lunge", "roll":
			tele.call("rect", a["width"], a["length"])
			tele.call("aim", lunge_dir)
		"dive":
			tele.call("circle", a["reach"])
	tele.top_level = a["kind"] == "dive"
	if a["kind"] == "dive":
		tele.global_position = target
	else:
		tele.position = Vector3.ZERO
		tele.top_level = false
	tele.call("show_at", col)
	if a["kind"] == "blink":
		_blink_behind()
	Audio.play_at("tele_red" if red_attack else "tele_white", global_position, -6.0 if red_attack else -10.0)
	_set_state(State.WINDUP)
	if red_attack:
		Game.show_hint("red", "빨간 표시는 패리할 수 없다 — %s로 굴러서 피하자" % Game.key_label("roll"))
	else:
		Game.show_hint("white", "흰 표시가 다 차는 순간 %s로 패리하면 적이 비틀거린다" % Game.key_label("parry"))


func _blink_behind() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	var pf: Vector3 = p.get("facing")
	var spot := p.global_position - pf * 2.0
	spot.y = global_position.y
	Fx.ring(get_parent(), global_position, Color(0.6, 1.0, 0.5, 0.8), 1.2, 0.25)
	global_position = spot
	Audio.play_at("blink", spot)
	lunge_dir = (p.global_position - spot)
	lunge_dir.y = 0
	lunge_dir = lunge_dir.normalized()
	facing = lunge_dir
	tele.call("aim", lunge_dir)


func _windup_tick(player: Node3D, flat_dir: Vector3) -> void:
	var wind := _wind_time()
	var k := clampf(state_t / wind, 0.0, 1.0)
	# 끝나기 0.3초 전까지는 방향을 주인공 쪽으로 맞춘다 (그 뒤로는 고정)
	if state_t < wind - 0.3 and player != null:
		match atk["kind"]:
			"shoot", "beam", "lunge", "roll", "breath":
				lunge_dir = flat_dir
				facing = flat_dir
				tele.call("aim", lunge_dir)
			"dive":
				target = Vector3(player.global_position.x, home.y, player.global_position.z)
				tele.global_position = target
	tele.call("set_progress", k)
	_update_glow()
	mark.visible = true
	if red_attack:
		# 회피 전용: 몸이 떨리고 웅크리며 붉은 !! 가 깜빡인다
		mark.text = "!!"
		mark.scale = Vector3.ONE * 1.15
		mark.modulate = Color(2.4, 0.2, 0.15, 1.0 if fmod(state_t, 0.16) < 0.1 else 0.55)
	else:
		# 패리 가능: 몸을 뒤로 젖히고 흰 ! 가 커지다 마지막 순간 반짝인다
		mark.text = "!"
		var ready := k > 0.78
		mark.modulate = Color(2.2, 2.2, 2.4, 1.0) if ready else Color(1.4, 1.4, 1.5, 0.5 + 0.4 * k)
		mark.scale = Vector3.ONE * (1.35 if ready else 0.8 + 0.3 * k)
	if state_t >= wind:
		mark.visible = false

		resolved = false
		dash_from = global_position
		tele.call("flash_out", 0.2)
		_on_release()
		_set_state(State.ATTACK)


## 공격이 나가는 순간 (탄 발사, 광선, 소리)
func _on_release() -> void:
	match atk["kind"]:
		"shoot":
			var n := int(atk.get("count", 1))
			var spread := float(atk.get("spread", 0.3))
			for i in n:
				var a := (float(i) - float(n - 1) * 0.5) * spread
				var s := Projectile.new()
				s.dir = lunge_dir.rotated(Vector3.UP, a)
				s.speed = float(atk.get("speed", 7.0))
				s.dmg = dmg
				s.red = red_attack
				s.shooter = self
				s.color = Color(1.0, 0.75, 0.4) if stage == 1 else Color(0.75, 0.9, 1.0)
				get_parent().add_child(s)
				s.global_position = global_position + Vector3(0, 0.9, 0) + lunge_dir * 0.5
			Audio.play_at("shot", global_position)
		"beam":
			Audio.play_at("beam_on", global_position)
			_flash_beam()
		"breath":
			Audio.play_at("fire", global_position)
		"spin":
			Audio.play_at("spin", global_position)
		"pulse":
			Audio.play_at("zap", global_position)
			Fx.ring(get_parent(), global_position, Color(0.5, 0.95, 1.0), float(atk["radius"]), 0.3)
		"slam":
			Audio.play_at("slam", global_position, -3.0)
			Fx.ring(get_parent(), global_position, Color(1, 1, 1), float(atk["radius"]), 0.3)
		"lunge", "roll", "dive":
			Audio.play_at("dash", global_position, -2.0)
		_:
			Audio.play_at("swing1", global_position, -4.0, 0.8)


func _flash_beam() -> void:
	if beam_mesh == null:
		beam_mesh = MeshInstance3D.new()
		var bm := BoxMesh.new()
		beam_mesh.mesh = bm
		beam_mesh.material_override = Art.glow_material(Color(1.0, 0.9, 0.5), 6.0)
		beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam_mesh)
	var length := float(atk["length"])
	(beam_mesh.mesh as BoxMesh).size = Vector3(0.35, 0.35, length)
	beam_mesh.position = Vector3(0, 1.1, 0) + lunge_dir * length * 0.5
	beam_mesh.rotation = Vector3(0, atan2(lunge_dir.x, lunge_dir.z), 0)
	beam_mesh.visible = true
	get_tree().create_timer(0.25).timeout.connect(func(): if is_instance_valid(beam_mesh): beam_mesh.visible = false)


func _attack_tick(player: Node3D, dist: float, flat_dir: Vector3, delta: float) -> void:
	var kind: String = atk["kind"]
	var dur := 0.25
	match kind:
		"melee", "blink":
			_move(lunge_dir, float(data["speed"]) * 2.0 + 2.0)
			if not resolved and state_t >= 0.04:
				resolved = true
				if _in_sector(player, dist, flat_dir, float(atk["reach"]), float(atk["half"])):
					if _hit_player(player):
						return
		"breath":
			dur = 0.8
			_halt(delta)
			if not resolved and _in_sector(player, dist, flat_dir, float(atk["reach"]), float(atk["half"])):
				resolved = true
				_hit_player(player)
			if int(state_t * 20) % 3 == 0:
				Fx.sparks(get_parent(), global_position + Vector3(0, 0.9, 0) + lunge_dir * 0.6, lunge_dir, Color(1.0, 0.6, 0.2), 4)
		"spin", "pulse", "slam":
			_halt(delta)
			if not resolved:
				resolved = true
				if player != null and dist < float(atk["radius"]):
					_hit_player(player)
				if kind == "slam":
					Game.shake(0.15)
					if data.has("pool"):
						_spawn_pool(String(data["pool"]), float(atk["radius"]) * 0.8, 5.0, global_position)
			if kind == "spin":
				body.rotation.y = state_t * 20.0
		"shoot", "beam":
			_halt(delta)
			if kind == "beam" and not resolved:
				resolved = true
				if player != null and _in_lane(player.global_position, float(atk["width"]), float(atk["length"])):
					_hit_player(player)
		"lunge", "roll":
			var length := float(atk["length"])
			dur = 0.38
			var spd := length / dur
			if is_on_floor() or data["move"] == "fly":
				velocity.x = lunge_dir.x * spd
				velocity.z = lunge_dir.z * spd
			if not resolved and player != null and dist < float(atk["width"]) * 0.5 + 0.5:
				resolved = true
				_hit_player(player)
		"dive":
			dur = 0.4
			var k := clampf(state_t / 0.35, 0.0, 1.0)
			var p := dash_from.lerp(target + Vector3(0, 0.2, 0), k)
			global_position = p
			velocity = Vector3.ZERO
			if k >= 1.0 and not resolved:
				resolved = true
				if player != null and Vector2(player.global_position.x - target.x, player.global_position.z - target.z).length() < float(atk["reach"]):
					_hit_player(player)
	if state_t >= dur and state == State.ATTACK:
		body.rotation.y = 0.0
		_set_state(State.RECOVER)


func _in_sector(player: Node3D, dist: float, flat_dir: Vector3, reach: float, half: float) -> bool:
	if player == null:
		return false
	if absf(player.global_position.y - global_position.y) > 2.0:
		return false
	return dist < reach and (dist < 0.5 or flat_dir.dot(lunge_dir) > cos(half))


func _in_lane(pos: Vector3, width: float, length: float) -> bool:
	var to := pos - global_position
	to.y = 0
	var along := to.dot(lunge_dir)
	var side := (to - lunge_dir * along).length()
	return along > -0.3 and along < length and side < width * 0.5 + 0.3


## true를 돌려주면 패리당해서 기절함
func _hit_player(player: Node3D) -> bool:
	if player == null:
		return false
	var r: String = player.call("receive_attack", self, dmg, red_attack)
	if r == "parried":
		if parry_chain_t <= 0.0:
			parry_stacks = 0
		parry_stacks += 1
		parry_chain_t = PARRY_CHAIN
		if parry_stacks >= 2:
			_groggy()
		else:
			stun(1.6)
		return true
	if r == "hit":
		# 몹이 플레이어를 맞히면 연쇄가 끊긴다
		parry_stacks = 0
		parry_chain_t = 0.0
	return false


## 두 번째 패리: 그로기 (3초 기절 + 처형 가능)
func _groggy() -> void:
	parry_stacks = 0
	parry_chain_t = 0.0
	stun(3.0)
	executable = true
	exec_label.text = "처형 (%s)" % Game.key_label("attack")
	exec_label.visible = true
	Fx.ring(get_parent(), global_position, Color(0.85, 0.93, 1.0, 0.9), 1.8, 0.35)
	Fx.number(get_parent(), global_position + Vector3(0, float(data["h"]) + 0.5, 0), "그로기!", Color(0.85, 0.93, 1.0), 60)
	Game.show_hint("exec", "패리를 두 번 성공시키면 처형할 수 있다")


## 처형: 갑옷·등껍질을 무시하고 즉사한다. 폭발 몹도 터지지 않는다. 광자는 두 배.
func execute() -> void:
	if not is_alive():
		return
	executable = false
	exec_label.visible = false
	if body != null:
		body.modulate = body_base
	hp = 0.0
	drop_mult = 2
	Fx.number(get_parent(), global_position + Vector3(0, float(data["h"]) + 0.3, 0), "처형", Color(0.9, 0.95, 1.0), 60)
	_finish_death()


func _spawn_pool(kind: String, radius: float, duration: float, at: Vector3) -> void:
	var pl := Pool.new()
	pl.kind = kind
	pl.radius = radius
	pl.duration = duration
	get_parent().add_child(pl)
	pl.global_position = Vector3(at.x, home.y, at.z)


func stun(t: float) -> void:
	_set_state(State.STUN)
	state_t = 1.6 - t
	Audio.play_at("parry", global_position, -6.0, 0.8)


# ---------------------------------------------------------------- 맞기·죽기

func take_hit(amount: float, from_dir: Vector3) -> void:
	if state == State.DEAD or state == State.DYING:
		return
	if state == State.HIDDEN:
		_set_state(State.CHASE)
	var top := global_position + Vector3(0, float(data["h"]) + 0.3, 0)
	# 등껍질: 정면 공격은 막는다 (공격 직후·기절 중에는 예외)
	if data.get("shell", false) and state != State.RECOVER and state != State.STUN and from_dir != Vector3.ZERO:
		if facing.dot(-from_dir) > 0.4:
			Fx.number(get_parent(), top, "막힘", Color(0.8, 0.85, 0.9), 40)
			Audio.play_at("parry", global_position, -8.0, 1.4)
			Fx.sparks(get_parent(), global_position + Vector3(0, 0.6, 0), -from_dir, Color(1, 1, 1), 6)
			Game.show_hint("shell", "등껍질은 정면 공격을 막는다 — 공격 직후나 옆·뒤를 노리자")
			return
	# 갑옷: 처음 몇 번은 금만 간다
	if armor > 0:
		armor -= 1
		Fx.number(get_parent(), top, "쩍!", Color(0.8, 0.95, 1.0), 44)
		Audio.play_at("mirror", global_position, -4.0, 0.7)
		hit_flash = 0.1
		hit_squash = 0.1
		_update_glow()
		return
	var stunned := state == State.STUN
	if stunned:
		amount *= 2.0
	hp -= amount
	hit_flash = 0.1
	hit_squash = 0.12
	if rig != null:
		rig.hit_x = signf(from_dir.x)
	_update_glow()
	if data["move"] != "still" and data["move"] != "ambush":
		velocity += from_dir * (5.0 if role < 2 else 2.5)
	var shown := str(snappedf(amount, 0.1)).trim_suffix(".0")
	if stunned:
		Fx.number(get_parent(), top, shown + "!", Color(1.0, 0.9, 0.45), 64)
		Audio.play_at("crit", global_position, 0.0)
	else:
		Fx.number(get_parent(), top, shown, Color(1, 1, 1), 52)
		Audio.play_at("hit", global_position, -2.0)
	Fx.sparks(get_parent(), global_position + Vector3(0, 0.6, 0), from_dir + Vector3(0, 0.4, 0), Game.weapon_color(), 10)
	if hp <= 0.0:
		_die()
	elif state == State.IDLE or state == State.RETURN:
		_set_state(State.CHASE)


func _die() -> void:
	if data.get("explode", false):
		# 붕괴진드기: 잠시 뒤 터진다 (빨간 원)
		_set_state(State.DYING)
		tele.top_level = false
		tele.position = Vector3.ZERO
		tele.call("circle", 2.1)
		tele.call("show_at", WHITE)
		Audio.play_at("tele_white", global_position, -4.0)
		Game.show_hint("explode", "붕괴진드기는 쓰러지면 터진다 — 물러나거나 패리하자")
		return
	_finish_death()


func _explode() -> void:
	tele.call("flash_out", 0.25)
	Audio.play_at("explode", global_position)
	Fx.ring(get_parent(), global_position, Color(0.6, 1.0, 0.5), 2.4, 0.35)
	Fx.sparks(get_parent(), global_position + Vector3(0, 0.5, 0), Vector3.UP, Color(0.6, 1.0, 0.5), 24)
	Game.shake(0.25)
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p != null and p.global_position.distance_to(global_position) < 2.1:
		p.call("receive_attack", self, dmg + 1, false)
	_finish_death()


func _finish_death() -> void:
	_set_state(State.DEAD)
	Game.kills += 1
	Fx.sparks(get_parent(), global_position + Vector3(0, 0.6, 0), Vector3.UP, Game.GRADE_COLORS[Game.enemy_grade()].lightened(0.3), 22)
	Fx.ring(get_parent(), global_position, Color(1, 1, 1, 0.7), 1.4, 0.3)
	Audio.play_at("enemy_die", global_position)
	Fx.corpse(get_parent(), body, Game.GRADE_COLORS[Game.enemy_grade()], -1.0 if facing.x > 0.0 else 1.0)
	visible = false
	shape_node.set_deferred("disabled", true)
	tele.visible = false
	# 작은 광자 떨굼 (저장되지 않음)
	var drop: int = (bounty if bounty > 0 else [1, 2, 3][role]) * drop_mult
	for i in drop:
		var pk := Pickup.new()
		pk.setup(Pickup.Kind.PHOTON, 1)
		pk.temporary = true
		get_parent().add_child(pk)
		pk.global_position = Vector3(home.x, home.y, home.z) + (global_position - home) * Vector3(1, 0, 1) + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
	if carrier:
		set_carrier(false)
		Game.recover_pending()


func is_alive() -> bool:
	return state != State.DEAD and state != State.DYING


# ---------------------------------------------------------------- 애니메이션

func _animate(delta: float) -> void:
	var d: Array = Art.dir_of(facing)
	var dname: String = d[0]
	var key := "%s_idle_%d" % [dname, int(anim_t * 2.5) % 2]
	var sx := 1.0
	var sy := 1.0
	var jitter := 0.0
	var moving: bool = Vector2(velocity.x, velocity.z).length() > 0.4 or data["move"] == "fly"
	match state:
		State.HIDDEN:
			key = "%s_extra_0" % dname
		State.CHASE, State.RETURN:
			if moving:
				key = "%s_move_%d" % [dname, int(anim_t * 8.0) % 2]
		State.WINDUP, State.DYING:
			key = "%s_windup_0" % dname
			if state == State.DYING:
				key = "%s_extra_0" % dname
			var k := clampf(state_t / maxf(_wind_time(), 0.01), 0.0, 1.0)
			if red_attack:
				# 회피 전용: 크게 떨며 납작 웅크린다
				jitter = sin(state_t * 70.0) * 0.05 * (0.4 + k)
				sx = 1.0 + 0.14 * k
				sy = 1.0 - 0.16 * k
			else:
				# 패리 가능: 떨림 없이 위로 젖힌다
				sx = 1.0 - 0.06 * k
				sy = 1.0 + 0.1 * k
		State.ATTACK:
			key = "%s_attack_0" % dname
			if atk.get("kind", "") == "roll":
				key = "%s_extra_0" % dname
			sx = 0.9
			sy = 1.1
		State.STUN:
			key = "%s_hurt_0" % dname
			jitter = sin(state_t * 18.0) * 0.06
		State.RECOVER:
			key = "%s_idle_0" % dname
			sy = 0.95
	if state == State.IDLE or state == State.RECOVER or state == State.HIDDEN:
		# 미세 호흡
		sy += sin(anim_t * 2.6 + float(get_instance_id() % 7)) * 0.018
		sx -= sin(anim_t * 2.6 + float(get_instance_id() % 7)) * 0.01
	if hit_squash > 0.0:
		hit_squash = maxf(hit_squash - delta, 0.0)
		key = "%s_hurt_0" % dname
		sx += hit_squash * 1.2
		sy -= hit_squash * 1.2
	var fr: Dictionary = frames[key]
	for s in [body, detail, eyes, glow]:
		s.flip_h = d[1]
		s.scale = Vector3(sx, sy, 1)
		s.position.x = jitter
	body.texture = fr["base"]
	glow.texture = fr["base"]
	detail.texture = fr["fixed"]
	eyes.texture = fr["eyes"]
	_drive_rig(delta, moving)


## 절차적 모션: 종류별 리그(걷기·통통·부유·고정)를 만들고 상태를 넘긴다.
func _drive_rig(delta: float, moving: bool) -> void:
	if rig == null:
		var mv: String = data["move"]
		var motion := "walker"
		var ca := 0.36
		var cb := 0.76
		match mv:
			"hop", "ambush":
				motion = "blob"
				ca = 0.34
				cb = 0.70
			"fly":
				motion = "float"
				ca = 0.34
				cb = 0.68
			"still":
				motion = "still"
			"side":
				ca = 0.38
		rig = PartRig.attach(self, frames["down_idle_0"], body, detail, eyes, glow, motion, ca, cb, mv == "walk" or mv == "side")
		if Game.settings.get("quality", "high") == "low":
			rig.intensity = 0.6
	var spd_max: float = maxf(float(data["speed"]), 0.5)
	var vflat := Vector2(velocity.x, velocity.z).length()
	rig.speed = clampf(vflat / spd_max, 0.0, 1.0)
	rig.dirx = clampf(facing.x, -1.0, 1.0)
	var st := "move" if rig.speed > 0.08 else "idle"
	var kk := 0.0
	match state:
		State.WINDUP, State.DYING:
			st = "windup"
			kk = clampf(state_t / maxf(_wind_time(), 0.01), 0.0, 1.0)
			rig.red = red_attack
		State.ATTACK:
			st = "strike"
			kk = clampf(state_t / 0.28, 0.0, 1.0)
		State.RECOVER:
			st = "recover"
			kk = clampf(state_t / 0.5, 0.0, 1.0)
		State.STUN:
			st = "stun"
	if state != State.WINDUP and state != State.DYING:
		rig.red = false
	if hit_squash > 0.0:
		st = "hurt"
		kk = 1.0 - hit_squash / 0.12
	rig.state = st
	rig.k = kk
	if shadow != null:
		shadow.extra_h = rig.bob_y
	# 발밑 먼지 (가까이서 뛰어다닐 때만)
	if rig.speed > 0.45 and data["move"] != "fly" and is_on_floor():
		dust_t -= delta
		if dust_t <= 0.0:
			dust_t = 0.24
			var pl := get_tree().get_first_node_in_group("player") as Node3D
			if pl != null and pl.global_position.distance_to(global_position) < 22.0:
				Fx.dust(get_parent(), global_position + Vector3(0, 0.05, 0), 2, Color(0.7, 0.7, 0.75), 0.7)
