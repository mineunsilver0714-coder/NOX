extends Node
## 화면 점검: 허브(현황판·게이트), 구역 도착 발판, 들판 기믹
var main: Node
var out := "/home/claude/gtest/v3/"


func snap(name: String) -> void:
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + name + ".png")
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


func _ready() -> void:
	if OS.get_environment("NOX_OLD") != "":
		PixelTex.S = 1
		TileTex.enabled = false
		out = "/home/claude/gtest/old/"
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(1280, 720)
	Game.new_game()
	Game.scene_host = self
	Game.plant_active[0] = true
	Game.plant_active[3] = true
	Game.plants = 2
	Game.came_from = 3
	await load_area(-1)
	main.player.teleport(Vector3(0, 0.2, 2.0))
	main.player.invuln = 0.0
	await snap("hub_center")
	main.player.teleport(Vector3(-5.0, 0.2, -5.0))
	await snap("hub_gates")
	for st in [1, 5, 7]:
		await load_area(st)
		main.player.invuln = 0.0
		await snap("stage%d_arrival" % (st + 1))
		var k: Kit = main.stage_info[st]["kit"]
		var wp: Array[Vector2] = k.wild_pts
		var mid: Vector2 = wp[3]
		main.player.teleport(k.P(mid.x, mid.y, 0.3))
		await snap("stage%d_field" % (st + 1))
	get_tree().quit()


func host_travel(_t: int) -> void:
	pass
