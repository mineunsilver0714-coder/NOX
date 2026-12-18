extends Node3D
## 발전소 보스: 빛을 흡수한 존재. 약점 수 = 3 + 지금까지 가동한 발전소 수 (최종 보스 11).
## 약점은 평소엔 높이 떠 있고, 보스가 비틀거릴 때(EXPOSED)만 내려와 공격할 수 있다.
## 비틀거리게 하는 법: 흰 돌진을 패리 / 큰 공격 뒤의 빈틈 / 흰 탄을 패리로 되받아쳐 맞히기.
## 두 페이즈: 1페이즈에서 약점을 모두 터뜨리면 구가 검게 꺼진 채 빠르게 돌고 보스가 마지막 발악(2페이즈)을 한다.
## 2페이즈: 공격력 +1, 빈틈(비틀거림) 시간 절반, 선딜 25% 짧게, 더 빠르게, 연속기와 새 기술(연속 돌진·검은 구 폭발).

signal defeated

enum St { INTRO, IDLE, MOVE, EXPOSED, DEAD, RAGE }

const WeakPoint := preload("res://scripts/weak_point.gd")
const Projectile := preload("res://scripts/projectile.gd")
const Telegraph := preload("res://scripts/telegraph.gd")
const Pool := preload("res://scripts/gimmicks/pool.gd")
const Enemy := preload("res://scripts/enemy.gd")
const WHITE := Color(0.92, 0.96, 1.0)
const RED := Color(1.0, 0.16, 0.1)
const LOCK := 0.3

## 보스별 설정: 그림, 크기, 공중 높이, 기술과 비중
const CONFIG := {
	"hydro": {"art": "hydro", "px": 0.1, "hover": 0.0, "speed": 2.4, "moves": {"charge": 1.0, "slam": 1.0, "wave": 0.8}},
	"thermal": {"art": "thermal", "px": 0.1, "hover": 0.0, "speed": 2.2, "moves": {"breath": 1.0, "slam": 0.8, "puddles": 0.8, "charge": 0.7}},
	"wind": {"art": "wind", "px": 0.1, "hover": 1.4, "speed": 3.0, "moves": {"gust": 1.0, "dive": 1.0, "orbit": 0.8, "charge": 0.6}},
	"solar": {"art": "solar", "px": 0.1, "hover": 0.0, "speed": 2.0, "moves": {"beam": 1.0, "shots": 1.3, "charge": 0.6, "summon": 0.4}},
	"nuclear": {"art": "nuclear", "px": 0.1, "hover": 1.0, "speed": 1.6, "moves": {"pulses": 1.0, "shots": 0.9, "summon": 0.5}},
	"geo": {"art": "geo", "px": 0.1, "hover": 0.0, "speed": 1.8, "moves": {"roll": 1.0, "rain": 1.0, "slam": 0.6, "puddles": 0.5}},
	"tidal": {"art": "tidal", "px": 0.1, "hover": 0.0, "speed": 2.4, "moves": {"dive": 1.2, "wave": 1.0, "shots": 0.8}},
	"fusion": {"art": "twin_a", "px": 0.11, "hover": 1.2, "speed": 2.6, "moves": {"link": 1.0, "charge": 0.8, "shots": 0.8}},
	"final": {"art": "final", "px": 0.12, "hover": 0.0, "speed": 3.0,
		"moves": {"charge": 0.8, "slam": 0.8, "wave": 0.7, "beam": 0.7, "breath": 0.6, "dive": 0.6, "pulses": 0.6, "rain": 0.6, "shots": 0.8, "orbit": 0.5}},
}

var key := "hydro"
var name_text := ""
var stage := 0
var level := 0
var final_boss := false
var arena_center := Vector3.ZERO
var arena_radius := 7.0
var cfg: Dictionary
var st := St.INTRO
var st_t := 0.0
var expose_time := 2.4
var move := ""
var mv_t := 0.0
var phase := 0
var last_move := ""
var weak: Array[Node3D] = []
var orbit_t := 0.0
var dir := Vector3.FORWARD
var aim := Vector3.FORWARD
var spot := Vector3.ZERO
var from := Vector3.ZERO
var hit_done := false
var dmg := 1
var speed := 2.4
var hover := 0.0
var counter := 0
var sweep_from := 0.0
var ring_r := 0.0
var rings: Array = []         # 퍼져 나가는 고리들 [반지름, 이미 맞았는지, 표시 노드]
var blades: Array = []        # 회전하는 칼날 위험 지대
var spots: Array = []         # 낙석·웅덩이 자리

var frames: Dictionary
var body: Sprite3D
var rig: PartRig
var cur_red := false
var fx_t := 0.0
var eyes: Sprite3D
var glow: Sprite3D
var twin: Node3D
var twin_body: Sprite3D
var lane: Node3D
var zone: Node3D
var pool_t: Array[Node3D] = []
var beam_line: MeshInstance3D
var light: OmniLight3D
var phase2 := false
var intro_time := 3.2        # 등장 연출 (이동·공격 없음)
var _roared := false
var chain := 0               # 이어서 쓸 기술 횟수 (2페이즈 연속기)
var orb_count := 0


