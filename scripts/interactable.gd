extends Node3D
## E 키로 상호작용하는 물체 (발전소, 전구 저장소, 상점, 워프, 쉼터)

var prompt: Callable   # () -> String, 빈 문자열이면 표시 안 함
var action: Callable   # () -> void
var radius := 2.2


func _ready() -> void:
	add_to_group("interact")


func get_prompt() -> String:
	return prompt.call() if prompt.is_valid() else ""


func activate() -> void:
	if action.is_valid():
		action.call()
