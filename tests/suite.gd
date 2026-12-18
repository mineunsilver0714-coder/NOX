extends Node
## 자동 테스트: 허브 씬과 구역 씬 8개를 하나씩 불러 구조·전환·진행도 유지·지형·기믹·보스(자동 플레이)·저장을 확인한다.
## Game.scene_host = self 로 씬 전환을 이 테스트가 대신 처리한다 (게이트·귀환 포탈·이어하기 모두 같은 경로).

const Gate := preload("res://scripts/gimmicks/gate.gd")
const Device := preload("res://scripts/gimmicks/device.gd")

var main: Node
var p: CharacterBody3D
var fails := 0
var only := ""
var travels := 0


func ok(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS " if cond else "FAIL ") + name + ("  " + extra if extra != "" else ""))


func wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, true, true).timeout


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Game.travel / request_start / quit_to_title 이 부르는 씬 전환
func host_travel(target: int) -> void:
	travels += 1
	_swap.call_deferred(target, Game.pending_start)


func _swap(target: int, kind: String) -> void:
	await load_area(target, kind)


func load_area(i: int, kind := "travel") -> void:
	if main != null and is_instance_valid(main):
		main.queue_free()
		main = null
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().paused = false
	Engine.time_scale = 1.0
	Game.pending_start = kind
	main = load(Game.scene_for(i)).instantiate()
	add_child(main)
	await wait(0.6)
	p = main.player


func wait_area(i: int, limit := 6.0) -> bool:
	var t := 0.0
	while t < limit:
		if main != null and is_instance_valid(main) and int(main.area) == i and main.player != null:
			await wait(0.6)
			p = main.player
			return true
		await wait(0.1)
		t += 0.1
	return false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	if OS.get_environment("NOX_S1") != "":
		PixelTex.S = 1
	if OS.get_environment("NOX_NOTILE") != "":
		TileTex.enabled = false
	Game.scene_host = self
	Game.new_game()
	Game.max_hp = 40
	Game.hp = 40
	await load_area(-1, "new")
	if only == "" or only == "scenes":
		await test_scenes()
	if only == "" or only == "layout":
		await test_layout()
	if only == "" or only == "gimmicks":
		await test_gimmicks()
	if only == "" or only == "world":
		await test_world()
	if only == "" or only == "bosses":
		await test_bosses()
	if only == "" or only == "save":
		await test_save()
	if only == "" or only == "hydro":
		await test_hydro()
	if only == "" or only == "stages":
		await test_stages()
	if only == "" or only == "dungeons":
		await test_dungeons()
	if only == "" or only == "stamina":
		await test_stamina()
	if only == "" or only == "combat":
		await test_combat()
	print("SUITE DONE fails=%d" % fails)
	get_tree().quit()


func _interactable(prefix: String) -> Node:
	for n in get_tree().get_nodes_in_group("interact"):
		if str(n.call("get_prompt")).begins_with(prefix):
			return n
	return null


func _count_prefix(prefix: String) -> int:
	var c := 0
	for n in get_tree().get_nodes_in_group("interact"):
		if str(n.call("get_prompt")).begins_with(prefix):
			c += 1
	return c


# ---------------------------------------------------------------- 씬 구조와 전환

func test_scenes() -> void:
	await load_area(-1, "travel")
	var built := 0
	for x in main.stage_info:
		if x != null:
			built += 1
	ok("hub scene builds no stages", built == 0 and int(main.area) == -1)
	ok("hub is combat-free", get_tree().get_nodes_in_group("enemies").size() == 0)
	var gates := 0
	for i in 8:
		if _interactable("%d구역" % (i + 1)) != null:
			gates += 1
	ok("hub has 8 gates", gates == 8, str(gates))
	ok("hub status board has 8 lamps", main.board_lamps.size() == 8 and main.board_label != null)
	# 허브 둘레: 어느 방향으로 걸어도 떨어지지 않는다
	var fell := 0
	for i in 16:
		var a := TAU * i / 16.0
		p.teleport(main.HUB_SPAWN)
		await frames(5)
		for f in 150:
			_steer(Vector2(cos(a), sin(a)))
			await get_tree().physics_frame
		_steer(Vector2.ZERO)
		if p.global_position.y < -0.5:
			fell += 1
	ok("hub edge is fenced (no falls)", fell == 0, "%d / 16 directions fell" % fell)
	# 게이트 → 구역 씬, 진행도 유지
	Game.photons = 77
	Game.max_hp = 40
	p.teleport(main.HUB_SPAWN)
	_interactable("1구역").call("activate")
	var arrived := await wait_area(0)
	ok("gate 1 travels to stage 1 scene", arrived and Game.current_area == 0)
	built = 0
	for x in main.stage_info:
		if x != null:
			built += 1
	ok("stage scene builds only its own area", built == 1 and main.stage_info[0] != null)
	ok("player starts on the arrival platform", p.global_position.distance_to(main.arrival) < 1.5, str(p.global_position))
	ok("progress survives the scene change", Game.photons == 77 and Game.max_hp == 40, "photons %d max_hp %d" % [Game.photons, Game.max_hp])
	ok("HUD shows the carried photons", str(main.hud.info.text).contains("77"), str(main.hud.info.text))
	ok("arrival becomes the respawn point", Game.respawn_area == 0)
	ok("return portal closed before restoring", not main.return_portal.visible)
	# 언제든 허브로 물러날 수 있다
	_interactable("허브로 돌아가기").call("activate")
	arrived = await wait_area(-1)
	var gate0 := Vector3(6.6, 0.2, 0)
	ok("back gate returns to the hub", arrived and Game.current_area == -1)
	ok("arrive in front of the gate you came from", p.global_position.distance_to(gate0) < 1.5, str(p.global_position))


# ---------------------------------------------------------------- 지형 (구역마다 따로 불러서)

func test_layout() -> void:
	var total_e := 0
	var total_p := 0
	var stand_fail := []
	var shapes := {}
	for i in 8:
		await load_area(i)
		var k: Kit = main.stage_info[i]["kit"]
		total_e += get_tree().get_nodes_in_group("enemies").size()
		total_p += get_tree().get_nodes_in_group("pickups").size()
		shapes[k.wild_pts.size()] = true
		# 쉼터: 들판 1개 + 스테이지 안(중앙 홀) 쉼터 수 (1구역 = 2, 나머지 = 1)
		var rests := 1 + (k.layout["rests"] as Array).size()
		ok("stage %d has its rest beacons (%d)" % [i + 1, rests], _count_prefix("쉼터") == rests, "found %d" % _count_prefix("쉼터"))
		var tl: Array = k.tier_pos
		for t in tl.size():
			var top := -Kit.depth_step_for(i) * (t + 1)
			p.teleport(k.P(tl[t].x, tl[t].y, top + 1.0))
			await frames(60)
			if p.global_position.y < top - 0.5:
				stand_fail.append("s%d tier%d" % [i, t + 2])
		var ar: Vector3 = main.stage_info[i]["arena"]
		p.teleport(ar + Vector3(0, 1.0, 0) + k.ex * 5.0)
		await frames(30)
		if not p.is_on_floor():
			stand_fail.append("s%d arena" % i)
		main._clear_boss()
	ok("tiers and arenas are standable", stand_fail.is_empty(), str(stand_fail))
	ok("enemies placed across 8 stages", total_e >= 150, str(total_e))
	ok("pickups placed across 8 stages", total_p >= 400, str(total_p))
	ok("stages have different procedural layouts", shapes.size() >= 3, "distinct path lengths %s" % str(shapes.keys()))


func _corners2(sb: StaticBody3D) -> Array:
	var bs := (sb.get_child(1) as CollisionShape3D).shape as BoxShape3D
	var h := bs.size * 0.5 - Vector3(0.15, 0.15, 0.15)
	var out := []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var w := sb.global_transform * Vector3(h.x * sx, 0, h.z * sz)
			out.append(Vector2(w.x, w.z))
	return out


## 두 상자의 바닥면(회전된 사각형)이 실제로 겹치는가 (분리축 검사)
func _obb_hit(a: StaticBody3D, b: StaticBody3D) -> bool:
	var ca := _corners2(a)
	var cb := _corners2(b)
	for poly in [ca, cb]:
		for i in 2:
			var e: Vector2 = poly[(i + 1) % 4] - poly[i]
			var ax := Vector2(-e.y, e.x).normalized()
			var amin := INF
			var amax := -INF
			var bmin := INF
			var bmax := -INF
			for q in ca:
				amin = minf(amin, ax.dot(q))
				amax = maxf(amax, ax.dot(q))
			for q in cb:
				bmin = minf(bmin, ax.dot(q))
				bmax = maxf(bmax, ax.dot(q))
			if amax < bmin or bmax < amin:
				return false
	return true


# ---------------------------------------------------------------- 기믹

func _find(script: Script) -> Array:
	var out := []
	for n in main.world.get_children():
		if n.get_script() == script:
			out.append(n)
	return out


func _hit_levers() -> void:
	for d in _find(Device):
		if d.kind == "lever":
			d.take_hit(1.0, Vector3.ZERO)
			await wait(0.4)


func _gate_open(id: String) -> bool:
	for g in _find(Gate):
		if g.id == id:
			return g.cs.disabled
	return false


func _gates_closed() -> int:
	var c := 0
	for g in _find(Gate):
		if not g.cs.disabled:
			c += 1
	return c


## 기믹 시험은 장치 자체를 본다: 근처 몬스터가 타이밍에 따라 끼어들지 않게 치워 둔다.
func _clear_mobs() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()


