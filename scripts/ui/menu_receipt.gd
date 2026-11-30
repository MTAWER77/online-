extends MarginContainer
## The receipt paper itself. Everything in the menu column lives inside this node.
## It is a free-standing container (not inside another container), so it shrink-wraps its own
## content: open the HOST / JOIN / SETTINGS lines and the paper simply grows longer.
## Drawn: soft drop shadow, warm paper, faint thermal-print scan lines and a torn zig-zag bottom.

const PAPER := Color("f5f1e6")
const TOOTH_W: float = 14.0
const TOOTH_H: float = 10.0


func _ready() -> void:
	minimum_size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	reset_size.call_deferred()


func _outline(w: float, h: float, off: Vector2) -> PackedVector2Array:
	var base_y: float = maxf(h - TOOTH_H, 1.0)
	var n: int = maxi(int(w / TOOTH_W), 2)
	var step: float = w / float(n)
	var pts := PackedVector2Array()
	pts.append(Vector2(0.0, 0.0) + off)
	pts.append(Vector2(w, 0.0) + off)
	for i: int in n + 1:
		var x: float = w - float(i) * step
		var y: float = base_y if (i % 2 == 0) else h
		pts.append(Vector2(x, y) + off)
	return pts


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 4.0 or h < 4.0:
		return
	draw_colored_polygon(_outline(w, h, Vector2(14.0, 12.0)), Color(0.0, 0.0, 0.0, 0.34))
	draw_colored_polygon(_outline(w, h, Vector2.ZERO), PAPER)
	var body_h: float = h - TOOTH_H
	var y: float = 3.0
	while y < body_h:
		draw_line(Vector2(0.0, y), Vector2(w, y), Color(0.0, 0.0, 0.0, 0.016), 1.0)
		y += 4.0
	draw_rect(Rect2(0.0, 0.0, 7.0, body_h), Color(0.0, 0.0, 0.0, 0.045))
	draw_rect(Rect2(w - 7.0, 0.0, 7.0, body_h), Color(0.0, 0.0, 0.0, 0.045))
	# a soft darker band where the paper leaves the printer
	draw_rect(Rect2(0.0, 0.0, w, 14.0), Color(0.0, 0.0, 0.0, 0.07))
