extends Label3D
var _y0 := 0.0

func _ready() -> void:
	_y0 = position.y

func _process(_d: float) -> void:
	position.y = _y0 + sin(LevelTime.now() * 2.0) * 0.25