func test_gimmicks() -> void:
	# 거울 퍼즐 (태양광)
	await load_area(3)
	_clear_mobs()
	# 아래 광장의 두 거울 (심연의 집광 거울은 따로 본다)
	var mirrors := get_tree().get_nodes_in_group("mirrors").filter(func(m): return (m as Node3D).global_position.y > -2.0)
	ok("two mirrors", mirrors.size() == 2)
	for m in mirrors:
		m.take_hit(1.0, Vector3.ZERO)
		await wait(0.4)
	await wait(3.0)
	var mdiag := ""
	for m in mirrors:
		mdiag += "m%d@%s " % [m.state, str(m.global_position)]
	ok("mirror puzzle opens the gate", Game.opened.has("s3_light") and _gate_open("s3_light"), "opened=%s closed=%d %s" % [str(Game.opened.has("s3_light")), _gates_closed(), mdiag])
	# 레버 (풍력 지름길)
	await load_area(2)
	_clear_mobs()
	await _hit_levers()
	await wait(1.5)
	ok("wind shortcut lever", Game.opened.has("s2_short") and _gate_open("s2_short"))
	var k2: Kit = main.stage_info[2]["kit"]
	p.teleport(k2.get_meta("gust_at"))
	var start := p.global_position
	await wait(7.0)
	ok("wind gust pushes the player", p.global_position.distance_to(start) > 0.5, "moved %.2f" % p.global_position.distance_to(start))
	# 제어봉 (원자력)
	await load_area(4)
	_clear_mobs()
	await _hit_levers()
	ok("control rods off", Game.opened.has("s4_rods"))
	# 지열: 지름길·용암·간헐천
	await load_area(5)
	_clear_mobs()
	await _hit_levers()
	await wait(1.5)
	ok("geo shortcut lever", Game.opened.has("s5_short") and _gate_open("s5_short"))
	var k5: Kit = main.stage_info[5]["kit"]
	Game.hp = 40
	p.teleport(k5.get_meta("lava_safe"))
	await wait(1.0)
	var hp0 := Game.hp
	p.teleport(k5.get_meta("lava_in"))
	await wait(0.6)
	ok("lava returns to safe ground", Game.hp == hp0 - 1 and p.global_position.y > -0.2, "hp %d->%d y=%.2f" % [hp0, Game.hp, p.global_position.y])
	var geysers := []
	for i in [4, 5]:
		if int(main.area) != i:
			await load_area(i)
			_clear_mobs()
		for n in main.world.get_children():
			if str(n.get("kind")) == "geyser":
				geysers.append(n)
		if geysers.size() > 0:
			break
	ok("geysers exist", geysers.size() >= 1)
	if geysers.size() > 0:
		var gy: Node3D = geysers[0]
		p.teleport(gy.global_position + Vector3(0, 0.3, 0))
		var peak := -999.0
		for i in 300:
			await get_tree().physics_frame
			peak = maxf(peak, p.global_position.y - gy.global_position.y)
		ok("geyser launches the player", peak > 4.0, "peak %.1f" % peak)
	# 밀물 (조력)
	await load_area(6)
	_clear_mobs()
	var k6: Kit = main.stage_info[6]["kit"]
	p.teleport(k6.get_meta("tide_at"))
	Game.hp = 40
	await wait(20.0)
	ok("tide hurts when submerged at high tide", Game.hp < 40, "hp=%d" % Game.hp)
	Game.hp = 40


# ---------------------------------------------------------------- 이동·가림·부활

func _steer(dir: Vector2) -> void:
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)
	if dir.x > 0.05:
		Input.action_press("move_right", dir.x)
	elif dir.x < -0.05:
		Input.action_press("move_left", -dir.x)
	if dir.y > 0.05:
		Input.action_press("move_down", dir.y)
	elif dir.y < -0.05:
		Input.action_press("move_up", -dir.y)


func test_world() -> void:
	# 잡몹에는 빨간(패리 불가) 공격이 없다 (구역 8곳 모두)
	var reds := 0
	for i in 8:
		await load_area(i)
		for e in get_tree().get_nodes_in_group("enemies"):
			for a in e.data["attacks"]:
				if float(a.get("red", 0.0)) > 0.0:
					reds += 1
	ok("no unparryable attacks on regular mobs", reds == 0, str(reds))
	# 들판 걷기: 도착 발판에서 구역 입구까지 주 경로를 따라 걷는 동안 바닥에서 떨어지거나 떨리지 않는다
	for st in [0, 3, 6]:
		await load_area(st)
		for e in get_tree().get_nodes_in_group("enemies"):
			e.set_physics_process(false)
		var k: Kit = main.stage_info[st]["kit"]
		var pts: Array[Vector2] = k.wild_pts
		p.teleport(main.arrival)
		await frames(20)
		Game.hp = 40
		var airborne := 0
		var steps := 0
		var max_dev := 0.0
		var stuck := 0
		var last := p.global_position
		for idx in range(0, pts.size()):
			var target := k.P(pts[idx].x, pts[idx].y, 0.0)
			var guard := 0
			while Vector2(p.global_position.x - target.x, p.global_position.z - target.z).length() > 1.0 and guard < 600:
				var d := Vector2(target.x - p.global_position.x, target.z - p.global_position.z).normalized()
				_steer(d)
				await get_tree().physics_frame
				guard += 1
				steps += 1
				if not p.is_on_floor():
					airborne += 1
				var lx := p.global_position.dot(k.ex) - k.origin_r
				var lz := p.global_position.dot(k.ez)
				max_dev = maxf(max_dev, absf(p.global_position.y - k.ground_y(lx, lz)))
				if guard % 30 == 0:
					if p.global_position.distance_to(last) < 0.3:
						stuck += 1
					last = p.global_position
		_steer(Vector2.ZERO)
		var reached := Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(k.P(-0.5, 0).x, k.P(-0.5, 0).z)) < 2.0
		ok("stage %d field walk reaches the entrance" % (st + 1), reached, "pos %s" % str(p.global_position))
		ok("stage %d field walk stays grounded (no jitter)" % (st + 1), airborne <= 2 and max_dev < 0.08 and stuck == 0, "airborne %d/%d, max y dev %.3f, stuck %d" % [airborne, steps, max_dev, stuck])
	# 가림 실루엣
	await load_area(1)
	p.teleport(main.arrival)
	await frames(10)
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4, 4, 0.5)
	cs.shape = bs
	wall.add_child(cs)
	main.world.add_child(wall)
	wall.global_position = p.global_position + Vector3(0, 1.5, 3.0)
	await frames(3)
	main.camera.global_position = p.global_position + Vector3(0, 2.0, 10.0)
	main._check_occlusion()
	var hid: bool = p.occluded
	wall.queue_free()
	await frames(3)
	main.camera.global_position = p.global_position + Vector3(0, 2.0, 10.0)
	main._check_occlusion()
	ok("silhouette shows when hidden behind terrain", hid and not p.occluded)
	# 들판 쉼터에서 쉬면, 쓰러졌을 때 그 쉼터에서 다시 일어난다 (같은 구역 씬 안에서)
	var rest := _interactable("쉼터")
	p.teleport(rest.global_position + Vector3(0, 0.3, 0))
	await frames(5)
	rest.call("activate")
	var spot: Vector3 = Game.respawn_point
	ok("field rest sets this stage as respawn", Game.respawn_area == 1)
	p.teleport(main.arrival)
	Game.photons = 30
	await frames(5)
	main._on_player_died(p.global_position)
	await wait(0.3)
	# 리스폰이 끝나는 순간의 위치를 잰다 (그 뒤엔 근처 몹에게 밀려날 수 있다)
	var guard := 0
	while main.dying and guard < 600:
		await get_tree().process_frame
		guard += 1
	await get_tree().process_frame
	ok("respawn at the field rest after death", p.global_position.distance_to(spot) < 1.5 and Game.last_death_area == 1, str(p.global_position) + " spot=" + str(spot) + " arrival=" + str(main.arrival) + " ra=" + str(Game.respawn_area) + " lda=" + str(Game.last_death_area))
	ok("a mob carries the lost photons in this stage", main.carrier_enemy != null and is_instance_valid(main.carrier_enemy))
	Game.pending = 0
	Game.photons = 0


# ---------------------------------------------------------------- 보스 (자동 플레이) · 귀환 포탈 · 허브 반영

func _bot_fight(boss: Node3D, limit: float) -> float:
	var t := 0.0
	while is_instance_valid(boss) and boss.st != 4 and t < limit:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if not is_instance_valid(boss):
			break
		Game.hp = 40
		p.invuln = 0.0
		if p.state == 6:
			return -1.0
		var exposed: bool = boss.st == 3
		var to: Vector3 = boss.global_position - p.global_position
		to.y = 0
		var live: Array = boss.weak.filter(func(x): return is_instance_valid(x) and not x.get("dark"))
		if exposed and live.size() > 0:
			var w: Node3D = live[0]
			var tw := w.global_position - p.global_position
			tw.y = 0
			if tw.length() > 1.2:
				p.velocity.x = tw.normalized().x * 6.0
				p.velocity.z = tw.normalized().z * 6.0
				p.facing = tw.normalized()
			elif p.state == 0:
				p.facing = tw.normalized()
				Input.action_press("attack")
				await get_tree().physics_frame
				Input.action_release("attack")
		elif to.length() > 4.0 and boss.st != 2 and (p.state == 0 or p.state == 3):
			# 넓어진 보스 구역: 쉬는 틈에 가까이 붙는다 (딜 타임이 짧아도 약점에 닿게)
			p.state = 0
			p.velocity.x = to.normalized().x * 5.0
			p.velocity.z = to.normalized().z * 5.0
			p.facing = to.normalized()
		else:
			# 가까이서 계속 패리 자세 (흰 공격 패리, 흰 탄 되받아치기)
			if p.state == 0 or p.state == 3:
				p.state = 3
				p.state_t = 0.0
				p.facing = to.normalized() if to.length() > 0.1 else p.facing
	return t


