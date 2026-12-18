extends Node
## 화면 점검용 스크린샷: 타이틀, 허브, 각 스테이지, 보스, 메뉴

var main: Node
var p: CharacterBody3D
var out := "/home/claude/gtest/v2/"


func wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, true, true).timeout


func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + name + ".png")
	print("shot ", name)


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(1280, 720)
	var mode := "game"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			mode = a.substr(7)
	if mode == "title":
		Game.pending_start = ""
		main = load("res://main.tscn").instantiate()
		add_child(main)
		await wait(3.0)
		await snap("00_title")
		var ev := InputEventKey.new()
		ev.keycode = KEY_ENTER
		ev.pressed = true
		Input.parse_input_event(ev)
		await wait(1.0)
		await snap("01_title_menu")
		get_tree().quit()
		return
	Game.new_game()
	Game.pending_start = "new"
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await wait(4.0)
	p = main.player
	if mode == "wilds":
		main.hud._title_t = 0.05
		for st in [0, 2, 5]:
			var kw: Kit = main.stage_info[st]["kit"]
			var wp: Array[Vector2] = kw.wild_pts
			var mid: Vector2 = wp[wp.size() / 2]
			p.teleport(kw.P(mid.x, mid.y, 0.3))
			for i in 8:
				await get_tree().process_frame
			await snap("70_wilds_%d" % st)
		main.menu.call("open_pause")
		for i in 3:
			await get_tree().process_frame
		await snap("71_map_big")
		get_tree().quit()
		return
	if mode == "marks":
		main.hud._title_t = 0.05
		var k2: Kit = main.stage_info[2]["kit"]
		var tl: Array = k2.tier_pos
		p.teleport(k2.P(tl[2].x, tl[2].y, -1.5 * 3 + 0.6))
		for i in 6:
			await get_tree().process_frame
		await snap("60_marks_wind_tier4")
		var k0: Kit = main.stage_info[0]["kit"]
		p.teleport(k0.P(26.0, 0.0, 0.5))
		for i in 6:
			await get_tree().process_frame
		var best: Node3D = null
		for e in get_tree().get_nodes_in_group("enemies"):
			if best == null or e.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position):
				best = e
		for red in [false, true]:
			best.set_physics_process(false)
			var a: Dictionary = best.data["attacks"][0].duplicate()
			a["red"] = 1.0 if red else 0.0
			var to: Vector3 = (p.global_position - best.global_position)
			to.y = 0
			best._begin_windup(a, to.normalized(), p.global_position)
			best.state_t = best._wind_time() * 0.85
			best._windup_tick(p, to.normalized())
			best._animate(0.016)
			for i in 3:
				await get_tree().process_frame
			await snap("61_windup_red" if red else "61_windup_white")
		get_tree().quit()
		return
	if mode == "menu":
		main.hud._title_t = 0.05
		for i in [0, 1, 5]:
			Game.plant_active[i] = true
			Game.boss_defeated[i] = true
		Game.boss_defeated[2] = true
		Game.pages[0] = true
		Game.pages[8] = true
		Game.plants = 3
		var kg: Kit = main.stage_info[5]["kit"]
		p.teleport(kg.P(14.0, 0.0, 0.5))
		await wait(3.0)
		await snap("50_geo_after_fix")
		main.menu.call("open_pause")
		await wait(0.5)
		await snap("40_pause_map")
		main.menu.call("_show_tab", "설정")
		await wait(0.5)
		await snap("41_settings")
		main.menu.call("_show_tab", "일지")
		await wait(0.5)
		await snap("42_journal")
		get_tree().quit()
		return
	Game.max_hp = 40
	Game.hp = 40
	await snap("02_hub_start")
	for i in 8:
		var k: Kit = main.stage_info[i]["kit"]
		p.teleport(k.P(14.0, 0.0, 0.5))
		await wait(1.5)
		await snap("1%d_stage_%s" % [i, WorldData.PLANTS[i]["key"]])
		var tl: Array = k.tier_pos
		p.teleport(k.P(tl[4].x, tl[4].y, -1.5 * 5 + 0.6))
		await wait(1.2)
		await snap("1%d_stage_%s_deep6" % [i, WorldData.PLANTS[i]["key"]])
	for i in [0, 3, 7]:
		var info: Dictionary = main.stage_info[i]
		var k2: Kit = info["kit"]
		p.teleport(info["arena"] + k2.ex * 4.0 + Vector3(0, 0.5, 0))
		await wait(4.5)
		await snap("2%d_boss_%s" % [i, WorldData.PLANTS[i]["key"]])
		await wait(1.3)
		await snap("2%d_boss_%s_b" % [i, WorldData.PLANTS[i]["key"]])
		main._clear_boss()
		p.teleport(main.HUB_SPAWN)
		await wait(0.5)
	# 발전소 넷을 켠 허브 (채도 절반)
	for i in 4:
		Game.boss_defeated[i] = true
		Game.photons += 300
		main._plant_action(i)
		await wait(5.5)
	p.teleport(main.HUB_SPAWN)
	await wait(2.0)
	await snap("30_hub_4plants")
	var k0: Kit = main.stage_info[0]["kit"]
	p.teleport(k0.P(20.0, 0.0, 0.5))
	await wait(1.5)
	await snap("31_stage0_lit")
	main.menu.call("open_pause")
	await wait(0.5)
	await snap("40_pause_map")
	main.menu.call("_show_tab", "설정")
	await wait(0.3)
	await snap("41_settings")
	main.menu.call("_show_tab", "일지")
	await wait(0.3)
	await snap("42_journal")
	get_tree().quit()
