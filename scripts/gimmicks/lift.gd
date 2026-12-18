extends AnimatableBody3D
## 움직이는 발판: a와 b 사이를 오가며 끝에서 잠깐 멈춘다 (물레방아·배·자기부상 발판)
## mode: "loop"(기본, 예전 그대로 왕복) / "down"(내려갈 때만 태운다) / "up"(올라갈 때만 태운다)
##   단방향은 사람이 타면 출발하고, 도착해서 내리면 빈 채로 되돌아간다(반대로는 태우지 않는다).
## id가 있으면 link: "enable" = 그 장치가 켜져야 움직인다 / "reverse" = 켜지면 방향이 뒤집힌다(reverse()).

var a := Vector3.ZERO
var b := Vector3.ZERO
var size := Vector3(3, 0.5, 3)
var travel := 3.0
var wait := 1.2
var phase := 0.0
var mat: Material
var trim: Color = Color(0.9, 0.95, 1.0)
var _t := 0.0
var mode := "loop"
var id := ""
var link := "enable"
var active := true
var _k := 0.0                # 단방향: 0 = 출발점(a), 1 = 도착점(b)
var _empty_t := 0.0
var _base_mode := ""
var _phase := 0   # 단방향: 0 출발점 대기 / 1 가는 중 / 2 도착점 대기 / 3 빈 채로 돌아가는 중


func _ready() -> void:
	sync_to_physics = true
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	add_child(cs)
	# 움직이는 발판임을 알리는 가장자리 빛
	var strip := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(size.x + 0.04, 0.08, size.z + 0.04)
	strip.mesh = sm
	strip.position.y = size.y * 0.5 - 0.05
	strip.material_override = Art.glow_material(trim, 1.2)
	add_child(strip)
	_t = phase
	if mode == "down" and a.y < b.y or mode == "up" and a.y > b.y:
		var tmp := a
		a = b
		b = tmp
	global_position = a
	if id != "":
		PuzzleLink.listen(id, _on_link)


## 하강 전용 ↔ 상승 전용을 맞바꾼다 (출발점과 도착점도 바뀐다)
func reverse() -> void:
	if mode == "loop":
		return
	mode = "up" if mode == "down" else "down"
	var tmp := a
	a = b
	b = tmp
	_k = 1.0 - _k
	_phase = [2, 3, 0, 1][_phase]
	_empty_t = 0.0


func _on_link(state: int, _instant: bool) -> void:
	var on := state % 2 == 1
	if link == "enable":
		active = on
	elif link == "reverse" and mode != "loop":
		var base: String = _base_mode if _base_mode != "" else mode
		_base_mode = base
		var target: String = base if not on else ("up" if base == "down" else "down")
		if mode != target:
			reverse()


func _physics_process(delta: float) -> void:
	if not active:
		return
	if mode != "loop":
		_one_way(delta)
		return
	_t += delta
	var cyc := 2.0 * (travel + wait)
	var t := fmod(_t, cyc)
	var k := 0.0
	if t < wait:
		k = 0.0
	elif t < wait + travel:
		k = (t - wait) / travel
	elif t < 2.0 * wait + travel:
		k = 1.0
	else:
		k = 1.0 - (t - 2.0 * wait - travel) / travel
	k = k * k * (3.0 - 2.0 * k)
	global_position = a.lerp(b, k)


func _rider_on() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	var l: Vector3 = global_transform.basis.inverse() * (p.global_position - global_position)
	return absf(l.x) < size.x * 0.5 + 0.2 and absf(l.z) < size.z * 0.5 + 0.2 and l.y > 0.0 and l.y < size.y * 0.5 + 1.2


func _one_way(delta: float) -> void:
	var on := _rider_on()
	var dur := maxf(travel, 0.1)
	match _phase:
		0:
			if on:
				_phase = 1
		1:
			_k = minf(_k + delta / dur, 1.0)
			if _k >= 1.0:
				_phase = 2
				_empty_t = 0.0
		2:
			_empty_t = 0.0 if on else _empty_t + delta
			if _empty_t > wait:
				_phase = 3
		3:
			# 빈 채로 돌아간다. 누가 올라타면 그 자리에 멈춘다(반대 방향으로는 태우지 않는다).
			if not on:
				_k = maxf(_k - delta / dur, 0.0)
				if _k <= 0.0:
					_phase = 0
	var k := _k * _k * (3.0 - 2.0 * _k)
	global_position = a.lerp(b, k)