func test_bosses() -> void:
	var only_b := OS.get_environment("NOX_BOSS")
	# 단독 재현용: NOX_BOSS_LEVEL=n 이면 앞의 n개 발전소를 켠 상태로 시작한다
	var pre := int(OS.get_environment("NOX_BOSS_LEVEL")) if OS.get_environment("NOX_BOSS_LEVEL") != "" else 0
	for pi in pre:
		Game.plant_active[pi] = true
		Game.boss_defeated[pi] = true
	Game.plants = maxi(Game.plants, pre)
	for i in 8:
		if only_b != "" and int(only_b) != i:
			continue
		await load_area(Game.DUNGEON_BASE + i)      # 보스는 발전소 던전 맨 끝 보스 구역에 있다
		var info: Dictionary = main.stage_info[i]
		var ar: Vector3 = info["arena"]
		var k: Kit = info["kit"]
		p.teleport(ar + k.ex * 4.0 + Vector3(0, 0.5, 0))
		await frames(20)
		var b: Node3D = main.active_boss
		ok("boss %d (%s) spawns" % [i + 1, WorldData.PLANTS[i]["boss"]], b != null and is_instance_valid(b))
		if b == null:
			continue
		var t: float = await _bot_fight(b, 420.0)
		await wait(2.0)
		ok("boss %d beaten by bot" % (i + 1), Game.boss_defeated[i], "%.0fs" % t + ("" if Game.boss_defeated[i] or not is_instance_valid(b) else " phase2=%s left=%d st=%d move=%s" % [str(b.phase2), b.weak_left(), b.st, b.move]))
		if not Game.boss_defeated[i]:
			continue
		var mhp := Game.max_hp
		Game.photons += 500
		p.state = 0
		main._plant_action(i)
		await wait(6.0)
		ok("plant %d activated, max HP +1" % (i + 1), Game.plant_active[i] and Game.max_hp == mhp + 1, "max_hp %d->%d" % [mhp, Game.max_hp])
		ok("return portal opens after restoring", main.return_portal.visible and _interactable("허브로 귀환") != null)
		_interactable("허브로 귀환").call("activate")
		var back := await wait_area(-1)
		ok("return portal leads to the hub", back)
		ok("hub board lamp %d lit" % (i + 1), (main.board_lamps[i] as StandardMaterial3D).emission_energy_multiplier > 1.0 and (main.hub_lamps[i] as StandardMaterial3D).emission_energy_multiplier > 1.0)
	ok("max HP grew by 1 per plant (40 + 8)", Game.max_hp == 48, "max_hp=%d" % Game.max_hp)
	ok("saturation reached full with 8 plants", is_equal_approx(Game.saturation_target, 1.0))
	# 최종전: 여덟 개를 모두 켜고 허브에 돌아오면 시작된다
	if Game.plants == 8:
		var waited := 0.0
		while Game.final_state != 2 and waited < 45.0:
			await wait(1.0)
			waited += 1.0
		ok("final boss phase starts in the hub", Game.final_state == 2 and int(main.area) == -1)
		var fb: Node3D = main.active_boss
		if fb != null:
			var t2: float = await _bot_fight(fb, 240.0)
			await wait(3.0)
			ok("final boss beaten by bot", Game.final_state == 3, "%.0fs" % t2)
			ok("color returns at the end", Game.saturation_target == 1.0)


# ---------------------------------------------------------------- 저장 · 이어하기

func test_save() -> void:
	Game.final_state = 0 if Game.final_state != 3 else 3
	Game.photons = 123
	Game.collected["test_id"] = true
	Game.respawn_area = 2
	Game.respawn_point = Vector3(1, 2, 3)
	var saved := Game.save_game()
	var plants := Game.plants
	var mhp := Game.max_hp
	Game.photons = 0
	Game.respawn_area = -1
	var loaded := Game.load_game()
	ok("save and load", saved and loaded and Game.photons == 123 and Game.collected.has("test_id") and Game.plants == plants and Game.max_hp == mhp)
	ok("respawn area survives save/load", Game.respawn_area == 2)
	main.request_start("continue")
	var there := await wait_area(2)
	ok("continue opens the scene where you last rested", there and int(main.area) == 2)
	main.quit_to_title()
	var title := await wait_area(-1)
	ok("quit to title returns to the hub scene", title and main.mode == "title")


# ---------------------------------------------------------------- 1구역 (수력) 다층 구조

## 목표 지점 쪽으로 걸으며, 막히면 점프한다 (사람이 계단을 오르는 방식 그대로)
func _climb_to(target: Vector3, sec: float) -> bool:
	var t := 0.0
	var stuck := 0.0
	var last := p.global_position
	while t < sec:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		var d := Vector2(target.x - p.global_position.x, target.z - p.global_position.z)
		if d.length() < 0.8 and absf(p.global_position.y - target.y) < 0.4:
			break
		_steer(d.normalized() if d.length() > 0.3 else Vector2.ZERO)
		if p.global_position.distance_to(last) < 0.02:
			stuck += 1.0 / 60.0
		else:
			stuck = 0.0
		last = p.global_position
		if (p.is_on_floor() or p.swimming) and (stuck > 0.15 or target.y > p.global_position.y + 0.6):
			Input.action_press("jump")
			await get_tree().physics_frame
			Input.action_release("jump")
	_steer(Vector2.ZERO)
	return Vector2(target.x - p.global_position.x, target.z - p.global_position.z).length() < 1.5 and absf(p.global_position.y - target.y) < 0.5