func setup(k: String, stg: int, lv: int, center: Vector3, radius: float) -> void:
	key = k
	stage = stg
	level = lv
	arena_center = center
	arena_radius = radius
	final_boss = k == "final"


func _ready() -> void:
	ContactShadow.attach(self, 2.0)
	add_to_group("boss")
	cfg = CONFIG[key]
	hover = float(cfg["hover"])
	speed = float(cfg["speed"])
	frames = BossArt.frames(cfg["art"])
	var px: float = cfg["px"]
	body = Art.sprite(frames["idle_0"], "base", px, false)
	body.modulate = Color(0.82, 0.82, 0.86)
	add_child(body)
	eyes = Art.sprite(frames["idle_0"], "eyes", px, false)
	eyes.modulate = Color(2.2, 2.2, 2.2)
	eyes.position.z = 0.01
	add_child(eyes)
	glow = Art.sprite(frames["idle_0"], "base", px, false)
	glow.transparent = true
	glow.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	glow.position.z = 0.02
	glow.visible = false
	add_child(glow)
	for s in [body, eyes, glow]:
		s.position.y = hover
	# 파츠 리그: 머리 / 몸통 / 하체가 따로 둥실거린다 (원본 스프라이트는 상태 앵커)
	rig = PartRig.attach(self, frames["idle_0"], body, null, eyes, glow, "float", 0.34, 0.70, false)
	light = OmniLight3D.new()
	light.position.y = 2.5
	light.omni_range = 11.0
	light.light_energy = 0.9
	light.light_color = WorldData.PLANTS[stage]["color"].lightened(0.4) if not final_boss else Color(0.75, 0.7, 1.0)
	add_child(light)
	if key == "fusion":
		twin = Node3D.new()
		add_child(twin)
		var f2 := BossArt.frames("twin_b")
		twin_body = Art.sprite(f2["idle_0"], "base", px, false)
		twin.add_child(twin_body)
		var te := Art.sprite(f2["idle_0"], "eyes", px, false)
		te.modulate = Color(2.2, 2.2, 2.2)
		te.position.z = 0.01
		twin.add_child(te)
		twin.top_level = true

	# 바닥 표시는 월드에 둔다 (보스가 움직여도 제자리)
	var world := get_parent()
	lane = Telegraph.new()
	zone = Telegraph.new()
	world.add_child.call_deferred(lane)
	world.add_child.call_deferred(zone)
	for i in 8:
		var t := Telegraph.new()
		world.add_child.call_deferred(t)
		pool_t.append(t)
	beam_line = MeshInstance3D.new()
	beam_line.mesh = BoxMesh.new()
	beam_line.material_override = Art.glow_material(Color(1.0, 0.45, 0.35), 5.0)
	beam_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam_line.top_level = true
	beam_line.visible = false
	add_child(beam_line)
	tree_exiting.connect(_cleanup)

	dmg = 3 if final_boss else 1 + level / 3
	var count := 11 if final_boss else 3 + level
	orb_count = count
	for i in count:
		var w := WeakPoint.new()
		w.hp = 2.0 * (1.0 + 0.3 * level) * (1.3 if final_boss else 1.0)
		add_child(w)
		w.popped.connect(_on_popped.bind(w))
		weak.append(w)
	global_position = arena_center
	_set_st(St.INTRO)


func _cleanup() -> void:
	for t in [lane, zone] + pool_t:
		if is_instance_valid(t):
			t.queue_free()
	for b in blades:
		if is_instance_valid(b[0]):
			b[0].queue_free()
	for r in rings:
		if is_instance_valid(r[2]):
			r[2].queue_free()


## 남은 약점: 1페이즈 = 아직 빛나는 구, 2페이즈 = 남은 검은 구 (막대가 한 번 다시 찬다)
func weak_left() -> int:
	if phase2:
		return weak.size()
	return weak.filter(func(w): return is_instance_valid(w) and not w.get("dark")).size()


func weak_total() -> int:
	return orb_count if orb_count > 0 else (11 if final_boss else 3 + level)


func _tempo() -> float:
	return (0.8 if final_boss else 1.0) * (0.75 if phase2 else 1.0) * Game.windup_mult()


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _hide_tele() -> void:
	for t in [lane, zone] + pool_t:
		if is_instance_valid(t) and t.is_inside_tree() and not t.get("flashing"):
			t.visible = false


func _set_st(s: St) -> void:
	st = s
	st_t = 0.0
	for w in weak:
		w.call("set_exposed", s == St.EXPOSED)
	if s != St.MOVE:
		glow.visible = false
	if s == St.EXPOSED:
		_hide_tele()
		Audio.play_at("parry", global_position, -4.0, 0.6)
		Game.show_hint("weak", "보스가 비틀거린다 — 내려온 약점을 %s로 터뜨리자" % Game.key_label("attack"))


func expose(t: float) -> void:
	expose_time = t * (0.5 if phase2 else 1.0)
	chain = 0
	move = ""
	beam_line.visible = false
	for b in blades:
		if is_instance_valid(b[0]):
			b[0].queue_free()
	blades.clear()
	_set_st(St.EXPOSED)


