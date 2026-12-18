extends Node
## 1구역(수력) 확장 점검 촬영: 홀, 댐 마루 광장, 숨은 턱길(디더), 배수 갱도 바닥, 보스 구역 가장자리.
var main: Node
var out := "/home/claude/gtest/hydro/"


func shot(name: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + name + ".png")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(1280, 720)
	Game.new_game()
	Game.scene_host = self
	Game.pending_start = "travel"
	Game.photons = 30
	main = load(Game.scene_for(0)).instantiate()
	add_child(main)
	for f in 8:
		await get_tree().process_frame
	main.hud._title_t = 0.05
	var p = main.player
	p.invuln = 999.0
	var k: Kit = main.stage_info[0]["kit"]
	var spots := [["hall", k.P(16, 2, 0.3)], ["plaza1", k.P(45, 6, 3.3)], ["ledge", k.P(44, 13.5, 3.3)],
		["tier5", k.P(57, 21, -9.7)], ["bottom", k.P(98, 20, -17.2)], ["arena_edge", k.P(101, 9, 3.3)], ["landing", k.P(104, 15.5, 3.3)]]
	for s in spots:
		if s[0] == "bottom":
			Game.opened["s0_valve"] = true
			PuzzleLink.fire("s0_valve", 1)
			await get_tree().create_timer(4.0).timeout
		p.teleport(s[1])
		await get_tree().create_timer(1.6).timeout
		await shot(s[0])
	print("hydro shots done")
	get_tree().quit()