func test_hydro() -> void:
	Game.opened.clear()
	Game.gear.clear()
	await load_area(0)
	_clear_mobs()
	var k: Kit = main.stage_info[0]["kit"]
	var ds := k.depth_step
	ok("hydro depth step is 2.5", is_equal_approx(ds, 2.5))
	ok("hydro arena 24x24 at x 101.5", is_equal_approx(k.arena_size, 24.0) and is_equal_approx(k.arena_x, 101.5))
	ok("hydro tier 8 is at y -17.5", is_equal_approx(-ds * 7.0, -17.5))
	Game.hp = 40
	p.invuln = 999.0
	# 모든 턱 착지: 폭 1.2m 이상인 모든 슬랩 윗면 가운데에 내려 서 본다
	var fails_l := []
	var n := 0
	for b in k.bodies:
		if not is_instance_valid(b):
			continue
		var bs := ((b as Node).get_child(1) as CollisionShape3D).shape as BoxShape3D
		if bs.size.x < 1.2 or bs.size.z < 1.2:
			continue
		var top := (b as Node3D).global_position.y + bs.size.y * 0.5
		var probe := (b as Node3D).global_position + Vector3(0, bs.size.y * 0.5 + 0.3, 0)
		var covered := false
		for o in k.bodies:
			if o == b or not is_instance_valid(o):
				continue
			var os := ((o as Node).get_child(1) as CollisionShape3D).shape as BoxShape3D
			var l: Vector3 = (o as Node3D).global_transform.affine_inverse() * probe
			if absf(l.x) < os.size.x * 0.5 and absf(l.y) < os.size.y * 0.5 and absf(l.z) < os.size.z * 0.5:
				covered = true
				break
		if covered:
			continue
		p.teleport((b as Node3D).global_position + Vector3(0, bs.size.y * 0.5 + 0.6, 0))
		await frames(20)
		n += 1
		if not p.is_on_floor() or p.global_position.y < top - 0.3:
			fails_l.append("%s y%.1f" % [str((b as Node3D).global_position.snapped(Vector3.ONE)), top])
	ok("every ledge in hydro is standable (%d slabs)" % n, fails_l.is_empty(), str(fails_l.slice(0, 6)))
	# 앵커 홀에도 쉼터가 있다
	ok("hall rest beacon exists", _count_prefix("쉼터") == 2)
	# 되돌아오는 길: 각 칸에서 한 칸 위로 걸어서(점프로) 올라갈 수 있다 (홀 ← 2 ← 3 ← ... ← 7)
	var tl: Array = k.tier_pos
	var climbs := []
	for t in range(tl.size() - 2, -1, -1):
		var lo: Vector2 = tl[t + 1] if t + 1 < tl.size() - 1 else tl[t + 1]
		var hi: Vector2 = tl[t]
		if t + 1 == tl.size() - 1:
			continue   # 8칸은 배수 뒤 다리로 따로 본다
		var lo_top := -ds * (t + 2)
		var hi_top := -ds * (t + 1)
		p.teleport(k.P(lo.x, lo.y, lo_top + 0.3))
		await frames(10)
		var got := await _climb_to(k.P(hi.x, hi.y, hi_top), 9.0)
		if not got:
			climbs.append("t%d→t%d at %s" % [t + 3, t + 2, str(p.global_position.snapped(Vector3.ONE * 0.1))])
	var t2: Vector2 = tl[0]
	p.teleport(k.P(t2.x, t2.y, -ds + 0.3))
	await frames(10)
	if not await _climb_to(k.P(18.5, 6.0, 0.0), 9.0):
		climbs.append("t2→hall at %s" % str(p.global_position.snapped(Vector3.ONE * 0.1)))
	ok("every tier can climb back up (no soft lock)", climbs.is_empty(), str(climbs))
	# 배수 전: 물이 차 있고, 8칸으로 가는 다리는 없다
	var tide: Node = null
	var bridge: Node = null
	var lift: Node = null
	for c in main.world.get_children():
		if c.get("drain_level") != null and c.get("id") == "s0_valve":
			tide = c
		elif c.get("solid_when_open") == true:
			bridge = c
		elif c.get("mode") == "up":
			lift = c
	ok("black water, bridge and lift exist", tide != null and bridge != null and lift != null)
	ok("before draining: water is high, bridge sunk, lift idle", float(tide.level) > -12.0 and bridge.cs.disabled and not lift.active)
	# 밸브를 때리면 배수 → 다리가 솟고 승강기가 움직인다 (실시간)
	var valve: Node = null
	for d in _find(Device):
		if d.kind == "valve":
			valve = d
	p.teleport(valve.global_position + Vector3(-1.2, 0.3, 0))
	await frames(10)
	valve.take_hit(1.0, Vector3.ZERO)
	await wait(5.0)
	ok("valve drains the black water", Game.opened.has("s0_valve") and float(tide.level) < -19.0, "level %.1f" % float(tide.level))
	ok("drained: floor bridge rises", not bridge.cs.disabled and absf((bridge as Node3D).global_position.y - (bridge as Node3D).get("home").y) < 0.05)
	ok("drained: lift is active", lift.active)
	# 7칸 → 다리 → 8칸, 다시 8칸 → 7칸 (되돌아오는 길)
	var t7: Vector2 = tl[5]
	var t8: Vector2 = tl[6]
	p.teleport(k.P(t7.x, t7.y, -ds * 6.0 + 0.3))
	await frames(10)
	var down_ok := await _climb_to(k.P(t8.x - 2.0, t8.y, -ds * 7.0), 9.0)
	ok("walk from tier 7 over the bridge to tier 8", down_ok, str(p.global_position))
	var back_ok := await _climb_to(k.P(t7.x, t7.y, -ds * 6.0), 9.0)
	ok("climb back from tier 8 to tier 7", back_ok, str(p.global_position))
	# 최하단: 영구 수집품(보조 축전기)과 많이 떨구는 몹
	p.teleport(k.P(t8.x - 3.0, t8.y - 3.0, -ds * 7.0 + 0.3))
	await wait(1.0)
	ok("pick up the capacitor at the bottom", Game.gear.has("s0_cap_hydro") and Game.has_gear("cap_hydro"))
	ok("capacitor tool: flash works then cools down", p.call("use_tool") == true and Game.tool_cd > 0.0 and p.call("use_tool") == false)
	# 상승 전용 승강기 → 숏컷 착지대 → 레버(안쪽)로 보스 구역 문 열기
	p.teleport((lift as Node3D).global_position + Vector3(0, 0.8, 0))
	await wait(7.5)
	ok("one-way lift carries up to the landing", p.global_position.y > 2.5, "y=%.1f" % p.global_position.y)
	var gate: Node = null
	for g in _find(Gate):
		if g.id == "s0_bossdoor":
			gate = g
	var lever: Node = null
	for d in _find(Device):
		if d.id == "s0_bossdoor":
			lever = d
	var arena: Vector3 = main.stage_info[0]["arena"]
	var inside := Vector3(lever.global_position.x, arena.y, arena.z + 11.5)
	ok("door lever is out of reach from inside the arena", inside.distance_to(lever.global_position) > 2.25 + 0.4)
	ok("boss door starts closed", not gate.cs.disabled)
	lever.take_hit(1.0, Vector3.ZERO)
	await wait(1.5)
	ok("lever opens the boss-room shortcut door (saved)", gate.cs.disabled and Game.opened.has("s0_bossdoor"))
	# 다시 지어도 상태가 남는다 (배수·다리·문·수집품)
	await load_area(0)
	_clear_mobs()
	tide = null
	bridge = null
	for c in main.world.get_children():
		if c.get("drain_level") != null and c.get("id") == "s0_valve":
			tide = c
		elif c.get("solid_when_open") == true:
			bridge = c
	await wait(0.3)
	ok("reload keeps drained water and bridge", float(tide.level) < -19.0 and not bridge.cs.disabled)
	var cap_left := 0
	for n2 in get_tree().get_nodes_in_group("pickups"):
		if n2.get("id") == "s0_cap_hydro":
			cap_left += 1
	ok("collected capacitor stays collected", cap_left == 0)
	k = main.stage_info[0]["kit"]
	# 저장/불러오기에 gear가 들어간다
	Game.save_game()
	Game.gear.clear()
	Game.load_game()
	ok("save/load keeps gear", Game.gear.has("s0_cap_hydro"))
	# 빨강 금지: 수집품 색이 순수 빨강 영역(색상 0~20°, 340~360°, 채도 ≥ 0.6)에 없다
	var red := []
	for key in Game.GEAR_COLOR:
		var c: Color = Game.GEAR_COLOR[key]
		var hue := c.h * 360.0
		if (hue <= 20.0 or hue >= 340.0) and c.s >= 0.6:
			red.append(key)
	ok("collectible colors avoid pure red", red.is_empty(), str(red))
	# 들판 곁길도 되돌아올 수 있다 (2.5m 칸 + 턱 계단)
	var field_tiers := []
	for b in k.bodies:
		var bb := b as Node3D
		if is_instance_valid(bb) and bb.global_position.dot(k.ex) - k.origin_r < -6.0 and bb.global_position.y < -2.0:
			var bs2 := ((bb as Node).get_child(1) as CollisionShape3D).shape as BoxShape3D
			if bs2.size.x > 6.0 and absf(bb.global_position.y + bs2.size.y * 0.5 + ds) < 0.05:
				field_tiers.append(bb)
	if field_tiers.size() > 0:
		var ft: Node3D = field_tiers[0]
		var fb := ((ft as Node).get_child(1) as CollisionShape3D).shape as BoxShape3D
		p.teleport(ft.global_position + Vector3(0, fb.size.y * 0.5 + 0.3, 0))
		await frames(10)
		# 가까운 들판 길 지점으로
		var best := Vector3.ZERO
		var bd := 1e9
		for w in k.wild_pts:
			var wp := k.P((w as Vector2).x, (w as Vector2).y, k.ground_y((w as Vector2).x, (w as Vector2).y))
			var dd := wp.distance_to(p.global_position)
			if dd < bd:
				bd = dd
				best = wp
		var fok := await _climb_to(best, 12.0)
		ok("field side tier climbs back to the road", fok, "%d tiers, at %s" % [field_tiers.size(), str(p.global_position.snapped(Vector3.ONE * 0.1))])
	else:
		ok("field has side tiers", false)
	Game.opened.clear()
	Game.gear.clear()


# ---------------------------------------------------------------- 2~8구역 공통 뼈대 (스위치 · 다리 · 승강기 · 수집품 · 숏컷)

const STAGE_SWITCH := {1: "s1_boiler", 2: "s2_rotor", 3: "s3_deep", 4: "s4_panel", 5: "s5_pump", 6: "s6_turbine", 7: "s7_core"}
const STAGE_GEAR := {1: "s1_fil_thermal", 2: "s2_cap_wind", 3: "s3_fil_solar", 4: "s4_prism_nuclear", 5: "s5_prism_geo", 6: "s6_prism_tidal", 7: "s7_fil_fusion"}


func test_stages() -> void:
	var only_st := OS.get_environment("NOX_STAGE")
	for i in range(1, 8):
		if only_st != "" and int(only_st) != i:
			continue
		await _test_stage(i)


