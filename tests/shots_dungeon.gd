extends Node
## 던전 점검 촬영. NOX_SHOT_DUNGEON (기본 0), NOX_SHOT_SPOTS = "x,y,z;x,y,z;..." 없으면 기본 지점
var main: Node


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	Game.new_game()
	Game.scene_host = self
	Game.pending_start = "travel"
	if OS.get_environment("NOX_PIXEL") != "":
		Game.settings["pixel"] = int(OS.get_environment("NOX_PIXEL"))
	var d := int(OS.get_environment("NOX_SHOT_DUNGEON")) if OS.get_environment("NOX_SHOT_DUNGEON") != "" else 0
	main = load(Game.scene_for(Game.DUNGEON_BASE + d)).instantiate()
	add_child(main)
	for f in 8:
		await get_tree().process_frame
	main.hud._title_t = 0.05
	main.player.invuln = 999.0
	var spots := []
	var env := OS.get_environment("NOX_SHOT_SPOTS")
	for part in env.split(";", false):
		var v := part.split(",")
		spots.append(Vector3(float(v[0]), float(v[1]), float(v[2])))
	var i := 0
	for s in spots:
		main.player.teleport(s)
		await get_tree().create_timer(1.8).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/home/claude/gtest/dg_%d_%d_p%s.png" % [d, i, OS.get_environment("NOX_PIXEL")])
		i += 1
	print("dungeon shots done")
	get_tree().quit()
