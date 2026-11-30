extends Control
## The highlighter swipe behind a selected receipt line (sits behind its parent button).
## `amount` goes 0 -> 1 (tweened by main_menu.gd): the yellow marker sweeps in from the left,
## the line number fades out and a red arrow takes its place.

const HILITE := Color("ffe53b")
const INK := Color("17151c")
const STAMP_RED := Color("e8352b")

@export var index_text: String = "01"

var amount: float = 0.0:
	set(v):
		amount = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true


func _draw() -> void:
	var h: float = size.y
	var font: Font = get_theme_default_font()
	var a: float = clampf(amount, 0.0, 1.0)
	# line number (printed on every line, fades when the line is selected)
	if a < 0.99:
		draw_string(font, Vector2(12.0, h * 0.5 + 7.0), index_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20, Color(INK, 0.4 * (1.0 - a)))
	if amount <= 0.01:
		return
	var w: float = minf(size.x * amount, size.x + 12.0)
	# marker swipe: slightly crooked, like a real highlighter
	var body := PackedVector2Array([Vector2(2, 5), Vector2(w, 1), Vector2(w - 7, h - 3), Vector2(0, h - 6)])
	draw_colored_polygon(body, HILITE)
	draw_line(Vector2(2, h - 4), Vector2(w - 8, h - 2), Color(INK, 0.9), 3.0)
	if a > 0.5:
		var cy: float = h * 0.5
		var pts := PackedVector2Array([Vector2(16, cy - 11), Vector2(32, cy), Vector2(16, cy + 11)])
		draw_polyline(pts, STAMP_RED, 6.0, true)
