extends Area3D
## Put at the start pad of a section. Respawn point = 3m behind the pad centre, facing the section's -Z.

func _ready() -> void:
	body_entered.connect(_on_enter)

func _on_enter(b: Node) -> void:
	if b.is_in_group("cart") and b.has_method("set_checkpoint"):
		var basis := Basis(Vector3.UP, global_rotation.y)
		b.set_checkpoint(Transform3D(basis, global_position + basis * Vector3(0.0, -1.9, 3.0)))
