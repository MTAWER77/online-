extends Area3D
@export var reason := "fall"

func _ready() -> void:
	body_entered.connect(func(b: Node) -> void: LevelTime.hurt(b, reason))
