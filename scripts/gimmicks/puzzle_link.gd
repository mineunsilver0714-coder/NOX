class_name PuzzleLink
extends RefCounted
## id 기반의 아주 작은 신호 중개 (autoload를 새로 만들지 않는다).
## 장치(Device)가 fire(id, state)를 부르면, 같은 id를 listen한 교각·셔터·수위·승강기가 반응한다.
## 저장은 Game.opened 하나로 한다: state가 1(홀수)이면 opened[id] = true, 0이면 지운다.
## 씬을 다시 지으면 받는 쪽이 listen하는 순간 state_of(id)로 처음 상태를 되살린다.

static var _subs := {}   # id → Array[Callable]


## 받는 쪽 등록. 바로 지금 상태로 한 번 불러 준다(instant = true: 애니메이션 없이).
static func listen(id: String, cb: Callable) -> void:
	if id == "":
		return
	if not _subs.has(id):
		_subs[id] = []
	(_subs[id] as Array).append(cb)
	cb.call(state_of(id), true)


## 보내는 쪽. 저장하고 살아 있는 받는 쪽에 모두 알린다.
static func fire(id: String, state: int) -> void:
	if id == "":
		return
	if state % 2 == 1:
		Game.opened[id] = true
	else:
		Game.opened.erase(id)
	if _subs.has(id):
		var alive: Array = []
		for cb in _subs[id]:
			var c := cb as Callable
			if c.is_valid():
				c.call(state, false)
				alive.append(c)
		_subs[id] = alive
	Game.changed.emit()


static func state_of(id: String) -> int:
	return 1 if Game.opened.has(id) else 0


## 씬을 떠날 때 죽은 구독을 비운다 (main이 구역을 지을 때 부른다)
static func reset() -> void:
	_subs.clear()
