extends Node
## 오브젝트·보스 모션 점검: 포탈, 발전소 코어(복구 전/후), 보스 빨강 전조.
var main: Node
var out := "/home/claude/gtest/anim/"


func shot(name: String, center: Vector3, half := 150) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var sp: Vector2 = main.camera.unproject_position(center)
	var r := Rect2i(int(sp.x) - half, int(sp.y) - half, half * 2, half * 2)
	r = r.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	img.get_region(r).save_png(out + name + ".png")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(1280, 720)
	Game.new_game()
	Game.scene_host = self
	Game.pending_start = "travel"
	main = load(Game.scene_for(0)).instantiate()
	add_child(main)
	for f in 8:
		await get_tree().process_frame
	main.hud._title_t = 0.05
	var p = main.player
	p.invuln = 99.0
	var info: Dictionary = main.stage_info[0]
	var tw: Vector3 = info["tower"] + Vector3(0, 4.1, 0)
	p.teleport(tw + Vector3(-1.0, -4.0, 4.5))
	await get_tree().create_timer(1.5).timeout
	for i in 3:
		await get_tree().create_timer(0.35).timeout
		await shot("core_off_%d" % i, tw)
	main._light_stage(0, true)
	for i in 3:
		await get_tree().create_timer(0.3).timeout
		await shot("core_on_%d" % i, tw)
	var port: Node3D = main.return_portal
	port.visible = true
	p.teleport(port.global_position + Vector3(-1, 0.0, 3.5))
	await get_tree().create_timer(1.5).timeout
	for i in 3:
		await get_tree().create_timer(0.4).timeout
		await shot("portal_%d" % i, port.global_position + Vector3(0, 1.4, 0))
	print("obj shots done")
	get_tree().quit()