func _test_stage(i: int) -> void:
	Game.opened.clear()
	Game.gear.clear()
	await load_area(i)
	_clear_mobs()
	var k: Kit = main.stage_info[i]["kit"]
	var ds := k.depth_step
	var tag := "s%d" % (i + 1)
	Game.hp = 40
	p.invuln = 999.0
	# 모든 턱 착지
	var bad := []
	for b in k.bodies:
		if not is_instance_valid(b):
			continue
		var bs := ((b as Node).get_child(1) as CollisionShape3D).shape as BoxShape3D
		if bs.size.x < 1.2 or bs.size.z < 1.2:
			continue
		var top := (b as Node3D).global_position.y + bs.size.y * 0.5
		var probe := (b as Node3D).global_position + Vector3(0, bs.size.y * 0.5 + 0.3, 0)
		var covered := false
		for o in k.bodies:
			if o == b or not is_instance_valid(o):
				continue
			var os := ((o as Node).get_child(1) as CollisionShape3D).shape as BoxShape3D
			var l: Vector3 = (o as Node3D).global_transform.affine_inverse() * probe
			if absf(l.x) < os.size.x * 0.5 and absf(l.y) < os.size.y * 0.5 and absf(l.z) < os.size.z * 0.5:
				covered = true
				break
		if covered:
			continue
		var stood := false
		for attempt in 3:
			p.teleport(probe + Vector3(0, 0.3, 0))
			await frames(20)
			if p.is_on_floor() and p.global_position.y > top - 0.3:
				stood = true
				break
			await wait(0.7)   # 불기둥·돌풍 같은 위험이 지나간 뒤 다시
		if not stood:
			bad.append("%s y%.1f" % [str((b as Node3D).global_position.snapped(Vector3.ONE)), top])
	ok("%s every ledge standable" % tag, bad.is_empty(), str(bad.slice(0, 5)))
	# 되돌아오는 길 (7 → 6 → … → 2 → 홀)
	var tl: Array = k.tier_pos
	var climbs := []
	for t in range(tl.size() - 3, -1, -1):
		var lo: Vector2 = tl[t + 1]
		var hi: Vector2 = tl[t]
		p.teleport(k.P(lo.x, lo.y, -ds * (t + 2) + 0.3))
		await frames(10)
		if not await _climb_to(k.P(hi.x, hi.y, -ds * (t + 1)), 9.0):
			climbs.append("t%d→t%d" % [t + 3, t + 2])
	var t2: Vector2 = tl[0]
	p.teleport(k.P(t2.x, t2.y, -ds + 0.3))
	await frames(10)
	if not await _climb_to(k.P(18.5, 6.0, 0.0), 9.0):
		climbs.append("t2→hall")
	ok("%s every tier climbs back (no soft lock)" % tag, climbs.is_empty(), str(climbs))
	# 스위치 → 7·8칸 연결 + 승강기
	var sid: String = STAGE_SWITCH[i]
	var link: Node = null
	var lift: Node = null
	for c in main.world.get_children():
		if c.get("id") == sid and (c.get("solid_when_open") == true or c.get("turn") != null):
			if c.get("solid_when_open") == true and absf((c.get("home") as Vector3).y - (-ds * 6.5 - 0.5)) > 1.0:
				continue
			link = c
		elif c.get("id") == sid and c.get("mode") != null:
			lift = c
	ok("%s link and lift exist" % tag, link != null and lift != null)
	if link == null or lift == null:
		return
	ok("%s before switch: tier 8 is cut off" % tag, (link.get("cs") != null and link.cs.disabled) or link.get("turn") != null)
	var hit := false
	for d in _find(Device):
		if d.id == sid and d.kind != "receiver":
			d.take_hit(1.0, Vector3.ZERO)
			hit = true
	if not hit:
		for d in _find(Device):
			if d.kind == "mirror" and (d as Node3D).global_position.y < -5.0:
				d.take_hit(1.0, Vector3.ZERO)
	await wait(4.0)
	ok("%s switch fires (%s)" % [tag, sid], Game.opened.has(sid))
	var t7: Vector2 = tl[5]
	var t8: Vector2 = tl[6]
	p.teleport(k.P(t7.x, t7.y, -ds * 6.0 + 0.3))
	await frames(10)
	ok("%s walk tier 7 → 8 after the switch" % tag, await _climb_to(k.P(t8.x - 2.0, t8.y, -ds * 7.0), 10.0), str(p.global_position))
	ok("%s climb back tier 8 → 7" % tag, await _climb_to(k.P(t7.x, t7.y, -ds * 6.0), 10.0), str(p.global_position))
	# 수집품
	var gid: String = STAGE_GEAR[i]
	var gp: Node3D = null
	for n in get_tree().get_nodes_in_group("pickups"):
		if n.get("id") == gid:
			gp = n
	ok("%s gear %s placed" % [tag, gid], gp != null)
	if gp != null:
		p.teleport(gp.global_position + Vector3(0, -0.5, 0))
		await wait(1.0)
		ok("%s pick up %s" % [tag, gid], Game.gear.has(gid))
	# 상승 승강기 → 착지대 → 보스 구역 옆문
	if lift.get("mode") == "up":
		var bottom: Vector3 = (lift as Node3D).get("a")
		var waited := 0.0
		while (lift as Node3D).global_position.distance_to(bottom) > 0.2 and waited < 14.0:
			await wait(0.5)
			waited += 0.5
		p.teleport((lift as Node3D).global_position + Vector3(0, 0.8, 0))
		await wait(7.5)
		ok("%s lift carries up to the landing" % tag, p.global_position.y > 2.5, "y=%.1f mode=%s" % [p.global_position.y, lift.get("mode")])
	else:
		ok("%s lift is up-only after the switch" % tag, false, "mode=%s" % lift.get("mode"))
	for d in _find(Device):
		if d.id == "s%d_bossdoor" % i:
			d.take_hit(1.0, Vector3.ZERO)
	await wait(1.5)
	ok("%s boss side door opens from the landing" % tag, Game.opened.has("s%d_bossdoor" % i))
	# 숏컷 문: 레버로 열리고 저장된다
	for d in _find(Device):
		if d.id == "s%d_short" % i:
			d.take_hit(1.0, Vector3.ZERO)
	await wait(1.2)
	ok("%s hall shortcut gate opens" % tag, Game.opened.has("s%d_short" % i))
	# 다시 지어도 유지
	await load_area(i)
	_clear_mobs()
	var cut := false
	for c in main.world.get_children():
		if c.get("id") == sid and c.get("solid_when_open") == true and c.cs.disabled and absf((c as Node3D).get("home").y - (-ds * 6.5 - 0.5)) < 1.0:
			cut = true
	ok("%s reload keeps the switch state" % tag, not cut and Game.opened.has(sid))
	Game.opened.clear()
	Game.gear.clear()


# ---------------------------------------------------------------- 스태미나

## 랜턴 단검 · 3단 콤보 · 사거리 성장 · 패리 2회 처형
func test_combat() -> void:
	Game.new_game()
	await load_area(0)
	_clear_mobs()
	await frames(4)
	p.invuln = 0.0
	var k: Kit = main.stage_info[0]["kit"]
	var w0: Vector2 = k.wild_pts[4]
	p.teleport(k.P(w0.x, w0.y, k.ground_y(w0.x, w0.y) + 0.3))
	await frames(10)
	var P: GDScript = p.get_script()
	# ⑥ 사거리 성장
	Game.plants = 0
	var r0 := Game.weapon_reach()
	Game.plants = 4
	var r4 := Game.weapon_reach()
	Game.plants = 8
	var r8 := Game.weapon_reach()
	p.dagger.rebuild()
	var len8: float = p.dagger.length
	Game.plants = 0
	p.dagger.rebuild()
	var len0: float = p.dagger.length
	ok("weapon_reach grows 4% per plant", is_equal_approx(r0, 1.0) and is_equal_approx(r4, 1.16) and is_equal_approx(r8, 1.32), "%.2f %.2f %.2f" % [r0, r4, r8])
	ok("dagger blade grows with reach", len8 > len0 * 1.3, "%.3f -> %.3f" % [len0, len8])
	ok("weapon names are lantern daggers", Game.WEAPONS[3] == "랜턴 단검 · 카바이드" and Game.weapon_name().begins_with("랜턴 단검"))
	# ⑤ 세 타가 서로 다른 판정
	var C: Array = P.COMBO
	ok("combo strikes use different reach/half-angle", C[0]["reach"] != C[1]["reach"] and C[1]["reach"] != C[2]["reach"] and C[0]["half"] != C[1]["half"] and C[1]["half"] != C[2]["half"], "%s" % str(C.map(func(c): return [c["reach"], c["half"], c["hit_at"]])))
	var tot := 0.0
	for c in C:
		tot += float(c["mult"])
	ok("combo total multiplier ~3.95", is_equal_approx(tot, 3.95), "%.2f" % tot)
	# 단검은 평소 꺼져 있다
	await wait(0.5)
	ok("dagger is dark when idle", not p.dagger.is_lit() and p.dagger.core_mat.emission_energy_multiplier == 0.0)
	# 허공 베기 = 희미한 불꽃(25%)
	p.combo = 0
	p.facing = k.ex
	p._do_hit(1.0, 0.5, 1.0, 1.0, false)
	await get_tree().process_frame
	ok("whiff gives a faint glow only", p.dagger.is_lit() and p.dagger._peak <= 0.3, "peak %.2f" % p.dagger._peak)
	await wait(0.4)
	ok("dagger goes dark again", not p.dagger.is_lit())
	# 거리 1.8m 앞의 몹: 1타(짧음)는 못 맞히고 2타(찌르기, 김)는 맞힌다
	var front := p.global_position + k.ex * 1.8
	var e: Node3D = Kit.Enemy.new()
	e.setup(Species.BY_STAGE[0][1], 0, front)
	main.world.add_child(e)
	await frames(3)
	e.set_physics_process(false)
	var hp0: float = e.hp
	p.facing = k.ex
	p.combo = 0
	var c0: Dictionary = C[0]
	p._do_hit(float(c0["reach"]) * p.strike_reach(), c0["half"], c0["mult"], c0["knock"], false)
	var hp1: float = e.hp
	p.combo = 1
	var c1: Dictionary = C[1]
	p._do_hit(float(c1["reach"]) * p.strike_reach(), c1["half"], c1["mult"], c1["knock"], false)
	var hp2: float = e.hp
	ok("strike 1 (sweep) is short, strike 2 (thrust) reaches 1.8m", is_equal_approx(hp1, hp0) and hp2 < hp1, "%.1f %.1f %.1f" % [hp0, hp1, hp2])
	ok("landed hit = full dagger glow", p.dagger._peak >= 0.99, "peak %.2f" % p.dagger._peak)
	# 옆(45°) 1.2m: 1타(넓음)는 맞히고 2타(좁음)는 못 맞힌다
	e.hp = e.max_hp
	var side := (k.ex + k.ez).normalized()
	e.global_position = p.global_position + side * 1.2
	await frames(2)
	var hq: float = e.hp
	p.combo = 1
	p._do_hit(float(c1["reach"]) * p.strike_reach(), c1["half"], c1["mult"], c1["knock"], false)
	var hq1: float = e.hp
	p.combo = 0
	p._do_hit(float(c0["reach"]) * p.strike_reach(), c0["half"], c0["mult"], c0["knock"], false)
	ok("thrust is narrow, sweep is wide", is_equal_approx(hq1, hq) and e.hp < hq1, "%.1f %.1f %.1f" % [hq, hq1, e.hp])
	e.queue_free()
	await wait(0.4)
	# ④ 패리 두 번 → 그로기 → 처형
	var m: Node3D = Kit.Enemy.new()
	m.setup(Species.BY_STAGE[0][0], 0, p.global_position + k.ex * 1.3)
	main.world.add_child(m)
	await frames(3)
	m.set_physics_process(false)
	m.red_attack = false
	p._set_state(P.State.PARRY)
	var r1: bool = m._hit_player(p)
	ok("parry 1 stuns (not executable yet)", r1 and m.parry_stacks == 1 and not m.executable)
	ok("successful parry shortens remaining parry time", p.state_t >= P.PARRY_TIME - 0.11, "state_t %.2f" % p.state_t)
	await wait(0.2)
	p._set_state(P.State.PARRY)
	var r2: bool = m._hit_player(p)
	ok("parry 2 → groggy & executable", r2 and m.executable and m.exec_label.visible and m.exec_label.text.begins_with("처형"))
	p._set_state(P.State.NORMAL)
	await frames(2)
	var pk0 := 0
	for c in main.world.get_children():
		if c.get_script() == Kit.Pickup and c.temporary:
			pk0 += 1
	var ph0 := Game.photons
	Input.action_press("attack")
	await frames(2)
	Input.action_release("attack")
	ok("attack near a groggy mob starts an execution", p.state == P.State.EXECUTE, "state %d" % p.state)
	await wait(0.9)
	var pk1 := 0
	for c in main.world.get_children():
		if c.get_script() == Kit.Pickup and c.temporary:
			pk1 += 1
	var got := pk1 - pk0 + (Game.photons - ph0)
	ok("execution kills instantly with double photons", not m.is_alive() and got == 2 and m.drop_mult == 2, "alive=%s drops=%d" % [str(m.is_alive()), got])
	ok("execution ends back in normal state", p.state == P.State.NORMAL)
	# 몹에게 맞으면 연쇄가 끊긴다
	var m2: Node3D = Kit.Enemy.new()
	m2.setup(Species.BY_STAGE[0][0], 0, p.global_position + k.ex * 1.3)
	main.world.add_child(m2)
	await frames(3)
	m2.set_physics_process(false)
	m2.red_attack = false
	p._set_state(P.State.PARRY)
	m2._hit_player(p)
	p._set_state(P.State.NORMAL)
	p.invuln = 0.0
	Game.hp = 40
	m2._hit_player(p)
	ok("getting hit resets the parry chain", m2.parry_stacks == 0)
	m2.queue_free()
	Game.hp = 40
	await _test_light_props(k)


