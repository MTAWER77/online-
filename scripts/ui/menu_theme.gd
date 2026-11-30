extends RefCounted
## "Cart Together" main-menu look: a printed supermarket receipt.
## Warm thermal paper, black ink, one stamp red and a highlighter yellow. Nothing else.
const PAPER := Color("f5f1e6")
const PAPER_DARK := Color("e6dfcc")
const INK := Color("17151c")
const STAMP_RED := Color("e8352b")
const STAMP_RED_DARK := Color("b3241b")
const HILITE := Color("ffe53b")
const DISPLAY_FONT_PATH: String = "res://assets/ui/font_display.ttf"
const RECEIPT_FONT_PATH: String = "res://assets/ui/font_receipt.ttf"


static func _load_font(path: String) -> Font:
	var f: Font = null
	if ResourceLoader.exists(path):
		f = load(path) as Font
	if f == null:
		f = ThemeDB.fallback_font
	return f


## Condensed poster type for the big receipt lines and the buttons.
static func display_font() -> Font:
	return _load_font(DISPLAY_FONT_PATH)


## Bold typewriter / till-printer type for everything small.
static func receipt_font() -> Font:
	return _load_font(RECEIPT_FONT_PATH)


## Theme for the main menu only (the in-game HUD keeps using build()).
static func build() -> Theme:
	var t := Theme.new()
	t.default_font = receipt_font()
	t.default_font_size = 22
	t.set_color("font_color", "Label", INK)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Label", 0)

	# Key-hint pills at the bottom of the screen (sit on the dark scene, so they are ink-black).
	t.set_type_variation("HintPanel", "PanelContainer")
	var hp := StyleBoxFlat.new()
	hp.bg_color = Color(INK, 0.85)
	hp.set_corner_radius_all(3)
	hp.content_margin_left = 10.0
	hp.content_margin_right = 14.0
	hp.content_margin_top = 4.0
	hp.content_margin_bottom = 4.0
	t.set_stylebox("panel", "HintPanel", hp)

	# Small grey-ink caption text (meta lines, hints, version).
	t.set_type_variation("DimLabel", "Label")
	t.set_font_size("font_size", "DimLabel", 16)
	t.set_color("font_color", "DimLabel", Color(INK, 0.62))

	# The big receipt lines. The highlighter bar is drawn behind them by MenuItemBar.
	t.set_type_variation("MenuItem", "Button")
	for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var e := StyleBoxEmpty.new()
		e.content_margin_left = 58.0
		e.content_margin_right = 130.0
		e.content_margin_top = 2.0
		e.content_margin_bottom = 2.0
		t.set_stylebox(st, "MenuItem", e)
	t.set_font("font", "MenuItem", display_font())
	t.set_font_size("font_size", "MenuItem", 32)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, "MenuItem", INK)
	t.set_color("font_disabled_color", "MenuItem", Color(INK, 0.35))
	t.set_constant("outline_size", "MenuItem", 0)

	# GO / confirm: a black ticket that turns stamp-red under the finger.
	t.set_type_variation("InkButton", "Button")
	t.set_stylebox("normal", "InkButton", _ticket_box(INK, PAPER))
	t.set_stylebox("hover", "InkButton", _ticket_box(STAMP_RED, PAPER))
	t.set_stylebox("pressed", "InkButton", _ticket_box(STAMP_RED_DARK, PAPER))
	t.set_stylebox("hover_pressed", "InkButton", _ticket_box(STAMP_RED_DARK, PAPER))
	t.set_stylebox("disabled", "InkButton", _ticket_box(Color(0.35, 0.34, 0.38), PAPER))
	t.set_stylebox("focus", "InkButton", _focus_ring())
	_button_text(t, "InkButton", PAPER, 26)

	# COPY / FULL: outlined rubber-stamp button; fills with highlighter on hover, ink when toggled on.
	t.set_type_variation("StampButton", "Button")
	t.set_stylebox("normal", "StampButton", _stamp_box(Color(0, 0, 0, 0)))
	t.set_stylebox("hover", "StampButton", _stamp_box(HILITE))
	t.set_stylebox("pressed", "StampButton", _stamp_box(INK))
	t.set_stylebox("hover_pressed", "StampButton", _stamp_box(INK))
	t.set_stylebox("disabled", "StampButton", _stamp_box(Color(0, 0, 0, 0)))
	t.set_stylebox("focus", "StampButton", _focus_ring())
	_button_text(t, "StampButton", INK, 24)
	t.set_color("font_pressed_color", "StampButton", PAPER)
	t.set_color("font_hover_pressed_color", "StampButton", PAPER)

	# Room-code field: a darker patch of paper with an ink frame, like a form box.
	t.set_stylebox("normal", "LineEdit", _field_box(PAPER_DARK, INK, 2))
	t.set_stylebox("focus", "LineEdit", _field_box(Color("fff7c2"), STAMP_RED, 3))
	t.set_stylebox("read_only", "LineEdit", _field_box(PAPER_DARK, Color(INK, 0.55), 2))
	t.set_font_size("font_size", "LineEdit", 24)
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_uneditable_color", "LineEdit", STAMP_RED_DARK)
	t.set_color("font_placeholder_color", "LineEdit", Color(INK, 0.38))
	t.set_color("caret_color", "LineEdit", STAMP_RED)
	t.set_color("selection_color", "LineEdit", Color(HILITE, 0.75))

	# Volume slider: a ruled ink line with a round ink knob.
	var line := StyleBoxFlat.new()
	line.bg_color = Color(INK, 0.28)
	line.set_corner_radius_all(2)
	line.content_margin_top = 2.0
	line.content_margin_bottom = 2.0
	t.set_stylebox("slider", "HSlider", line)
	var fill := StyleBoxFlat.new()
	fill.bg_color = INK
	fill.set_corner_radius_all(2)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var knob: Texture2D = _knob(INK)
	var knob_hot: Texture2D = _knob(STAMP_RED)
	t.set_icon("grabber", "HSlider", knob)
	t.set_icon("grabber_highlight", "HSlider", knob_hot)
	t.set_icon("grabber_disabled", "HSlider", knob)
	return t


static func _button_text(t: Theme, type_name: String, color: Color, size: int) -> void:
	t.set_font("font", type_name, display_font())
	t.set_font_size("font_size", type_name, size)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, type_name, color)
	t.set_color("font_disabled_color", type_name, Color(1, 1, 1, 0.6))
	t.set_constant("outline_size", type_name, 0)


static func _ticket_box(bg: Color, edge: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(3)
	sb.set_border_width_all(2)
	sb.border_color = edge
	sb.content_margin_left = 20.0
	sb.content_margin_right = 20.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	return sb


static func _stamp_box(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(3)
	sb.set_border_width_all(3)
	sb.border_color = INK
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	return sb


static func _field_box(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(2)
	sb.set_border_width_all(bw)
	sb.border_color = border
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


static func _focus_ring() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_corner_radius_all(4)
	sb.set_border_width_all(3)
	sb.border_color = STAMP_RED
	return sb


static func _knob(color: Color) -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.8, 0.92])
	g.colors = PackedColorArray([color, color, Color(color, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 30
	gt.height = 30
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	return gt