## 되받아친 탄에 맞으면 비틀거린다
func hit_by_reflect(pos: Vector3) -> bool:
	if st == St.DEAD or st == St.EXPOSED or st == St.RAGE or st == St.INTRO:
		return false
	var c := global_position + Vector3(0, hover + 1.2, 0)
	if Vector2(pos.x - c.x, pos.z - c.z).length() < 1.8 and absf(pos.y - c.y) < 3.0:
		Fx.ring(get_parent(), global_position, Color(1, 1, 1), 3.0, 0.3)
		Fx.number(get_parent(), c + Vector3(0, 1.5, 0), "되받아치기!", Game.weapon_color(), 52)
		Fx.hitstop(get_tree(), 0.1)
		expose(2.6)
		return true
	return false


# ---------------------------------------------------------------- 매 프레임

func _process(delta: float) -> void:
	if st == St.DEAD:
		return
	st_t += delta
	orbit_t += delta * (0.6 if st == St.EXPOSED else 1.4) * ((1.6 if st == St.EXPOSED else 4.0) if phase2 else 1.0)
	_place_weak_points()
	_update_rings(delta)
	_update_blades(delta)
	var p := _player()
	if p == null:
		return
	var to := p.global_position - global_position
	to.y = 0
	var dist := to.length()
	dir = to.normalized() if dist > 0.01 else Vector3.FORWARD
	var sx := 1.0
	var sy := 1.0
	var jitter := 0.0
	var pose := "idle_%d" % (int(st_t * 2.0) % 2)
	match st:
		St.INTRO:
			# 등장: 땅에서 솟아오르고, 웅크렸다가 포효한다
			sy = 0.4 + 0.6 * clampf(st_t / 1.0, 0.0, 1.0)
			pose = "windup"
			if st_t > 1.2 and not _roared:
				_roared = true
				_roar(1.0)
			if _roared:
				sx = 1.15
				sy = 0.92 + sin(st_t * 30.0) * 0.04
				jitter = sin(st_t * 40.0) * 0.06
			if st_t > intro_time:
				_set_st(St.IDLE)
		St.RAGE:
			# 마지막 발악: 검은 구가 빠르게 돌고, 부풀며 떤다 (무적)
			pose = "windup"
			var k := clampf(st_t / 2.4, 0.0, 1.0)
			sx = 1.0 + 0.25 * k
			sy = 1.0 + 0.18 * k + sin(st_t * 34.0) * 0.05
			jitter = sin(st_t * 50.0) * 0.1 * k
			if st_t > 2.6:
				_set_st(St.IDLE)
		St.IDLE:
			if dist > 3.5:
				_step(dir * speed * delta)
			sy = 1.0 + sin(st_t * 6.0) * 0.03
			if st_t > 1.4 * _tempo() * (0.65 if phase2 else 1.0):
				_choose_move(dist)
		St.EXPOSED:
			pose = "exposed"
			sx = 1.1
			sy = 0.85
			jitter = sin(st_t * 14.0) * 0.05
			if st_t > expose_time:
				_set_st(St.IDLE)
		St.MOVE:
			mv_t += delta
			var r: Array = _tick_move(p, dist, delta)
			pose = r[0]
			sx = r[1]
			sy = r[2]
			jitter = r[3]
	if st != St.MOVE or move != "slam":
		global_position.y = arena_center.y
	var fr: Dictionary = frames.get(pose, frames["idle_0"])
	body.texture = fr["base"]
	glow.texture = fr["base"]
	eyes.texture = fr["eyes"]
	var face := aim if (st == St.MOVE and move in ["charge", "roll", "breath"]) else dir
	var breath := sin(Time.get_ticks_msec() * 0.0024) * 0.014
	sy += breath
	sx -= breath * 0.5
	for s in [body, eyes, glow]:
		s.flip_h = face.x < 0
		s.scale = Vector3(sx, sy, 1)
		s.position.x = jitter
	_drive_rig(delta, pose, sx, face)
	if twin != null:
		if move != "link":
			var a := orbit_t * 0.8
			twin.global_position = global_position + Vector3(cos(a) * 2.2, hover, sin(a) * 2.2)


## 절차적 모션: 상태를 리그에 넘긴다. 패리 불가(빨강) 전조에는 부풀고 떨며 바닥에 충격파가 퍼진다.
func _drive_rig(delta: float, pose: String, sx: float, face: Vector3) -> void:
	if rig == null:
		return
	rig.dirx = clampf(face.x, -1.0, 1.0)
	rig.speed = 0.0
	rig.state = "idle"
	rig.k = 0.0
	rig.red = false
	match st:
		St.INTRO:
			rig.state = "windup"
			rig.k = 0.4 if not _roared else 1.0
			rig.red = _roared
		St.RAGE:
			rig.state = "windup"
			rig.k = 1.0
			rig.red = true
		St.EXPOSED:
			rig.state = "stun"
		St.MOVE:
			if pose == "windup":
				rig.state = "windup"
				rig.k = clampf((sx - 1.0) * 8.0, 0.0, 1.0) if sx > 1.0 else clampf(mv_t / 1.0, 0.0, 1.0)
				rig.red = cur_red
			elif pose == "attack":
				rig.state = "strike"
				rig.k = clampf(fmod(mv_t, 0.4) / 0.4, 0.0, 1.0)
	if rig.red:
		fx_t -= delta
		if fx_t <= 0.0:
			fx_t = 0.32
			var ground := Vector3(global_position.x, arena_center.y + 0.05, global_position.z)
			Fx.ring(get_parent(), ground, Color(1.0, 0.16, 0.1, 0.8), 3.0 + 2.0 * rig.k, 0.35)
			Fx.dust(get_parent(), ground, 8, Color(0.85, 0.5, 0.45), 2.0)
	else:
		fx_t = 0.0