## 빛 소품: 들판·던전에 놓이고, 베면 깨지고, 들어서 던지면 몹을 맞힌다
func _test_light_props(k: Kit) -> void:
	var props: Array = main.world.get_children().filter(func(c): return c.get_script() == Kit.LightPropS)
	var kinds := {}
	for pr in props:
		kinds[pr.kind] = true
	ok("field has glowing props (bulb/tube/led)", props.size() >= 15 and kinds.size() == 3, "%d props %s" % [props.size(), str(kinds.keys())])
	ok("prop light count is capped", k.prop_lights <= k._prop_light_cap(), "%d" % k.prop_lights)
	# 베면 깨진다
	var led: Node3D = k.light_prop("led", -60.0, 0.0, k.ground_y(-60.0, 0.0))
	var bulb: Node3D = k.light_prop("bulb", -60.0, 1.0, k.ground_y(-60.0, 1.0))
	await frames(2)
	p.teleport(k.P(-61.4, 0.5, k.ground_y(-61.4, 0.5) + 0.3))
	await frames(6)
	p.facing = k.ex
	p.combo = 0
	p._do_hit(1.6, 1.3, 1.0, 4.0, false)
	await frames(2)
	ok("sword breaks LED tufts and bulbs", not is_instance_valid(led) and not is_instance_valid(bulb))
	# 들어서 던지기 → 몹 기절
	var b2: Node3D = k.light_prop("bulb", -60.0, 0.0, k.ground_y(-60.0, 0.0))
	await frames(2)
	p.teleport(k.P(-60.6, 0.0, k.ground_y(-60.6, 0.0) + 0.3))
	await frames(8)
	p._set_state(p.State.NORMAL)
	b2.activate()
	ok("bulb can be lifted", p.carrying == b2 and b2.carried)
	var mob: Node3D = Kit.Enemy.new()
	mob.setup(Species.BY_STAGE[0][1], 0, p.global_position + k.ex * 3.5)
	main.world.add_child(mob)
	await frames(3)
	mob.set_physics_process(false)
	var hp0: float = mob.hp
	p.facing = k.ex
	Input.action_press("attack")
	await frames(2)
	Input.action_release("attack")
	await wait(0.8)
	ok("thrown bulb hits and stuns a mob, then shatters", mob.hp < hp0 and mob.state == 5 and not is_instance_valid(b2) and p.carrying == null, "hp %.1f->%.1f state %d" % [hp0, mob.hp, mob.state])
	mob.queue_free()
	# 던전 방에도 놓인다
	await load_area(Game.DUNGEON_BASE + 1)
	await frames(4)
	var dp: Array = main.world.get_children().filter(func(c): return c.get_script() == Kit.LightPropS)
	ok("dungeon rooms get glowing props", dp.size() >= 12, "%d" % dp.size())


func test_stamina() -> void:
	Game.new_game()
	await load_area(0)
	_clear_mobs()
	p.invuln = 99.0
	p.teleport(main.arrival)
	await frames(10)
	var s0 := Game.stamina
	Input.action_press("roll")
	await frames(2)
	Input.action_release("roll")
	await frames(2)
	ok("roll costs stamina", Game.stamina < s0 - 20.0, "%.0f -> %.0f" % [s0, Game.stamina])
	Game.stamina = 0.0
	Game.exhausted = true
	await wait(0.5)
	Input.action_press("roll")
	await frames(2)
	Input.action_release("roll")
	await frames(2)
	ok("exhausted: cannot roll", p.state != 1, "state %d" % p.state)
	await wait(3.5)
	ok("stamina regenerates and exhaustion clears", Game.stamina > 60.0 and not Game.exhausted, "%.0f" % Game.stamina)
	# 달리기: 구르기 버튼을 길게 누르고 움직이면 빠르고 스태미나가 준다
	# 들판 길 위 넓은 곳에서 길을 따라 달린다
	var sk: Kit = main.stage_info[0]["kit"]
	var w0: Vector2 = sk.wild_pts[4]
	var w1: Vector2 = sk.wild_pts[5]
	p.teleport(sk.P(w0.x, w0.y, sk.ground_y(w0.x, w0.y) + 0.3))
	await frames(10)
	Game.stamina = Game.stamina_max()
	await wait(0.3)
	var x0 := p.global_position
	var tgt := sk.P(w1.x, w1.y, 0.0)
	var sdir := Vector2(tgt.x - x0.x, tgt.z - x0.z).normalized()
	Input.action_press("roll")
	for fi in 84:
		_steer(sdir)
		await get_tree().physics_frame
	var sprint_d := p.global_position.distance_to(x0)
	var st_after := Game.stamina
	Input.action_release("roll")
	_steer(Vector2.ZERO)
	ok("sprint drains stamina", st_after < Game.stamina_max() - 15.0, "%.0f" % st_after)
	ok("sprint is faster than walking", sprint_d > 4.7 * 1.0 * 1.1, "%.1fm in 1.4s" % sprint_d)


# ---------------------------------------------------------------- 던전

func _interact_near(pos: Vector3, r := 3.0) -> bool:
	var best: Node = null
	var bd := r
	for it in get_tree().get_nodes_in_group("interact"):
		var d := (it as Node3D).global_position.distance_to(pos)
		if d < bd and it.call("get_prompt") != "":
			bd = d
			best = it
	if best == null:
		return false
	best.call("activate")
	return true


func _kill_all_near(pos: Vector3, r: float) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if (e as Node3D).global_position.distance_to(pos) < r and e.call("is_alive"):
			e.call("take_hit", 999.0, Vector3.ZERO)


func _dev(kind: String, id := "", near = null) -> Node:
	var best: Node = null
	var bd := 1e9
	for d in _find(Device):
		if d.kind == kind and (id == "" or d.id == id):
			var dist: float = 0.0 if near == null else (d as Node3D).global_position.distance_to(near)
			if dist < bd:
				bd = dist
				best = d
	return best


func _gate_by(id: String) -> Node:
	for g in _find(Gate):
		if g.id == id:
			return g
	return null


