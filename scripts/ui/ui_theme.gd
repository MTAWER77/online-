extends RefCounted
## Shared look & feel for Cart Together (menus + in-game HUD).
## Usage:  const UITheme = preload("res://scripts/ui/ui_theme.gd")
##         some_control.theme = UITheme.build()
## (preload on purpose: no class_name, so it never depends on the editor's class cache.)

const NAVY := Color("141a3c")
const NAVY_MID := Color("2b356b")
const ORANGE := Color("ff8a3d")
const ORANGE_LIGHT := Color("ffa665")
const ORANGE_DARK := Color("d9631a")
const YELLOW := Color("ffd23f")
const CREAM := Color("fff4e0")
const MUTED := Color("a9b1d6")
const RED := Color("ff6b81")
const GREEN := Color("5ee6a8")


static func build() -> Theme:
	var t := Theme.new()
	t.default_font_size = 22
	_style_labels(t)
	_style_buttons(t)
	_style_line_edit(t)
	_style_panels(t)
	_style_separator(t)
	return t


# ---------------- Labels ----------------

static func _style_labels(t: Theme) -> void:
	t.set_color("font_color", "Label", CREAM)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.35))
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 2)
	# name, size, color, outline, shadow offset
	_label_variation(t, "TitleLabel", 124, YELLOW, 22, 8)
	_label_variation(t, "LogoLabel", 78, CREAM, 16, 6)
	_label_variation(t, "HeaderLabel", 42, YELLOW, 0, 3)
	_label_variation(t, "SubtitleLabel", 24, MUTED, 0, 0)
	_label_variation(t, "HintLabel", 17, MUTED, 0, 0)
	_label_variation(t, "StatusLabel", 20, CREAM, 0, 0)
	_label_variation(t, "AddressLabel", 30, YELLOW, 0, 2)


static func _label_variation(t: Theme, type_name: String, size: int, color: Color, outline: int, shadow_y: int) -> void:
	t.set_type_variation(type_name, "Label")
	t.set_font_size("font_size", type_name, size)
	t.set_color("font_color", type_name, color)
	t.set_constant("outline_size", type_name, outline)
	t.set_color("font_outline_color", type_name, NAVY)
	t.set_constant("shadow_offset_y", type_name, shadow_y)
	t.set_color("font_shadow_color", type_name, Color(0, 0, 0, 0.5 if shadow_y > 3 else 0.35))


# ---------------- Buttons ----------------

static func _style_buttons(t: Theme) -> void:
	# Primary = orange. Secondary = navy.
	_button_type(t, "Button", ORANGE, ORANGE_LIGHT, ORANGE_DARK, Color("a8470c"), NAVY)
	t.set_type_variation("SecondaryButton", "Button")
	_button_type(t, "SecondaryButton", NAVY_MID, Color("37438a"), Color("222a58"), Color("151b40"), CREAM)
	_host_join_buttons(t)


## Big HOST / JOIN buttons: dark glass normally, YELLOW as soon as they are pressed / selected.
static func _host_join_buttons(t: Theme) -> void:
	var dark_edge := Color(0.04, 0.05, 0.15)
	var gold_edge := Color("c99a0f")
	t.set_type_variation("HostJoinButton", "Button")
	t.set_stylebox("normal", "HostJoinButton", _button_box(Color(0.10, 0.13, 0.32, 0.90), dark_edge, 6, 14, 20))
	t.set_stylebox("hover", "HostJoinButton", _button_box(Color(0.18, 0.23, 0.50, 0.95), dark_edge, 6, 14, 20))
	t.set_stylebox("pressed", "HostJoinButton", _button_box(YELLOW, gold_edge, 2, 18, 16))
	t.set_stylebox("disabled", "HostJoinButton", _button_box(Color(0.18, 0.2, 0.32, 0.8), dark_edge, 6, 14, 20))
	t.set_stylebox("focus", "HostJoinButton", _focus_box())
	t.set_font_size("font_size", "HostJoinButton", 34)
	t.set_color("font_color", "HostJoinButton", CREAM)
	t.set_color("font_hover_color", "HostJoinButton", Color.WHITE)
	t.set_color("font_pressed_color", "HostJoinButton", NAVY)
	t.set_color("font_hover_pressed_color", "HostJoinButton", NAVY)
	t.set_color("font_focus_color", "HostJoinButton", CREAM)
	t.set_color("font_disabled_color", "HostJoinButton", Color("8087ad"))

	t.set_type_variation("HostJoinButtonOn", "Button")
	t.set_stylebox("normal", "HostJoinButtonOn", _button_box(YELLOW, gold_edge, 6, 14, 20))
	t.set_stylebox("hover", "HostJoinButtonOn", _button_box(Color("ffe07a"), gold_edge, 6, 14, 20))
	t.set_stylebox("pressed", "HostJoinButtonOn", _button_box(YELLOW, gold_edge, 2, 18, 16))
	t.set_stylebox("disabled", "HostJoinButtonOn", _button_box(Color("b89a3a"), gold_edge, 6, 14, 20))
	t.set_stylebox("focus", "HostJoinButtonOn", _focus_box())
	t.set_font_size("font_size", "HostJoinButtonOn", 34)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		t.set_color(c, "HostJoinButtonOn", NAVY)