func _choose_move(dist: float) -> void:
	var moves: Dictionary = cfg["moves"]
	var keys: Array = []
	var ws: Array = []
	if phase2:
		moves = moves.duplicate()
		moves["frenzy"] = 0.9
		moves["orb_burst"] = 0.9
	for m in moves:
		if m == last_move and moves.size() > 1:
			continue
		if m == "summon" and get_tree().get_nodes_in_group("enemies").filter(func(e): return e.get("summoned") == true and e.call("is_alive")).size() >= 2:
			continue
		var w := float(moves[m])
		if m in ["shots", "beam", "gust"] and dist > 6.0:
			w *= 1.6
		if m in ["slam", "breath", "charge"] and dist < 4.0:
			w *= 1.4
		keys.append(m)
		ws.append(w)
	var total := 0.0
	for w in ws:
		total += w
	var r := randf() * total
	var pick: String = keys[0]
	for i in keys.size():
		r -= ws[i]
		if r <= 0.0:
			pick = keys[i]
			break
	_start_move(pick)


func _start_move(m: String) -> void:
	if m == "frenzy":
		# 연속 돌진: 흰 돌진 세 번 (어느 것이든 패리하면 비틀거린다)
		chain = 2
		m = "charge"
	move = m
	last_move = m
	mv_t = 0.0
	phase = 0
	hit_done = false
	counter = 0
	spots.clear()
	_set_st(St.MOVE)
	glow.visible = true
	var red := m in ["slam", "wave", "beam", "breath", "dive", "pulses", "rain", "roll", "link", "puddles", "orbit", "orb_burst"]
	cur_red = red
	glow.modulate = Color(2.6, 0.15, 0.1, 0.5) if red else Color(1.8, 1.8, 2.0, 0.25)
	Audio.play_at("tele_red" if red else "tele_white", global_position, -4.0)
	match m:
		"charge":
			lane.call("rect", 3.2, 13.0 * 0.55 + 1.0)
			lane.call("show_at", WHITE)
		"slam", "dive":
			zone.call("circle", 3.0 if m == "slam" else 2.6)
			zone.call("show_at", RED)
		"shots", "beam", "roll":
			lane.call("rect", 0.9 if m != "roll" else 3.0, 12.0)
			lane.call("show_at", WHITE if m == "shots" else RED)
		"breath":
			zone.call("sector", 5.5, 0.55, 0.15)
			zone.call("show_at", RED)
		"wave", "pulses":
			zone.call("circle", 2.0)
			zone.call("show_at", RED)
		"rain", "puddles":
			var n := 5 if m == "rain" else 4
			for i in n:
				var t: Node3D = pool_t[i]
				t.call("circle", 1.4 if m == "rain" else 1.6)
				t.call("show_at", RED)
		"gust":
			Audio.play_at("gust", global_position, 2.0)
		"link":
			Audio.play_at("beam", global_position)
		"summon":
			Audio.play_at("roar", global_position, -2.0, 1.3)
		"orb_burst":
			zone.call("circle", 3.4)
			zone.call("show_at", RED)
			Audio.play_at("roar", global_position, -4.0, 0.7)
		"orbit":
			Audio.play_at("spin", global_position)


