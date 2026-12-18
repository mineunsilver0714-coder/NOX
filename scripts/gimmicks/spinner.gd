extends Node3D
## 계속 도는 장식 (풍차 날개, 물레방아, 터빈)

var axis := Vector3.UP
var speed := 1.0


func _process(delta: float) -> void:
	rotate_object_local(axis, speed * delta)
