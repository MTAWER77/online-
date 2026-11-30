extends Control
## The barcode at the bottom of the receipt. Same bars every run (fixed seed).

const INK := Color("17151c")


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261129
	var x: float = 0.0
	var on: bool = true
	while x < size.x:
		var bar_w: float = float(rng.randi_range(1, 4)) * 2.0
		if on:
			draw_rect(Rect2(x, 0.0, minf(bar_w, size.x - x), size.y), INK)
		x += bar_w
		on = not on
