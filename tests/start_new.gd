extends Node
func _ready() -> void:
	Game.pending_start = "new"
	get_tree().change_scene_to_file.call_deferred("res://main.tscn")