func _stand_all(k: Kit, tag: String) -> void:
	var bad := []
	var n := 0
	for b in k.bodies:
		if not is_instance_valid(b):
			continue
		var bs := ((b as Node).get_child(1) as CollisionShape3D).shape as BoxShape3D
		if bs.size.x < 1.2 or bs.size.z < 1.2:
			continue
		var top := (b as Node3D).global_position.y + bs.size.y * 0.5
		var probe := (b as Node3D).global_position + Vector3(0, bs.size.y * 0.5 + 0.3, 0)
		var covered := false
		for o in k.bodies:
			if o == b or not is_instance_valid(o):
				continue
			var os := ((o as Node).get_child(1) as CollisionShape3D).shape as BoxShape3D
			var l: Vector3 = (o as Node3D).global_transform.affine_inverse() * probe
			if absf(l.x) < os.size.x * 0.5 and absf(l.y) < os.size.y * 0.5 + 0.9 and absf(l.z) < os.size.z * 0.5:
				covered = true
				break
		if covered:
			continue
		n += 1
		p.teleport(probe + Vector3(0, 0.3, 0))
		await frames(16)
		if not p.is_on_floor() or p.global_position.y < top - 0.3:
			bad.append("%s y%.1f" % [str((b as Node3D).global_position.snapped(Vector3.ONE)), top])
	ok("%s every floor standable (%d)" % [tag, n], bad.is_empty(), str(bad.slice(0, 6)))


func test_dungeons() -> void:
	var only_d := OS.get_environment("NOX_DUNGEON")
	for d in 8:
		if only_d != "" and int(only_d) != d:
			continue
		Game.new_game()
		Game.photons = 200
		if d == 0:
			await _test_water_temple()
		else:
			await _test_dungeon_generic(d)


func _test_water_temple() -> void:
	await load_area(Game.DUNGEON_BASE + 0)
	ok("water temple loads as its own scene", main.dungeon == 0 and main.stage_info[0] != null)
	_clear_mobs()
	p.invuln = 999.0
	Game.hp = 40
	var k: Kit = main.stage_info[0]["kit"]
	var water: Node = null
	var wl: Node = null
	for c in main.world.get_children():
		if c.get("clean") == true:
			water = c
		elif c.get("levels") != null:
			wl = c
	ok("water starts at the top level", water != null and absf(float(water.level) - 5.5) < 0.1)
	# 바닥 점검은 물을 빼고
	water.lock_level(-20.0, true)
	await _stand_all(k, "water temple")
	water.lock_level(5.5, true)
	# 1) 꼭대기 수위: 1층 서쪽 턱에 서면 떠오른다
	p.teleport(Vector3(-15.0, 0.3, 4.0))
	await wait(2.0)
	ok("deep water floats the player up (swimming)", p.swimming and p.global_position.y > 4.0, "y=%.1f" % p.global_position.y)
	ok("swim up onto the 2F balcony", await _climb_to(Vector3(-6.0, 6.0, -16.0), 10.0), str(p.global_position))
	# 지도
	ok("map chest on the balcony", _interact_near(Vector3(-12.0, 6.0, -16.4)) and Game.dmaps.has("0"))
	# 2) 북쪽 방: 몹 정리 → 빗장 → 낮게
	p.teleport(Vector3(0.0, 6.3, -30.0))
	await wait(0.5)
	_kill_all_near(Vector3(0.0, 6.0, -33.0), 8.0)
	await wait(2.5)
	ok("north room cleared → bars open", Game.opened.has("d0_n2") and _gate_by("d0_n2").cs.disabled)
	_dev("crest", "", Vector3(0, 6, -37.5)).take_hit(1.0, Vector3.ZERO)
	await wait(6.5)
	ok("crest LOW drains the hall", float(water.level) < -6.0, "level %.1f" % float(water.level))
	# 3) 지하: 탑 속 열쇠 1, 동쪽 지하 방 밸브 둘 → 열쇠 2
	p.teleport(Vector3(0.0, -5.7, 8.0))
	await frames(10)
	ok("walk into the tower through its basement door", await _climb_to(Vector3(-1.0, -6.0, -1.0), 10.0), str(p.global_position))
	ok("tower key chest", _interact_near(Vector3(-2.2, -6.0, -2.2)) and Game.dkey(0) == 1)
	p.teleport(Vector3(30.0, -5.7, 8.0))
	await frames(10)
	_dev("valve", "d0_va").take_hit(1.0, Vector3.ZERO)
	await wait(0.5)
	ok("one valve is not enough", not Game.opened.has("d0_be"))
	_dev("valve", "d0_vb").take_hit(1.0, Vector3.ZERO)
	await wait(1.5)
	ok("both valves open the bars", Game.opened.has("d0_be") and _gate_by("d0_be").cs.disabled)
	ok("basement east key chest", _interact_near(Vector3(38.0, -6.0, 4.2)) and Game.dkey(0) == 2)
	# 4) 탑 속 "중간" 문장 → 물이 1층 아래까지, 탑 안에서 떠올라 꼭대기 둘레길로 나온다
	p.teleport(Vector3(1.0, -5.7, 1.0))
	await frames(10)
	_dev("crest", "", Vector3(2, -6, -2)).take_hit(1.0, Vector3.ZERO)
	await wait(4.0)
	ok("crest MID raises water to the 1st floor", absf(float(water.level) + 0.5) < 0.1, "level %.1f" % float(water.level))
	ok("float up inside the tower and climb onto its rim", await _climb_to(Vector3(0.0, 0.0, -3.6), 10.0), str(p.global_position))
	ok("cross the bridge to the west ledge", await _climb_to(Vector3(-14.0, 0.0, 0.0), 10.0), str(p.global_position))
	# 5) 1층 서쪽 방: 작은 열쇠 → 중간 보스 → 보스 열쇠
	p.teleport(Vector3(-16.0, 0.3, -10.0))
	await frames(10)
	var opened_w := _interact_near(Vector3(-18.3, 0.0, -10.0))
	await wait(1.5)
	ok("small key opens the west door", opened_w and _gate_by("d0_w1").cs.disabled and Game.dkey(0) == 1)
	ok("walk into the shadow room", await _climb_to(Vector3(-30.0, 0.0, -10.0), 10.0), str(p.global_position))
	_kill_all_near(Vector3(-33.0, 0.0, -12.0), 10.0)
	await wait(2.5)
	ok("mini boss down → bars open", Game.opened.has("d0_w1c"))
	ok("boss key chest", _interact_near(Vector3(-38.0, 0.0, -17.2)) and Game.has_bkey(0))
	# 6) 1층 동쪽 방: 열쇠 2 → "높게" 문장
	p.teleport(Vector3(16.0, 0.3, -8.0))
	await frames(10)
	var opened_e := _interact_near(Vector3(18.3, 0.0, -8.0))
	await wait(1.5)
	ok("second key opens the east door", opened_e and _gate_by("d0_e1").cs.disabled and Game.dkey(0) == 0)
	p.teleport(Vector3(34.0, 0.3, -10.0))
	await frames(10)
	_dev("crest", "", Vector3(37, 0, -13)).take_hit(1.0, Vector3.ZERO)
	await wait(5.0)
	ok("crest HIGH fills the hall again", absf(float(water.level) - 5.5) < 0.1)
	# 7) 뜨는 발판이 물을 따라 올라와 있다 → 숨은 칸
	var raft: Node3D = null
	for c in main.world.get_children():
		if c.get("tide") != null:
			raft = c
	ok("raft rides the water level", raft != null and raft.global_position.y > 5.0, "y=%.1f" % (raft.global_position.y if raft else -99.0))
	# 8) 2층 동쪽 발코니 → 보스 문 → 보스 구역
	p.teleport(Vector3(21.0, 6.3, 0.0))
	await frames(10)
	var opened_b := _interact_near(Vector3(24.0, 6.0, 0.0))
	await wait(1.5)
	ok("boss key opens the boss door", opened_b and _gate_by("d0_boss").cs.disabled)
	ok("walk into the boss room", await _climb_to(Vector3(56.0, 6.0, 0.0), 14.0), str(p.global_position))
	await wait(0.5)
	ok("boss wakes inside the dungeon", main.active_boss != null)
	await wait(3.5)
	main._clear_boss()
	# 9) 던전에서 쓰러지면 던전 입구에서 다시 시작
	main._on_player_died(p.global_position)
	await wait(3.5)
	ok("death in a dungeon respawns at the dungeon entrance", Game.respawn_area == Game.DUNGEON_BASE and p.global_position.distance_to(main.arrival) < 1.5, "area %d pos %s" % [Game.respawn_area, str(p.global_position)])
	# 10) 다시 지어도 수위·열쇠·문 상태가 남는다
	Game.save_game()
	await load_area(Game.DUNGEON_BASE + 0, "continue")
	await wait(0.5)
	for c in main.world.get_children():
		if c.get("clean") == true:
			water = c
	ok("reload keeps the water level", absf(float(water.level) - 5.5) < 0.2 and Game.has_bkey(0) and _gate_by("d0_boss").cs.disabled)
	# 11) 나가는 문 → 구역의 발전소 문 앞
	_interact_near(Vector3(-46.0, 0.0, -2.5))
	await wait(2.5)
	ok("exit returns to the stage at the plant door", main.area == 0 and main.dungeon < 0 and p.global_position.x > 200.0, str(p.global_position))
	_interact_near(p.global_position + Vector3(2.0, 0, 0), 4.0)
	await wait(2.5)
	ok("plant door leads back into the dungeon", main.dungeon == 0)


