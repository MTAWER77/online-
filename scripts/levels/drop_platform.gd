extends AnimatableBody3D
## Solid -> shakes (warning) -> drops -> comes back. Fully driven by the shared clock.
## Fall/rise are slow on purpose: CartSync rejects snapshots that move faster than 30 m/s.
@export var solid_time := 3.0
@export var warn_time := 0.7
@export var gone_time := 2.0
@export var drop := 14.0
@export var phase := 0.0
var _base := Vector3.ZERO

func _ready() -> void:
	_base = position

func _physics_process(_d: float) -> void:
	var fall := 1.2
	var rise := 1.0
	var cyc := solid_time + warn_time + fall + gone_time + rise
	var tc := fposmod(LevelTime.now() + phase, cyc)
	var off := Vector3.ZERO
	if tc < solid_time:
		pass
	elif tc < solid_time + warn_time:
		off = Vector3(sin(tc * 70.0) * 0.05, 0.0, 0.0)
	elif tc < solid_time + warn_time + fall:
		var k := (tc - solid_time - warn_time) / fall
		off.y = -drop * k * k
	elif tc < cyc - rise:
		off.y = -drop
	else:
		off.y = -drop * ((cyc - tc) / rise)
	position = _base + off
