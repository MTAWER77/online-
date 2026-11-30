extends Area3D
signal finished

func _ready() -> void:
	body_entered.connect(_on_enter)

func _on_enter(b: Node) -> void:
	if b.is_in_group("cart"):
		print("FINISH!")
		finished.emit()
