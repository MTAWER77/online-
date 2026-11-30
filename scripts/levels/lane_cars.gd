extends Node3D
## One lane of endless cars. Positions are a pure function of the shared clock (no spawning, no desync).
@export var dir := 1.0
@export var speed := 8.0
@export var count := 3
@export var span := 30.0
@export var offset := 0.0
@export var car_size := Vector3(4.2, 2.2, 2.0)
var _cars: Array[Area3D] = []

func _ready() -> void:
	var mat := StandardMaterial3D.new()
	for i in count:
		var car := Area3D.new()
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = car_size
		mi.mesh = bm
		mi.material_override = mat
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = car_size
		cs.shape = bs
		car.add_child(mi)
		car.add_child(cs)
		add_child(car)
		_cars.append(car)

func _physics_process(_d: float) -> void:
	var t := LevelTime.now()
	var length := span * 2.0
	for i in _cars.size():
		var x := fposmod(speed * t + offset + float(i) * length / float(_cars.size()), length) - span
		var car := _cars[i]
		car.position = Vector3(x * dir, 0.0, 0.0)
		for b in car.get_overlapping_bodies():
			LevelTime.hurt(b, "car")
