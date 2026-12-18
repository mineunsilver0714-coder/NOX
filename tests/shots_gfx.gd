extends Node
## 그래픽 점검용 스크린샷 (HUD 숨김): 허브, 구역별 도착 발판·들판·몹·발전소 탑·보스, 조명 반응
## 사용: godot --rendering-driver vulkan res://tests/shots_gfx.tscn -- --out=/path/ --areas=1,5,7 --boss=1
var main: Node
var out := "/home/claude/gtest/gfx/"
var areas: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7]
var boss_area := 1
var quick := false


func snap(name: String, settle := 6) -> void:
	for i in settle:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out + name + ".png")
	# 주인공 주변 확대
	if main != null and main.player != null and main.camera != null:
		var sp: Vector2 = main.camera.unproject_position(main.player.global_position + Vector3(0, 0.8, 0))
		var r := Rect2i(int(sp.x) - 160, int(sp.y) - 110, 320, 220)
		r = r.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
		if r.size.x > 32 and r.size.y > 32:
			var c := img.get_region(r)
			c.resize(c.get_width() * 3, c.get_height() * 3, Image.INTERPOLATE_NEAREST)
			c.save_png(out + name + "_zoom.png")
	print("shot ", name)


func load_area(i: int) -> void:
	if main != null:
		main.queue_free()
		await get_tree().process_frame
	Game.pending_start = "travel"
	main = load(Game.scene_for(i)).instantiate()
	add_child(main)
	for f in 6:
		await get_tree().process_frame
	main.hud._title_t = 0.05
	main.hud.visible = false
	# 그래픽 생성 대기열이 있으면 끝까지 처리 (없으면 무시)
	if ClassDB.class_exists("ArtQueue") or ResourceLoader.exists("res://scripts/art_queue.gd"):
		var q = load("res://scripts/art_queue.gd")
		if q != null and q.has_method("flush"):
			q.call("flush")
	for f in 20:
		await get_tree().process_frame


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--areas="):
			areas.clear()
			for s in a.substr(8).split(","):
				areas.append(int(s))
		elif a.begins_with("--boss="):
			boss_area = int(a.substr(7))
		elif a == "--quick":
			quick = true
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(1280, 720)
	Game.new_game()
	Game.scene_host = self
	Game.plant_active[0] = true
	Game.plant_active[3] = true
	Game.plants = 2
	Game.came_from = 3
	seed(1234)
	await load_area(-1)
	main.player.teleport(Vector3(0, 0.2, 2.0))
	main.player.invuln = 0.0
	await snap("hub_center")
	main.player.teleport(Vector3(6.0, 0.2, 1.2))
	await snap("hub_gate")
	main.player.teleport(Vector3(-3.6, 0.2, -1.4))
	await snap("hub_bulb")
	for st in areas:
		seed(4321 + st)
		await load_area(st)
		main.player.invuln = 0.0
		var k: Kit = main.stage_info[st]["kit"]
		await snap("s%d_arrival" % (st + 1))
		var wp: Array[Vector2] = k.wild_pts
		var mid: Vector2 = wp[3]
		main.player.teleport(k.P(mid.x, mid.y, 0.3))
		await snap("s%d_field" % (st + 1))
		if quick:
			continue
		# 가까운 몹 셋을 주인공 앞에 세운다 (움직이지 않게)
		var pp: Vector3 = k.P(-40.0, 0.0, 0.3)
		var mid2: Vector2 = wp[wp.size() / 2]
		pp = k.P(mid2.x, mid2.y, 0.2)
		main.player.teleport(pp)
		var n := 0
		for e in get_tree().get_nodes_in_group("enemies"):
			if n >= 3:
				break
			(e as Node).set_physics_process(false)
			(e as Node3D).global_position = pp + Vector3(-1.8 + n * 1.8, 0.1, -1.6 + (n % 2) * 0.4)
			e.call("_animate", 0.016)
			n += 1
		await snap("s%d_mobs" % (st + 1))
		# 발전소 탑 (가동된 모습)
		var info: Dictionary = main.stage_info[st]
		main.player.teleport(info["tower"] + k.ex * -3.5 + Vector3(0, 0.3, 0))
		await snap("s%d_tower_off" % (st + 1))
		main._light_stage(st, true)
		main.return_portal.visible = true
		await snap("s%d_tower_on" % (st + 1))
		main._light_stage(st, false)
		if st == boss_area:
			var ar: Vector3 = info["arena"]
			main.player.teleport(ar + k.ex * -4.0 + Vector3(0, 0.3, 0))
			main._spawn_boss(st)
			for f in 120:
				await get_tree().process_frame
			await snap("s%d_boss" % (st + 1), 2)
	# 조명 반응: 어두운 곁길 벽 옆에서 공격 섬광
	seed(99)
	await load_area(boss_area)
	var k2: Kit = main.stage_info[boss_area]["kit"]
	var tl: Array = k2.tier_pos
	main.player.teleport(k2.P(tl[1].x, tl[1].y, -1.5 * 2 + 0.3))
	await snap("light_dark")
	main.player.flash.visible = true
	main.player.flash.light_energy = 3.0
	main.player.flash.omni_range = 6.0
	main.player.flash.light_color = Color(1.0, 0.85, 0.6)
	main.player.flash.position = Vector3(1.2, 0.8, 0.6)
	await snap("light_flash", 3)
	get_tree().quit()


func host_travel(_t: int) -> void:
	pass
