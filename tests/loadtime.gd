extends Node
## 씬 짓기 시간 측정: 허브와 구역 8개를 차례로 불러 instantiate + add_child(_ready) 시간을 잰다.
## 사용: godot --headless res://tests/loadtime.tscn -- --areas=-1,0,1
var main: Node


func _ready() -> void:
	var areas: Array[int] = [-1, 0, 1, 2, 3, 4, 5, 6, 7]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--areas="):
			areas.clear()
			for s in a.substr(8).split(","):
				areas.append(int(s))
	Game.new_game()
	Game.scene_host = self
	var total := 0
	for i in areas:
		if main != null:
			main.queue_free()
			await get_tree().process_frame
			await get_tree().process_frame
		Game.pending_start = "travel"
		var t0 := Time.get_ticks_usec()
		main = load(Game.scene_for(i)).instantiate()
		add_child(main)
		var ms := (Time.get_ticks_usec() - t0) / 1000
		total += ms
		print("LOAD area %d: %d ms" % [i, ms])
		await get_tree().process_frame
	var t1 := Time.get_ticks_usec()
	for k in ["hydro", "thermal", "wind", "solar", "nuclear", "geo", "tidal", "twin_a", "twin_b", "final"]:
		BossArt.frames(k)
	print("BOSS ART all: %d ms" % ((Time.get_ticks_usec() - t1) / 1000))
	print("LOAD total: %d ms" % total)
	get_tree().quit()


func host_travel(_t: int) -> void:
	pass