## 기술 진행. 돌려주는 값: [자세, 가로 배율, 세로 배율, 떨림]
func _tick_move(p: Node3D, dist: float, delta: float) -> Array:
	var t := _tempo()
	var pose := "windup"
	var sx := 1.0
	var sy := 1.0
	var jit := 0.0
	match move:
		"charge":
			var wind := 0.9 * t
			if mv_t < wind:
				if mv_t < wind - LOCK:
					aim = dir
				var k := mv_t / wind
				sx = 1.0 + 0.12 * k
				sy = 1.0 - 0.12 * k
				jit = sin(mv_t * 60.0) * 0.04 * k
				lane.global_position = global_position
				lane.call("aim", aim)
				lane.call("set_progress", k)
			else:
				if phase == 0:
					phase = 1
					lane.call("flash_out", 0.25)
					Audio.play_at("dash", global_position, 2.0)
				pose = "attack"
				sx = 1.2
				sy = 0.88
				_step(aim * 13.0 * delta)
				if not hit_done and dist < 2.0:
					hit_done = true
					var r: String = p.call("receive_attack", self, dmg, false)
					if r == "parried":
						expose(2.6)
						return [pose, sx, sy, jit]
				if mv_t > wind + 0.55:
					_end_move()
		"slam":
			var wind := 1.1 * t
			if mv_t < wind:
				if mv_t < wind - LOCK:
					spot = _clamp_arena(p.global_position)
				var k := mv_t / wind
				sx = 1.0 + 0.15 * k
				sy = 1.0 - 0.15 * k
				jit = sin(mv_t * 60.0) * 0.05 * k
				zone.global_position = spot
				zone.call("set_progress", k * 0.8)
				from = global_position
			else:
				var k := clampf((mv_t - wind) / 0.6, 0.0, 1.0)
				var pos := from.lerp(spot, k)
				pos.y = arena_center.y + sin(k * PI) * 3.5
				global_position = pos
				zone.call("set_progress", 0.8 + 0.2 * k)
				pose = "attack"
				sx = 0.85
				sy = 1.2
				if k >= 1.0 and not hit_done:
					hit_done = true
					zone.call("flash_out", 0.3)
					_impact(spot, 3.0, dmg + 1)
					expose(2.4)
		"shots":
			var wind := 0.8 * t
			var n := 5 if (final_boss or level >= 4) else 3
			if key == "nuclear":
				n = 8
			if mv_t < wind:
				if mv_t < wind - LOCK:
					aim = dir
				lane.global_position = global_position
				lane.call("aim", aim)
				lane.call("set_progress", mv_t / wind)
				sy = 1.0 + 0.1 * mv_t / wind
			elif phase == 0:
				phase = 1
				lane.call("flash_out", 0.2)
				for i in n:
					var a := (float(i) - float(n - 1) * 0.5) * (0.28 if key != "nuclear" else TAU / n)
					_shoot(aim.rotated(Vector3.UP, a), false)
				Audio.play_at("shot", global_position, 2.0)
				pose = "attack"
			elif mv_t > wind + 0.5:
				if key == "solar" or key == "nuclear":
					Game.show_hint("reflect_boss", "흰 탄을 패리로 되받아쳐 보스에게 맞히면 비틀거린다")
				_end_move()
			else:
				pose = "attack"
		"wave", "pulses":
			var wind := 0.9 * t
			var count := 1 if move == "wave" else 3
			if mv_t < wind:
				zone.global_position = global_position
				zone.call("set_progress", mv_t / wind)
				sx = 1.0 + 0.1 * mv_t / wind
				sy = 1.0 - 0.1 * mv_t / wind
			else:
				pose = "attack"
				var since := mv_t - wind
				if counter < count and since >= counter * 0.75:
					counter += 1
					zone.call("flash_out", 0.2)
					_spawn_ring()
					Audio.play_at("wave" if move == "wave" else "zap", global_position, 2.0)
					Game.shake(0.12)
				if since > count * 0.75 + 0.8:
					if move == "pulses":
						Fx.number(get_parent(), global_position + Vector3(0, 4, 0), "과열!", Color(1, 0.9, 0.5), 56)
						expose(2.6)
					else:
						_end_move()
		"beam":
			var wind := 1.0 * t
			if mv_t < wind:
				if mv_t < wind - LOCK:
					aim = dir
					sweep_from = atan2(aim.x, aim.z)
				lane.global_position = global_position
				lane.call("aim", aim)
				lane.call("set_progress", mv_t / wind)
			else:
				pose = "attack"
				if phase == 0:
					phase = 1
					lane.visible = false
					Audio.play_at("beam", global_position, 3.0)
				var k := clampf((mv_t - wind) / 2.2, 0.0, 1.0)
				var ang := sweep_from + sin(k * PI) * 1.6 * (1.0 if counter == 0 else -1.0)
				var d := Vector3(sin(ang), 0, cos(ang))
				_show_beam(global_position + Vector3(0, 1.0, 0), d, 13.0)
				if not hit_done and _in_lane(p.global_position, global_position, d, 1.0, 13.0):
					hit_done = true
					p.call("receive_attack", self, dmg, true)
				if k >= 1.0:
					beam_line.visible = false
					_end_move()
		"breath":
			var wind := 0.9 * t
			if mv_t < wind:
				if mv_t < wind - LOCK:
					aim = dir
				zone.global_position = global_position
				zone.call("aim", aim)
				zone.call("set_progress", mv_t / wind)
				sx = 1.0 + 0.1 * mv_t / wind
			else:
				pose = "attack"
				if phase == 0:
					phase = 1
					zone.call("flash_out", 0.8)
					Audio.play_at("fire", global_position, 3.0)
				if int(mv_t * 20) % 2 == 0:
					Fx.sparks(get_parent(), global_position + Vector3(0, 1.5, 0) + aim, aim + Vector3(0, -0.2, 0), Color(1.0, 0.55, 0.15), 6)
				if not hit_done and dist < 5.5 and aim.dot(dir) > cos(0.55):
					hit_done = true
					p.call("receive_attack", self, dmg, true)
				if mv_t > wind + 1.1:
					_end_move()
		"puddles", "rain":
			var wind := (0.9 if move == "rain" else 0.8) * t
			var n := 5 if move == "rain" else 4
			if phase == 0:
				phase = 1
				for i in n:
					var s := _clamp_arena(p.global_position) if i < 2 else _clamp_arena(arena_center + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(1.5, arena_radius))
					if i == 1:
						s = _clamp_arena(p.global_position + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5)))
					spots.append(s)
					pool_t[i].global_position = s
			for i in n:
				pool_t[i].call("set_progress", clampf(mv_t / wind, 0.0, 1.0))
			if mv_t >= wind and phase == 1:
				phase = 2
				pose = "attack"
				for i in n:
					pool_t[i].call("flash_out", 0.25)
					_impact(spots[i], 1.4, dmg, false)
					if move == "puddles":
						var pl := Pool.new()
						pl.kind = "burn"
						pl.radius = 1.3
						pl.duration = 6.0
						get_parent().add_child(pl)
						pl.global_position = spots[i]
				Audio.play_at("rock" if move == "rain" else "fire", global_position, 2.0)
			if mv_t > wind + 0.6:
				_end_move()
		"dive":
			var down := 0.5
			var track := 1.4 * t
			if mv_t < down:
				sy = 1.0 - mv_t / down
				pose = "windup"
			elif mv_t < down + track:
				sy = 0.0
				if mv_t < down + track - 0.35:
					spot = _clamp_arena(p.global_position)
				zone.global_position = spot
				zone.call("set_progress", (mv_t - down) / track)
				global_position = Vector3(spot.x, arena_center.y, spot.z)
			else:
				pose = "attack"
				sy = clampf((mv_t - down - track) / 0.2, 0.0, 1.0) * 1.2
				if not hit_done:
					hit_done = true
					zone.call("flash_out", 0.3)
					Audio.play_at("splash" if key == "tidal" else "dash", spot, 3.0)
					_impact(spot, 2.6, dmg + 1)
				if mv_t > down + track + 0.4:
					expose(2.0)
		"orbit":
			pose = "idle_0"
			if phase == 0:
				phase = 1
				for i in 3:
					var b := Telegraph.new()
					get_parent().add_child(b)
					b.call("circle", 0.7)
					b.call("show_at", RED)
					b.call("set_progress", 1.0)
					blades.append([b, TAU * i / 3.0])
			if dist > 2.5:
				_step(dir * speed * 0.6 * delta)
			if mv_t > 5.5:
				for b in blades:
					if is_instance_valid(b[0]):
						b[0].queue_free()
				blades.clear()
				_end_move()
		"gust":
			pose = "attack" if int(mv_t * 4) % 2 == 0 else "windup"
			if dist < 14.0:
				p.call("add_push", dir * 5.0)
			if int(mv_t * 10) % 3 == 0:
				Fx.sparks(get_parent(), global_position + Vector3(0, 1.5, 0), dir, Color(0.9, 0.95, 1.0), 3)
			if mv_t > 0.6 and counter < 2 and mv_t > 0.8 + counter * 1.0:
				counter += 1
				for i in 3:
					_shoot(dir.rotated(Vector3.UP, (i - 1) * 0.3), false)
				Audio.play_at("shot", global_position)
			if mv_t > 3.0:
				_end_move()
		"roll":
			var wind := 1.0 * t
			if mv_t < wind:
				if mv_t < wind - LOCK:
					aim = dir
				lane.global_position = global_position
				lane.call("aim", aim)
				lane.call("set_progress", mv_t / wind)
				pose = "windup"
			else:
				if phase == 0:
					phase = 1
					lane.call("flash_out", 0.25)
					Audio.play_at("dash", global_position, 3.0)
				pose = "attack"
				sx = 1.1
				sy = 0.9
				var before := global_position
				_step(aim * 14.0 * delta)
				if not hit_done and dist < 2.0:
					hit_done = true
					p.call("receive_attack", self, dmg + 1, true)
				var stuck := global_position.distance_to(before) < 14.0 * delta * 0.3
				if stuck or mv_t > wind + 1.4:
					Game.shake(0.3)
					Audio.play_at("slam", global_position)
					Fx.number(get_parent(), global_position + Vector3(0, 3.5, 0), "쿵!", Color(1, 0.85, 0.5), 56)
					expose(2.4)
		"link":
			pose = "attack"
			var k := mv_t
			var ang := k * (0.9 / t)
			var r := 3.2
			global_position = arena_center + Vector3(cos(ang) * r, 0, sin(ang) * r)
			if twin != null:
				twin.global_position = arena_center + Vector3(-cos(ang) * r, hover, -sin(ang) * r)
			var a := global_position + Vector3(0, 0.9, 0)
			var b := arena_center + Vector3(-cos(ang) * r, 0.9, -sin(ang) * r)
			if mv_t < 0.9 * t:
				lane.global_position = Vector3(a.x, arena_center.y, a.z)
				lane.call("rect", 0.8, r * 2.0)
				lane.call("aim", (b - a).normalized())
				lane.call("set_progress", mv_t / (0.9 * t))
				if not lane.visible:
					lane.call("show_at", RED)
			else:
				lane.visible = false
				_show_beam(a, (b - a).normalized(), r * 2.0)
				if not hit_done and _in_lane(p.global_position, Vector3(a.x, arena_center.y, a.z), (b - a).normalized(), 0.9, r * 2.0):
					hit_done = true
					p.call("receive_attack", self, dmg, true)
				if int(mv_t * 2) != int((mv_t - delta) * 2):
					hit_done = false
			if mv_t > 4.5:
				beam_line.visible = false
				Fx.number(get_parent(), global_position + Vector3(0, 3.5, 0), "충돌!", Color(1, 0.85, 0.5), 56)
				expose(2.4)
		"summon":
			if mv_t > 0.6 and phase == 0:
				phase = 1
				var sp: String = Species.BY_STAGE[stage][0]
				for i in 2:
					var e := Enemy.new()
					var at := _clamp_arena(global_position + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5)))
					e.setup(sp, stage, at)
					e.set("summoned", true)
					get_parent().add_child(e)
					Fx.ring(get_parent(), at, Color(1, 1, 1), 1.5, 0.3)
			if mv_t > 1.2:
				_end_move()
		"orb_burst":
			# 검은 구 폭발 (2페이즈 신기술, 패리 불가): 모였다가 사방으로 두 번 터진다 → 굴러서 빠져나가기
			var wind := 1.1 * t
			zone.global_position = Vector3(global_position.x, arena_center.y, global_position.z)
			if mv_t < wind:
				var k := mv_t / wind
				zone.call("set_progress", k)
				sx = 1.0 + 0.22 * k
				sy = 1.0 + 0.15 * k
				jit = sin(mv_t * 60.0) * 0.06 * k
			else:
				pose = "attack"
				if phase == 0 or (phase == 1 and mv_t > wind + 0.55):
					phase += 1
					zone.call("flash_out", 0.2)
					Game.shake(0.35)
					Audio.play_at("slam", global_position, 0.0)
					var n := 12
					for i in n:
						var a := TAU * (float(i) + 0.5 * float(phase - 1)) / float(n)
						_shoot(Vector3(cos(a), 0, sin(a)), true)
				if mv_t > wind + 1.3:
					_end_move()
	return [pose, sx, sy, jit]