## 던전마다 Dungeons가 돌려주는 풀이(solution)를 그대로 따라가 본다.
## 단계: tp 위치 / climb 위치 초 / hit 종류 근처 / int 근처(상호작용 후 1.5초) / kill 근처 반경 / wait 초 /
##       expect opened id · key n · bkey · above y · boss · gate_open id · gear id
func _test_dungeon_generic(d: int) -> void:
	await load_area(Game.DUNGEON_BASE + d)
	var tag := "D%d" % (d + 1)
	ok("%s loads (%s)" % [tag, Dungeons.TITLES[d]], main.dungeon == d and main.stage_info[d] != null)
	_clear_mobs()
	p.invuln = 999.0
	Game.hp = 40
	var k: Kit = main.stage_info[d]["kit"]
	await _stand_all(k, tag)
	var sol: Array = main.get_meta("solution", [])
	ok("%s has a scripted solution" % tag, sol.size() > 5)
	var step := 0
	var si := 0
	var total := 0
	while si < sol.size():
		var st: Array = sol[si]
		si += 1
		step += 1
		total += 1
		var a: String = st[0]
		Game.hp = 40
		p.invuln = 999.0
		if OS.get_environment("NOX_TRACE") != "":
			print("  step %d %s at %s hp %d" % [step, a, str(p.global_position.snapped(Vector3.ONE * 0.1)), Game.hp])
		var good := true
		var note := ""
		match a:
			"tp":
				p.teleport(st[1] + Vector3(0, 0.3, 0))
				await frames(12)
			"climb":
				good = await _climb_to(st[1], float(st[2]) if st.size() > 2 else 10.0)
				note = str(p.global_position.snapped(Vector3.ONE * 0.1))
			"hit":
				var dv := _dev(st[1], "", st[2])
				good = dv != null and (dv as Node3D).global_position.distance_to(st[2]) < 3.0
				if good:
					dv.take_hit(1.0, Vector3.ZERO)
				await wait(0.4)
			"int":
				good = _interact_near(st[1])
				await wait(1.5)
			"kill":
				_kill_all_near(st[1], float(st[2]))
				await wait(2.5)
			"wait":
				await wait(float(st[1]))
			"leap":
				# 목표 쪽으로 달리다가 발판 끝(st[2])에서 뛴다
				var t := 0.0
				var jumped := false
				while t < 8.0:
					await get_tree().physics_frame
					t += 1.0 / 60.0
					var dv := Vector2(st[1].x - p.global_position.x, st[1].z - p.global_position.z)
					_steer(dv.normalized() if dv.length() > 0.3 else Vector2.ZERO)
					if not jumped and Vector2(st[2].x - p.global_position.x, st[2].z - p.global_position.z).length() < 0.7 and p.is_on_floor():
						jumped = true
						print("LEAP at ", p.global_position, " vel ", p.velocity, " push_zone? state ", p.state)
						Input.action_press("jump")
						await get_tree().physics_frame
						Input.action_release("jump")
					if jumped and int(t * 60.0) % 5 == 0:
						print("  air ", p.global_position.snapped(Vector3.ONE * 0.1), " v ", p.velocity.snapped(Vector3.ONE * 0.1), " st ", p.state)
					if jumped and p.is_on_floor() and dv.length() < 1.5:
						break
					if p.global_position.y < float(st[1].y) - 3.0:
						break
				_steer(Vector2.ZERO)
				good = absf(p.global_position.y - float(st[1].y)) < 0.6 and Vector2(st[1].x - p.global_position.x, st[1].z - p.global_position.z).length() < 2.5
				note = str(p.global_position.snapped(Vector3.ONE * 0.1))
			"ride_to":
				# 가로로 오가는 발판: st[1] 쪽 끝에 왔을 때 올라타고, 반대쪽 끝에 닿으면 st[2]로 걸어 내린다
				var lf: Node3D = null
				var ld := 1e9
				for c in main.world.get_children():
					if c.get("mode") != null and c.get("travel") != null:
						var dd2: float = (c as Node3D).global_position.distance_to(st[1])
						if dd2 < ld:
							ld = dd2
							lf = c
				good = lf != null and ld < 8.0
				if good:
					var par := lf.get_parent() as Node3D
					var ea: Vector3 = par.to_global(lf.get("a"))
					var eb: Vector3 = par.to_global(lf.get("b"))
					var near_end := ea if ea.distance_to(st[1]) < eb.distance_to(st[1]) else eb
					var far_end := eb if near_end == ea else ea
					var tt := 0.0
					while tt < float(st[3]) and lf.global_position.distance_to(near_end) > 0.35:
						await get_tree().physics_frame
						tt += 1.0 / 60.0
					p.teleport(lf.global_position + Vector3(0, 0.6, 0))
					tt = 0.0
					while tt < float(st[3]) and lf.global_position.distance_to(far_end) > 0.35:
						await get_tree().physics_frame
						tt += 1.0 / 60.0
					good = await _climb_to(st[2], 4.0)
				note = str(p.global_position.snapped(Vector3.ONE * 0.1))
			"into":
				var ti := 0.0
				while ti < float(st[2]):
					await get_tree().physics_frame
					ti += 1.0 / 60.0
					var di := Vector2(st[1].x - p.global_position.x, st[1].z - p.global_position.z)
					_steer(di.normalized() if di.length() > 0.3 else Vector2.ZERO)
				_steer(Vector2.ZERO)
			"flip":
				var cr := _dev("crest", "", p.global_position)
				good = cr != null and (cr as Node3D).global_position.distance_to(p.global_position) < 4.0
				if good:
					var was := Game.opened.has("d7_flip")
					cr.take_hit(1.0, Vector3.ZERO)
					await wait(2.5)
					p = main.player
					p.invuln = 999.0
					_clear_mobs()
					good = Game.opened.has("d7_flip") != was and main.dungeon == d
					sol = main.get_meta("solution", [])
					si = 0
				note = "flip=%s" % str(Game.opened.has("d7_flip"))
			"ride":
				# 가장 가까운 승강기에 올라타서 기다린 뒤 목표 높이에 닿았는지
				var best: Node3D = null
				var bd := 1e9
				for c in main.world.get_children():
					if c.get("mode") != null and c.get("travel") != null:
						var dd: float = (c as Node3D).global_position.distance_to(st[1])
						if dd < bd:
							bd = dd
							best = c
				var waited := 0.0
				var want_y: float = float(st[2])
				good = best != null and bd < 12.0
				if good:
					p.teleport(best.global_position + Vector3(0, 0.8, 0))
					while waited < float(st[3]):
						await wait(0.25)
						waited += 0.25
						if best.get("mode") == "loop" and p.global_position.distance_to(best.global_position) > 2.5 and absf(p.global_position.y - want_y) > 1.0:
							p.teleport(best.global_position + Vector3(0, 0.8, 0))
						if absf(p.global_position.y - want_y) < 1.0 and absf(best.global_position.y + 0.25 - want_y) < 0.4:
							break
					good = absf(p.global_position.y - want_y) < 1.2
				note = "y=%.1f" % p.global_position.y
			"expect":
				match str(st[1]):
					"opened": good = Game.opened.has(str(st[2]))
					"key": good = Game.dkey(d) == int(st[2])
					"bkey": good = Game.has_bkey(d)
					"above":
						# 올라가는 중일 수 있으니 잠깐 기다려 본다
						var tw := 0.0
						while tw < 9.0 and p.global_position.y <= float(st[2]):
							await get_tree().physics_frame
							tw += 1.0 / 60.0
						good = p.global_position.y > float(st[2])
					"boss": good = main.active_boss != null
					"gate_open":
						var g := _gate_by(str(st[2]))
						good = g != null and g.cs.disabled
					"gear": good = Game.gear.has(str(st[2]))
					"map": good = Game.dmaps.has(str(d))
				note = "y=%.1f keys=%d" % [p.global_position.y, Game.dkey(d)]
		if not good:
			var dq := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 0.5, 0), p.global_position + Vector3(0, -3, 0), 1)
			dq.exclude = [p.get_rid()]
			var dh: Dictionary = main.world.get_world_3d().direct_space_state.intersect_ray(dq)
			if not dh.is_empty():
				var dc: Node = dh["collider"]
				var dshape := ""
				for ch in dc.get_children():
					if ch is CollisionShape3D:
						dshape = str((ch as CollisionShape3D).shape)
						if (ch as CollisionShape3D).shape is BoxShape3D:
							dshape += str(((ch as CollisionShape3D).shape as BoxShape3D).size)
				print("    standing on ", dc, " at ", (dc as Node3D).global_position, " ", dshape, " parent ", dc.get_parent())
			for bm in _find(Kit.Beam):
				print("  beam ", bm.global_position.snapped(Vector3.ONE * 0.1), " path ", bm.path)
				if bm.path.size() >= 2:
					var pa: Vector3 = bm.path[bm.path.size() - 2]
					var pb: Vector3 = bm.path[bm.path.size() - 1]
					var qq := PhysicsRayQueryParameters3D.create(pa, pb + (pb - pa).normalized() * 0.5, 1)
					var hh: Dictionary = main.world.get_world_3d().direct_space_state.intersect_ray(qq)
					if not hh.is_empty():
						var co: Node = hh["collider"]
						print("    blocked by ", co, " ", co.get_parent(), " at ", (co as Node3D).global_position, " script ", co.get_script())
						for ch2 in co.get_children():
							if ch2 is CollisionShape3D and (ch2 as CollisionShape3D).shape is BoxShape3D:
								print("      box ", ((ch2 as CollisionShape3D).shape as BoxShape3D).size, " rot ", (co as Node3D).global_rotation)
			ok("%s step %d %s %s" % [tag, step, a, str(st.slice(1))], false, note)
			return
	ok("%s full playthrough (%d steps) reaches the boss" % [tag, total], main.active_boss != null)
	main._clear_boss()
