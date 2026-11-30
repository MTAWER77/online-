extends Control
## A dashed ink rule - the separator line every till receipt has.

const INK := Color("17151c")

@export var dash: float = 9.0
@export var gap: float = 6.0
@export var thickness: float = 2.0


func _draw() -> void:
	var y: float = size.y * 0.5
	var x: float = 0.0
	while x < size.x:
		draw_line(Vector2(x, y), Vector2(minf(x + dash, size.x), y), Color(INK, 0.75), thickness)
		x += dash + gap