func _end_move() -> void:
	var was := move
	move = ""
	beam_line.visible = false
	# 2페이즈 연속기: 이어서 바로 다음 기술 (연속 돌진은 정해진 횟수, 그 밖엔 40%)
	if phase2 and st != St.DEAD:
		if chain > 0:
			chain -= 1
			_start_move(was)
			return
		if randf() < 0.4 and was != "summon":
			var p := _player()
			if p != null:
				_choose_move(Vector3(p.global_position - global_position).length())
				return
	_set_st(St.IDLE)
	st_t = 0.0


## 포효: 소리·화면 흔들림·충격파·이름 (등장과 2페이즈 진입)
func _roar(power: float) -> void:
	Audio.play_at("roar", global_position, 2.0, 0.8 if power > 1.0 else 1.0)
	Game.shake(0.5 * power)
	Game.rumble(0.6, 0.6, 0.5)
	var c: Color = (WorldData.PLANTS[stage]["color"] as Color).lightened(0.3) if not final_boss else Color(0.8, 0.75, 1.0)
	for i in 3:
		get_tree().create_timer(0.18 * i, false).timeout.connect(func():
			if is_instance_valid(self) and is_inside_tree():
				Fx.ring(get_parent(), Vector3(global_position.x, arena_center.y + 0.05, global_position.z), c, 6.0 + 4.0 * i, 0.6)
				Fx.dust(get_parent(), Vector3(global_position.x, arena_center.y, global_position.z), 12, Color(0.6, 0.6, 0.65), 4.0))


