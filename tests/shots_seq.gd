extends Node
## 연속 프레임 촬영 (깜빡임 점검): NOX_SEQ_MOVE=1 이면 플레이어가 천천히 걷는다
var main: Node


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	Game.new_game()
	Game.scene_host = self
	Game.pending_start = "travel"
	Game.settings["pixel"] = int(OS.get_environment("NOX_PIXEL")) if OS.get_environment("NOX_PIXEL") != "" else 0
	Game.settings["shadows"] = OS.get_environment("NOX_SHADOW") == "1"
	main = load(Game.scene_for(Game.DUNGEON_BASE + 1)).instantiate()
	add_child(main)
	for f in 10:
		await get_tree().process_frame
	main.hud._title_t = 0.05
	main.player.invuln = 999.0
	main.player.teleport(Vector3(-36, 0.3, 2))
	await get_tree().create_timer(2.5).timeout
	var mv := OS.get_environment("NOX_SEQ_MOVE") == "1"
	for i in 24:
		if mv:
			main.player.global_position += Vector3(0.06, 0, 0.02)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/seq/f_%02d.png" % i)
	Input.action_release("move_right")
	print("seq done")
	get_tree().quit()
