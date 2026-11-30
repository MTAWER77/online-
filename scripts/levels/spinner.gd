extends AnimatableBody3D
@export var speed := 2.0
@export var phase := 0.0

func _physics_process(_d: float) -> void:
	rotation.y = LevelTime.now() * speed + phase
