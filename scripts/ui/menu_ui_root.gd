extends Control
## Root of the main-menu UI (the "UIRoot" node in main_menu.tscn).
## It fits the menu to ANY screen: it picks landscape or portrait, scales the whole UI so the
## content always fits (never cut off), and tells main_menu.gd so it can adapt the camera.
##
## Design sizes (in UI units):
##   landscape -> 648 high and at least 920 wide   (16:9, 16:10, 4:3, ultrawide ...)
##   portrait  -> 600 wide and at least 700 high   (phones, tall windows)
## A window that is nearly square (wider than tall by less than 20%) uses the portrait layout.

signal layout_changed(portrait: bool, ui_size: Vector2)

const MenuTheme = preload("res://scripts/ui/menu_theme.gd")

const LAND_H: float = 648.0
const LAND_MIN_W: float = 920.0
const PORT_W: float = 600.0
const PORT_MIN_H: float = 700.0
const PORTRAIT_BELOW_ASPECT: float = 1.2

var portrait: bool = false


func _ready() -> void:
	theme = MenuTheme.build()
	get_viewport().size_changed.connect(apply_layout)
	apply_layout()


func apply_layout() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x < 1.0 or vp.y < 1.0:
		return
	portrait = (vp.x / vp.y) < PORTRAIT_BELOW_ASPECT
	var s: float
	if portrait:
		s = minf(vp.x / PORT_W, vp.y / PORT_MIN_H)
	else:
		s = minf(vp.y / LAND_H, vp.x / LAND_MIN_W)
	s = maxf(s, 0.1)
	scale = Vector2(s, s)
	size = vp / s
	layout_changed.emit(portrait, size)