# ---------------------------------------------------------------- 공격 도구

func _impact(at: Vector3, radius: float, damage: int, big := true) -> void:
	if big:
		Fx.ring(get_parent(), at, Color(1, 1, 1), radius + 0.5, 0.35)
		Fx.sparks(get_parent(), at + Vector3(0, 0.3, 0), Vector3.UP, Color(0.9, 0.9, 1.0), 20)
		Game.shake(0.45)
		Audio.play_at("slam", at, 2.0)
	var p := _player()
	if p == null:
		return
	var flat := p.global_position - at
	flat.y = 0
	if flat.length() < radius and absf(p.global_position.y - at.y) < 2.0:
		p.call("receive_attack", self, damage, true)


func _shoot(d: Vector3, red: bool) -> void:
	var s := Projectile.new()
	s.dir = d
	s.speed = 7.5
	s.dmg = dmg
	s.red = red
	s.shooter = self
	s.color = WorldData.PLANTS[stage]["color"].lightened(0.5) if not final_boss else Color(0.85, 0.8, 1.0)
	get_parent().add_child(s)
	s.global_position = global_position + Vector3(0, 1.2 + hover * 0.5, 0) + d * 0.8


func _spawn_ring() -> void:
	var t := Telegraph.new()
	get_parent().add_child(t)
	t.global_position = Vector3(global_position.x, arena_center.y, global_position.z)
	t.call("sector", 1.0, PI, 0.8)
	t.call("show_at", RED)
	t.call("set_progress", 1.0)
	rings.append([0.6, false, t])


