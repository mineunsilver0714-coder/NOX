extends Node
## 보스전 연출 점검: 봉쇄·등장·포효, 2페이즈(검은 구), 처치 뒤 광자 쏟아짐. 구역은 NOX_SHOT_AREA (기본 2).
var main: Node
var out := "/home/claude/gtest/boss/"


func shot(name: String) -> void:
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + name + ".png")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(1280, 720)
	Game.new_game()
	Game.scene_host = self
	Game.pending_start = "travel"
	Game.photons = 20
	var ar := int(OS.get_environment("NOX_SHOT_AREA")) if OS.get_environment("NOX_SHOT_AREA") != "" else 2
	main = load(Game.scene_for(ar)).instantiate()
	add_child(main)
	for f in 8:
		await get_tree().process_frame
	main.hud._title_t = 0.05
	var p = main.player
	p.invuln = 999.0
	var info: Dictionary = main.stage_info[ar]
	var k: Kit = info["kit"]
	p.teleport(info["arena"] - k.ex * 7.0 + Vector3(0, 0.5, 0))
	await get_tree().create_timer(0.6).timeout
	await shot("1_seal")
	await get_tree().create_timer(1.0).timeout
	await shot("2_roar")
	await get_tree().create_timer(2.2).timeout
	await shot("3_fight")
	var b: Node = main.active_boss
	b.expose(5.0)
	await get_tree().create_timer(0.3).timeout
	for w in b.weak.duplicate():
		if is_instance_valid(w) and not w.dark:
			w.take_hit(99.0)
			await get_tree().create_timer(0.12).timeout
	await get_tree().create_timer(1.0).timeout
	await shot("4_rage")
	await get_tree().create_timer(2.5).timeout
	await shot("5_phase2")
	b.expose(5.0)
	await get_tree().create_timer(0.3).timeout
	for w in b.weak.duplicate():
		if is_instance_valid(w):
			w.take_hit(99.0)
			await get_tree().create_timer(0.12).timeout
	await get_tree().create_timer(2.2).timeout
	await shot("6_burst")
	await get_tree().create_timer(2.5).timeout
	await shot("7_collected")
	print("boss shots done photons=", Game.photons, " cost=", Game.plant_cost())
	get_tree().quit()
