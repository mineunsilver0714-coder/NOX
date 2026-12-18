extends Node
## 일시정지 메뉴 촬영 → /home/claude/gtest/menu_<tab>.png
var main: Node


func _ready() -> void:
	get_window().size = Vector2i(int(OS.get_environment("NOX_W")) if OS.get_environment("NOX_W") != "" else 1280, int(OS.get_environment("NOX_H")) if OS.get_environment("NOX_H") != "" else 720)
	Game.new_game()
	Game.scene_host = self
	Game.pending_start = "travel"
	Game.current_area = 0
	main = load(Game.scene_for(0)).instantiate()
	add_child(main)
	for f in 30:
		await get_tree().process_frame
	var menu = main.get("menu")
	if menu == null:
		for c in main.get_children():
			if c.has_method("open_pause"):
				menu = c
	menu.call("open_pause")
	for tab in ["지도", "설정"]:
		menu.call("_show_tab", tab)
		for f in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/home/claude/gtest/menu_%s_%s.png" % [tab, OS.get_environment("NOX_H")])
	print("menu shots done")
	get_tree().quit()