## 퍼지는 고리: 땅에 붙어 있으면 맞는다 → 점프로 넘거나 굴러서 피한다
func _update_rings(delta: float) -> void:
	for r in rings.duplicate():
		r[0] += delta * 7.0
		var t: Node3D = r[2]
		if not is_instance_valid(t):
			rings.erase(r)
			continue
		t.scale = Vector3(r[0], 1, r[0])
		if r[0] > arena_radius + 3.0:
			t.queue_free()
			rings.erase(r)
			continue
		var p := _player()
		if p != null and not r[1]:
			var d := Vector2(p.global_position.x - t.global_position.x, p.global_position.z - t.global_position.z).length()
			var feet := p.global_position.y - arena_center.y
			if absf(d - r[0]) < 0.5 and feet < 0.6:
				r[1] = true
				p.call("receive_attack", self, dmg, true)
	if not rings.is_empty():
		Game.show_hint("ring", "퍼지는 고리는 %s로 뛰어넘을 수 있다" % Game.key_label("jump"))


func _update_blades(_delta: float) -> void:
	if blades.is_empty():
		return
	var p := _player()
	for b in blades:
		var a: float = b[1] + orbit_t * 2.2
		var pos := Vector3(global_position.x + cos(a) * 2.8, arena_center.y, global_position.z + sin(a) * 2.8)
		if is_instance_valid(b[0]):
			b[0].global_position = pos
		if p != null and Vector2(p.global_position.x - pos.x, p.global_position.z - pos.z).length() < 0.8 and absf(p.global_position.y - pos.y) < 1.5:
			p.call("receive_attack", self, dmg, true)


func _show_beam(origin: Vector3, d: Vector3, length: float) -> void:
	beam_line.visible = true
	(beam_line.mesh as BoxMesh).size = Vector3(0.4, 0.4, length)
	beam_line.global_position = origin + d * length * 0.5
	beam_line.global_rotation = Vector3(0, atan2(d.x, d.z), 0)


func _in_lane(pos: Vector3, origin: Vector3, d: Vector3, width: float, length: float) -> bool:
	var to := pos - origin
	to.y = 0
	var along := to.dot(d)
	return along > -0.3 and along < length and (to - d * along).length() < width * 0.5 + 0.35


func _step(v: Vector3) -> void:
	global_position = _clamp_arena(global_position + v)


func _clamp_arena(p: Vector3) -> Vector3:
	var off := p - arena_center
	off.y = 0
	if off.length() > arena_radius:
		off = off.normalized() * arena_radius
	return Vector3(arena_center.x + off.x, arena_center.y, arena_center.z + off.z)


func _place_weak_points() -> void:
	var n := weak.size()
	if n == 0:
		return
	var exposed := st == St.EXPOSED
	var r := 1.6 if exposed else 2.0
	var y := 0.9 if exposed else 3.2 + hover
	for i in n:
		var a := orbit_t + TAU * float(i) / float(n)
		weak[i].position = Vector3(cos(a) * r, y + sin(a * 2.0) * 0.15, sin(a) * r)


func _on_popped(w: Node3D) -> void:
	Fx.hitstop(get_tree(), 0.1)
	Game.shake(0.25)
	Audio.play_at("weak_pop", global_position, 2.0)
	if not phase2:
		# 1페이즈: 꺼진 구는 남는다. 모두 꺼지면 마지막 발악
		if weak_left() == 0:
			_enter_phase2()
		return
	weak.erase(w)
	if weak.is_empty():
		_set_st(St.DEAD)
		_cleanup()
		beam_line.visible = false
		Audio.play("boss_down", 0.0)
		Fx.hitstop(get_tree(), 0.25)
		if rig != null:
			rig.state = "stun"
			rig.intensity = 2.0
		for i in 6:
			get_tree().create_timer(0.15 * i + 0.05, false).timeout.connect(func():
				if is_instance_valid(self) and is_inside_tree():
					var o := Vector3(randf_range(-1.5, 1.5), randf_range(0.5, 3.0), randf_range(-1.5, 1.5))
					Fx.sparks(get_parent(), global_position + o, Vector3.UP, Color(1, 1, 1), 14)
					Fx.dust(get_parent(), global_position + o, 8, Color(0.5, 0.5, 0.55), 2.0))
		var tw := create_tween()
		tw.tween_property(body, "modulate", Color(4, 4, 4, 0), 1.4)
		tw.parallel().tween_property(eyes, "modulate", Color(4, 4, 4, 0), 1.4)
		if twin != null:
			tw.parallel().tween_property(twin_body, "modulate", Color(4, 4, 4, 0), 1.4)
		tw.tween_callback(func():
			defeated.emit()
			queue_free())


## 2페이즈 진입: 검은 구가 다시 맞을 수 있게 되고(체력 1.3배), 보스가 포효하며 강해진다
func _enter_phase2() -> void:
	phase2 = true
	move = ""
	chain = 0
	beam_line.visible = false
	_hide_tele()
	for b in blades:
		if is_instance_valid(b[0]):
			b[0].queue_free()
	blades.clear()
	for w in weak:
		if is_instance_valid(w):
			w.call("revive_dark", 2.0 * (1.0 + 0.3 * level) * (1.3 if final_boss else 1.0))
	dmg += 1
	speed *= 1.35
	name_text = name_text + " · 마지막 발악"
	Fx.hitstop(get_tree(), 0.3)
	Fx.number(get_parent(), global_position + Vector3(0, 4.0, 0), "마지막 발악!", Color(1.0, 0.541, 0.0), 64)
	_roar(1.5)
	_set_st(St.RAGE)
