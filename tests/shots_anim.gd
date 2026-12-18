extends Node
## 모션 점검: 플레이어 걷기·공격·구르기, 적 한 마리의 이동·선딜을 연속 촬영한다.
var main: Node
var who: Node3D
var out := "/home/claude/gtest/anim/"


func snap(name: String, frames := 2) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var sp: Vector2 = main.camera.unproject_position(who.global_position + Vector3(0, 0.9, 0))
	var r := Rect2i(int(sp.x) - 100, int(sp.y) - 110, 200, 200)
	r = r.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	img.get_region(r).save_png(out + name + ".png")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(1280, 720)
	Game.new_game()
	Game.scene_host = self
	Game.plant_active[0] = true
	Game.plants = 1
	Game.pending_start = "travel"
	main = load(Game.scene_for(-1)).instantiate()
	add_child(main)
	for f in 8:
		await get_tree().process_frame
	main.hud._title_t = 0.05
	var p = main.player
	who = p
	p.teleport(Vector3(-2.5, 0.2, 0.0))
	p.invuln = 0.0
	await get_tree().create_timer(0.5).timeout
	await snap("p_idle")
	Input.action_press("move_right")
	await get_tree().create_timer(0.35).timeout
	for i in 4:
		await snap("p_walk%d" % i, 3)
	Input.action_release("move_right")
	p.teleport(Vector3(0, 0.2, 3.0))
	await get_tree().create_timer(0.4).timeout
	Input.action_press("attack")
	await get_tree().process_frame
	Input.action_release("attack")
	for i in 5:
		await snap("p_atk%d" % i, 1)
	await get_tree().create_timer(0.6).timeout
	Input.action_press("move_left")
	Input.action_press("roll")
	await get_tree().process_frame
	Input.action_release("roll")
	for i in 3:
		await snap("p_roll%d" % i, 2)
	Input.action_release("move_left")
	# 적: 이동 → 선딜 → 타격
	main.queue_free()
	await get_tree().process_frame
	Game.pending_start = "travel"
	main = load(Game.scene_for(0)).instantiate()
	add_child(main)
	for f in 8:
		await get_tree().process_frame
	main.hud._title_t = 0.05
	p = main.player
	var mobs: Array = get_tree().get_nodes_in_group("enemies")
	var pick: Node3D = null
	for m in mobs:
		if m.species == (OS.get_environment("NOX_SP") if OS.get_environment("NOX_SP") != "" else "moss_drop"):
			pick = m
			break
	if pick == null:
		pick = mobs[0]
	who = pick
	p.invuln = 99.0
	p.teleport(pick.global_position + Vector3(7.0, 0.3, 0.0))
	for i in 12:
		await snap("e_%02d" % i, 6)
		await get_tree().create_timer(0.12).timeout
	print("anim shots done")
	get_tree().quit()
