extends Area3D
@export var blink := false
@export var on_time := 1.4
@export var off_time := 1.0
@export var phase := 0.0
var _active := true

func _physics_process(_d: float) -> void:
	var t := LevelTime.now() + phase
	var on := true
	if blink:
		var cyc := on_time + off_time
		var tc := fposmod(t, cyc)
		on = tc < on_time
		if on:
			visible = true
		else:
			visible = (tc > cyc - 0.6) and int(t * 18.0) % 2 == 0
	if on != _active:
		_active = on
		set_deferred("monitoring", on)
	if on:
		var m := get_node_or_null("Mesh") as Node3D
		if m != null:
			var k := 1.0 + 0.25 * sin(t * 25.0)
			m.scale = Vector3(1.0, k, k)
		for b in get_overlapping_bodies():
			LevelTime.hurt(b, "laser")
