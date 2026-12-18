extends Node
## 물의 신전 수위: 문장(crest)을 때리면 그 문장의 높이로 모든 연결된 물이 차오르거나 빠진다.
## 수위 번호는 Game.opened["<id>=N"]로 저장된다 (하나만 남긴다).

var id := "d0_water"
var levels: Array = [-6.5, -0.5, 5.5]
var start := 2
var tides: Array = []
var level_i := 2


func _ready() -> void:
	level_i = start
	for n in 3:
		if Game.opened.has("%s=%d" % [id, n]):
			level_i = n
	for t in tides:
		t.call("lock_level", float(levels[level_i]), true)


func crest(n: int) -> void:
	if n == level_i:
		Game.say("이미 이 수위다", 1.2)
		return
	for i in 3:
		Game.opened.erase("%s=%d" % [id, i])
	Game.opened["%s=%d" % [id, n]] = true
	level_i = n
	for t in tides:
		t.set("drain_speed", 2.2)
		t.call("lock_level", float(levels[n]), false)
	Audio.play("water_rise", 0.0, 0.8 if n < 2 else 1.0)
	Game.shake(0.3)
	Game.say(["수위가 바닥까지 내려간다", "수위가 1층 높이로 맞춰진다", "수위가 꼭대기까지 차오른다"][n], 2.5)
	Game.changed.emit()
