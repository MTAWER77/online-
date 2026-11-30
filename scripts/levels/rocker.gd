extends AnimatableBody3D
## Tilts left/right. A child Area3D named "Trigger" pushes the cart sideways downhill
## (needs add_push() from the patched shopping_cart.gd).
@export var amp_deg := 14.0
@export var speed := 2.2
@export var phase := 0.0
@export var slip := 22.0
@onready var _trigger := get_node_or_null("Trigger") as Area3D

func _physics_process(_d: float) -> void:
	rotation.z = deg_to_rad(amp_deg) * sin(LevelTime.now() * speed + phase)
	if _trigger == null:
		return
	var bx := global_transform.basis.x
	var downhill := -Vector3(bx.x, 0.0, bx.z)
	if downhill.length() < 0.001:
		return
	downhill = downhill.normalized()
	for b in _trigger.get_overlapping_bodies():
		if b.is_in_group("cart") and b.has_method("add_push"):
			b.add_push(downhill * bx.y * slip)
