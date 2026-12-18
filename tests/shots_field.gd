extends Node
## 들판 점검 촬영. NOX_SHOT_STAGE (0~7), 들판 길 점 몇 곳에서 찍는다 → /home/claude/gtest/fd_<st>_<i>.png
var main: Node


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	Game.new_game()
	Game.scene_host = self
	Game.pending_start = "travel"
	if OS.get_environment("NOX_SAT") != "":
		Game.settings["saturation"] = float(OS.get_environment("NOX_SAT"))
		Game.settings["contrast"] = float(OS.get_environment("NOX_CON"))
	if OS.get_environment("NOX_PIXEL") != "":
		Game.settings["pixel"] = int(OS.get_environment("NOX_PIXEL"))
	var st := int(OS.get_environment("NOX_SHOT_STAGE")) if OS.get_environment("NOX_SHOT_STAGE") != "" else 0
	Game.current_area = st
	main = load(Game.scene_for(st)).instantiate()
	add_child(main)
	for f in 8:
		await get_tree().process_frame
	main.hud._title_t = 0.05
	main.player.invuln = 999.0
	var k: Kit = main.stage_info[st]["kit"]
	var pts: Array[Vector2] = k.wild_pts
	var picks := [2, int(pts.size() * 0.4), int(pts.size() * 0.7)]
	var i := 0
	for idx in picks:
		var w: Vector2 = pts[idx]
		main.player.teleport(k.P(w.x, w.y, k.ground_y(w.x, w.y) + 0.4))
		await get_tree().create_timer(1.8).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/home/claude/gtest/fd_%d_%d_p%s.png" % [st, i, OS.get_environment("NOX_PIXEL") + OS.get_environment("NOX_SAT")])
		i += 1
	print("field shots done")
	get_tree().quit()
