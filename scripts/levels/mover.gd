extends AnimatableBody3D
## Slides along its own local axis (default X). Used for pushers and bobbing steps.
@export var amp := 1.0
@export var speed := 2.0
@export var phase := 0.0
@export var axis := Vector3.RIGHT
var _base := Vector3.ZERO

func _ready() -> void:
	_base = position

func _physics_process(_d: float) -> void:
	position = _base + (transform.basis * axis) * (sin(LevelTime.now() * speed + phase) * amp)
