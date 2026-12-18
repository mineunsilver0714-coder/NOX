extends Node
## 방 정리: 이 방의 몹을 모두 쓰러뜨리면 id 신호를 켠다 (빗장 문이 열리고 상자가 나타난다). 저장된다.

var id := ""
var mobs: Array = []
var _t := 0.0


func _ready() -> void:
	if id != "" and Game.opened.has(id):
		set_process(false)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.4
	if mobs.is_empty():
		return
	for m in mobs:
		if is_instance_valid(m) and m.call("is_alive"):
			return
	set_process(false)
	PuzzleLink.fire(id, 1)
	Audio.play("gate", 0.0)
	Game.say("방이 조용해졌다 — 빗장이 풀렸다", 2.5)
