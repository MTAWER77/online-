extends Node3D
## Throws a cube across the walkway every `interval` seconds (flies, lands, rolls). Deterministic from the shared clock.
@export var dir := 1.0
@export var interval := 2.4
@export var delay := 0.0
@export var power := 9.0
@export var ground_y := -1.3
@export var reach := 10.5
@export var seed_val := 0.0
const G := 18.0
var _cube: Area3D

func _ready() -> void:
	_cube = Area3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.4, 1.4, 1.4)
	mi.mesh = bm
	mi.material_override = StandardMaterial3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bm.size
	cs.shape = bs
	_cube.add_child(mi)
	_cube.add_child(cs)
	add_child(_cube)

func _physics_process(_d: float) -> void:
	var t := LevelTime.now() + delay
	var n := floorf(t / interval)
	var tau := t - n * interval
	var vx := power * (0.85 + 0.3 * fposmod(sin(n * 12.9898 + seed_val) * 43758.5453, 1.0))
	var tau_land := sqrt(2.0 * (-ground_y) / G)
	var p := Vector3.ZERO
	if tau < tau_land:
		p = Vector3(dir * vx * tau, -0.5 * G * tau * tau, 0.0)
	else:
		p = Vector3(dir * (vx * tau_land + 0.55 * vx * (tau - tau_land)), ground_y, 0.0)
	var alive := absf(p.x) < reach
	_cube.visible = alive
	_cube.set_deferred("monitoring", alive)
	_cube.position = p
	_cube.rotation = Vector3(tau * 3.0, tau * 2.0, 0.0)
	if alive:
		for b in _cube.get_overlapping_bodies():
			LevelTime.hurt(b, "watermelon")
	var m := get_node_or_null("Mesh") as Node3D
	if m != null:
		m.scale = Vector3.ONE * (1.0 + 0.2 * sin(tau * 40.0)) if tau > interval - 0.5 else Vector3.ONE
