extends Node3D
## 탄: 몹·보스가 쏜다. 흰 탄은 패리하면 되받아쳐져 적에게 날아간다 (되받은 탄이 보스에 맞으면 보스가 비틀거린다).
## 빨간 탄은 패리할 수 없다.

var dir := Vector3.FORWARD
var speed := 6.0
var dmg := 1
var life := 4.0
var red := false
var color := Color(0.75, 0.88, 1.0)
var radius := 0.22
var friendly := false
var gravity := 0.0      # 포물선 탄 (용암 돌 등)
var vy := 0.0
var shooter: Node = null
var mesh: MeshInstance3D
var mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("projectiles")
	mesh = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 8
	s.rings = 4
	mesh.mesh = s
	mat = Art.glow_material(Color(1.0, 0.25, 0.15) if red else color, 4.0)
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


func _process(delta: float) -> void:
	vy -= gravity * delta
	global_position += dir * speed * delta + Vector3(0, vy * delta, 0)
	life -= delta
	if life <= 0.0 or global_position.y < -40.0:
		queue_free()
		return
	if friendly:
		_hit_enemies()
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p != null and p.global_position.distance_to(global_position - Vector3(0, 0.7, 0)) < radius + 0.45:
		var r: String = p.call("receive_attack", self, dmg, red)
		if r == "parried":
			_reflect()
		elif r != "dodged":
			queue_free()


## 패리로 되받아친다: 쏜 쪽으로 더 빠르게
func _reflect() -> void:
	friendly = true
	life = 3.0
	speed *= 1.6
	vy = 0.0
	gravity = 0.0
	if shooter != null and is_instance_valid(shooter):
		var to := (shooter as Node3D).global_position + Vector3(0, 1.0, 0) - global_position
		dir = to.normalized()
	else:
		dir = -dir
	mat.albedo_color = Game.weapon_color()
	mat.emission = Game.weapon_color()
	Game.show_hint("reflect", "흰 탄은 패리로 되받아칠 수 있다")


func _hit_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		var n := e as Node3D
		if n != null and n.call("is_alive") and n.global_position.distance_to(global_position - Vector3(0, 0.6, 0)) < 0.9:
			n.call("take_hit", 2.0 * Game.weapon_mult(), dir)
			queue_free()
			return
	for b in get_tree().get_nodes_in_group("boss"):
		var n := b as Node3D
		if n != null and n.call("hit_by_reflect", global_position):
			queue_free()
			return
