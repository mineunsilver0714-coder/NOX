extends Node
## 랜턴 단검 점검 촬영 → /home/claude/gtest/dag_<i>.png (플레이어 주변 확대)
var main: Node


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	Game.new_game()
	Game.scene_host = self
	Game.pending_start = "travel"
	Game.plants = int(OS.get_environment("NOX_PLANTS")) if OS.get_environment("NOX_PLANTS") != "" else 0
	Game.current_area = 0
	main = load(Game.scene_for(0)).instantiate()
	add_child(main)
	for f in 8:
		await get_tree().process_frame
	main.hud._title_t = 0.05
	var p = main.player
	p.invuln = 0.0
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	var k: Kit = main.stage_info[0]["kit"]
	var w: Vector2 = k.wild_pts[6]
	p.teleport(k.P(w.x, w.y, k.ground_y(w.x, w.y) + 0.3))
	await get_tree().create_timer(1.5).timeout
	p.dagger.rebuild()
	p.set_physics_process(false)
	var shots := [["idle", 0, 0.0, false], ["idle_lit", 0, 0.0, true], ["sweep", 0, 0.12, true], ["thrust", 1, 0.1, true], ["spin", 2, 0.25, true]]
	var i := 0
	for sh in shots:
		p.facing = Vector3(1, 0, 0)
		if sh[0].begins_with("idle"):
			p._set_state(p.State.NORMAL)
		else:
			p.combo = sh[1]
			p._set_state(p.State.ATTACK)
			p.state_t = sh[2]
		p._animate(0.016)
		await get_tree().process_frame
		await get_tree().process_frame
		p.state_t = sh[2]
		p._animate(0.0)
		if sh[3]:
			p._weapon_flash(1.0, 0.0)
		p.dagger._dur = 5.0
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var cam := get_viewport().get_camera_3d()
		var c := cam.unproject_position(p.global_position + Vector3(0, 0.6, 0))
		var r := Rect2i(int(c.x) - 100, int(c.y) - 75, 200, 150).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
		var crop := img.get_region(r)
		crop.resize(640, 480, Image.INTERPOLATE_NEAREST)
		crop.save_png("/home/claude/gtest/dag_%d_%s.png" % [Game.plants, sh[0]])
		i += 1
	print("dagger shots done")
	get_tree().quit()
