extends Node
var main: Node
func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	Game.new_game()
	Game.scene_host = self
	Game.pending_start = "travel"
	main = load(Game.scene_for(-1)).instantiate()
	add_child(main)
	for f in 8:
		await get_tree().process_frame
	main.hud._title_t = 0.05
	var a := TAU * (5 + 0.5) / 8.0
	var d := Vector3(cos(a), 0, sin(a))
	for s in [["hub_edge", d * 8.5 + Vector3(0, 0.3, 0)], ["hub_room", d * 17.2 + Vector3(0, -4.7, 0)]]:
		main.player.teleport(s[1])
		await get_tree().create_timer(1.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/home/claude/gtest/%s.png" % s[0])
	print("hub shots done")
	get_tree().quit()