static func _button_type(t: Theme, type_name: String, base: Color, hover: Color, press: Color, edge: Color, text: Color) -> void:
	t.set_stylebox("normal", type_name, _button_box(base, edge, 6, 12, 18))
	t.set_stylebox("hover", type_name, _button_box(hover, edge, 6, 12, 18))
	t.set_stylebox("pressed", type_name, _button_box(press, edge, 2, 16, 14))
	t.set_stylebox("disabled", type_name, _button_box(Color("4a4f6e"), Color("2c3050"), 6, 12, 18))
	t.set_stylebox("focus", type_name, _focus_box())
	t.set_font_size("font_size", type_name, 26)
	t.set_color("font_color", type_name, text)
	t.set_color("font_hover_color", type_name, text)
	t.set_color("font_pressed_color", type_name, text)
	t.set_color("font_hover_pressed_color", type_name, text)
	t.set_color("font_focus_color", type_name, text)
	t.set_color("font_disabled_color", type_name, Color("9097bd"))


static func _button_box(bg: Color, edge: Color, bottom_border: int, margin_top: int, margin_bottom: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(16)
	sb.border_width_bottom = bottom_border
	sb.border_color = edge
	sb.content_margin_left = 32
	sb.content_margin_right = 32
	sb.content_margin_top = margin_top
	sb.content_margin_bottom = margin_bottom
	return sb


static func _focus_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(3)
	sb.border_color = YELLOW
	return sb


# ---------------- Text fields ----------------

static func _style_line_edit(t: Theme) -> void:
	t.set_stylebox("normal", "LineEdit", _field_box(Color("0f1430"), Color("3a4585")))
	t.set_stylebox("focus", "LineEdit", _field_box(Color("0f1430"), ORANGE))
	t.set_stylebox("read_only", "LineEdit", _field_box(Color("0f1430"), Color("2a3160")))
	t.set_font_size("font_size", "LineEdit", 24)
	t.set_color("font_color", "LineEdit", CREAM)
	t.set_color("font_uneditable_color", "LineEdit", MUTED)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.66, 0.69, 0.84, 0.55))
	t.set_color("caret_color", "LineEdit", YELLOW)
	t.set_color("selection_color", "LineEdit", Color(1.0, 0.54, 0.24, 0.45))


static func _field_box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(12)
	sb.set_border_width_all(2)
	sb.border_color = border
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


# ---------------- Panels ----------------

static func _style_panels(t: Theme) -> void:
	var card := StyleBoxFlat.new()
	card.bg_color = Color(0.07, 0.09, 0.22, 0.90)
	card.set_corner_radius_all(28)
	card.set_border_width_all(3)
	card.border_color = Color(1.0, 0.54, 0.24, 0.55)
	card.shadow_color = Color(0, 0, 0, 0.45)
	card.shadow_size = 28
	card.shadow_offset = Vector2(0, 10)
	card.set_content_margin_all(36)
	t.set_stylebox("panel", "PanelContainer", card)

	var hud := StyleBoxFlat.new()
	hud.bg_color = Color(0.07, 0.09, 0.22, 0.78)
	hud.set_corner_radius_all(16)
	hud.set_border_width_all(2)
	hud.border_color = Color(1.0, 0.54, 0.24, 0.45)
	hud.set_content_margin_all(14)
	t.set_type_variation("HudPanel", "PanelContainer")
	t.set_stylebox("panel", "HudPanel", hud)


static func _style_separator(t: Theme) -> void:
	var line := StyleBoxLine.new()
	line.color = Color(1, 1, 1, 0.12)
	line.thickness = 2
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 18)
