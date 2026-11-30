extends Node3D
## "Cart Together" main menu (supermarket-receipt edition) - LOGIC ONLY.
## The menu is a printed till receipt sliding out over a night-time supermarket aisle, with the
## real two-player cart hopping on the spot. Everything is a node in main_menu.tscn:
##   Scenery  (menu_market_world.gd)  -> aisle, shelves, lights, signs, price tags, cart
##   UI/UIRoot/Receipt                -> logo, menu lines, room-code boxes, barcode (responsive)
## This script wires the buttons, runs host / join, and adapts the camera + layout to the screen.
##
## CREATE ROOM shows a room code to share, JOIN ROOM has a ROOM CODE box. The connection is made
## here (NetworkManager is an autoload and survives the scene change).

const JoinCode = preload("res://scripts/ui/join_code.gd")
const GAME_SCENE: String = "res://scenes/multiplayer/cart_sync_test.tscn"
## Put your Discord invite here to show the DISCORD button (bottom-right). Empty = hidden.
const DISCORD_URL: String = ""
const _CS = NetworkConfig.ConnectionState

# Status text sits on paper, so it uses dark inks.
const C_INFO := Color("17151c")
const C_OK := Color("1f7a4d")
const C_ERR := Color("c0261c")
const C_WARN := Color("8a5a00")
const C_DIM := Color(0.09, 0.08, 0.11, 0.6)

enum Mode { NONE, HOST, JOIN, SETTINGS }

## Wide screens: vertical FOV 48. Narrower than 16:9: keep the SAME horizontal view instead,
## so the cart never slides under the menu on 16:10 / 4:3 / tablets.
const LAND_FOV_V: float = 48.0
const WIDE_ASPECT: float = 16.0 / 9.0

@onready var _ui_root: Control = %UIRoot
@onready var _receipt: MarginContainer = %Receipt
@onready var _hints: Control = %Hints
@onready var _logo: TextureRect = %Logo
@onready var _version: Label = %Version
@onready var _camera: Camera3D = %Camera

@onready var _btn_create: Button = %CreateButton
@onready var _btn_join: Button = %JoinButton
@onready var _btn_settings: Button = %SettingsButton
@onready var _btn_exit: Button = %ExitButton
@onready var _host_extras: Control = %HostExtras
@onready var _host_code_edit: LineEdit = %HostCodeEdit
@onready var _join_edit: LineEdit = %JoinEdit
@onready var _join_go: Button = %JoinGoButton
@onready var _settings_extras: Control = %SettingsExtras
@onready var _status: Label = %Status
@onready var _copy_btn: Button = %CopyButton
@onready var _host_go: Button = %HostGoButton

var _items: Array = []       # [{btn, bar, mode, on}]
var _mode: int = Mode.NONE
var _joining: bool = false
var _entering: bool = false
var _host_code: String = ""
var _refresh_queued: bool = false
var _portrait: bool = false
var _intro_done: bool = false

var _cam_base: Vector3 = Vector3.ZERO
var _cam_right: Vector3 = Vector3.RIGHT
var _parallax: Vector2 = Vector2.ZERO
var _t: float = 0.0


func _ready() -> void:
	if NetworkManager.get_state() != _CS.DISCONNECTED:
		NetworkManager.disconnect_session()
	_host_code = _make_host_code()
	_host_code_edit.text = _host_code

	_setup_menu_items()
	_setup_controls()
	_logo.resized.connect(func() -> void: _logo.pivot_offset = _logo.size * 0.5)

	NetworkEvents.connected_to_host.connect(_on_connected_to_host)
	NetworkEvents.connection_failed.connect(_on_connection_failed)

	_ui_root.layout_changed.connect(_on_layout_changed)
	_ui_root.apply_layout()
	_btn_create.grab_focus.call_deferred()
	_play_intro.call_deferred()


func _process(delta: float) -> void:
	_t += delta
	var view_size: Vector2 = get_viewport().get_visible_rect().size
	var m: Vector2 = get_viewport().get_mouse_position() / view_size - Vector2(0.5, 0.5)
	m = m.clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5))
	_parallax = _parallax.lerp(m, 1.0 - exp(-4.0 * delta))
	var side: float = _parallax.x * 0.3 + sin(_t * 0.35) * 0.15
	var lift: float = -_parallax.y * 0.18 + sin(_t * 0.27) * 0.04
	_camera.position = _cam_base + _cam_right * side + Vector3.UP * lift


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		if _joining:
			_cancel_join()
		elif _mode != Mode.NONE:
			_close_panel()
		get_viewport().set_input_as_handled()


# ======================================================================
#  Wiring (the nodes themselves live in main_menu.tscn)
# ======================================================================

func _setup_menu_items() -> void:
	# EXIT makes no sense in a browser.
	if OS.has_feature("web"):
		_btn_exit.queue_free()
		_btn_exit = null

	_btn_create.pressed.connect(func() -> void: _select_mode(Mode.HOST))
	_btn_join.pressed.connect(func() -> void: _select_mode(Mode.JOIN))
	_btn_settings.pressed.connect(func() -> void: _select_mode(Mode.SETTINGS))
	if _btn_exit != null:
		_btn_exit.pressed.connect(func() -> void: get_tree().quit())

	var defs: Array = [[_btn_create, Mode.HOST], [_btn_join, Mode.JOIN], [_btn_settings, Mode.SETTINGS], [_btn_exit, Mode.NONE]]
	for d: Array in defs:
		var b: Button = d[0]
		if b == null:
			continue
		var bar: Control = b.get_node("Bar")
		_items.append({"btn": b, "bar": bar, "mode": int(d[1]), "on": false})
		b.focus_entered.connect(_queue_refresh)
		b.focus_exited.connect(_queue_refresh)
		b.mouse_entered.connect(func() -> void:
			if not (get_viewport().gui_get_focus_owner() is LineEdit):
				b.grab_focus())


func _setup_controls() -> void:
	_copy_btn.pressed.connect(_on_copy_pressed)
	_host_go.pressed.connect(_start_host)

	_join_edit.text_changed.connect(_on_code_changed)
	_join_edit.text_submitted.connect(func(_t: String) -> void: _on_join_go())
	_join_edit.focus_entered.connect(func() -> void:
		if _mode != Mode.JOIN:
			_select_mode(Mode.JOIN))
	_join_go.pressed.connect(_on_join_go)

	var vol: HSlider = %VolumeSlider
	vol.value = db_to_linear(AudioServer.get_bus_volume_db(0))
	vol.value_changed.connect(func(v: float) -> void:
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(0, v <= 0.001))

	var fs: Button = %FullscreenCheck
	fs.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs.toggled.connect(func(on: bool) -> void:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED))

	var discord: Button = %DiscordButton
	discord.visible = DISCORD_URL != ""
	discord.pressed.connect(func() -> void: OS.shell_open(DISCORD_URL))


func _queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	_refresh_bars.call_deferred()


func _refresh_bars() -> void:
	_refresh_queued = false
	for it: Dictionary in _items:
		var btn: Button = it["btn"]
		var want: bool = btn.has_focus() or (int(it["mode"]) != Mode.NONE and int(it["mode"]) == _mode)
		if want == bool(it["on"]):
			continue
		it["on"] = want
		var bar: Control = it["bar"]
		var tw := bar.create_tween()
		tw.tween_property(bar, "amount", 1.0 if want else 0.0, 0.16).set_trans(Tween.TRANS_BACK if want else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## The receipt prints in from above, then the logo gets "stamped" onto it.
func _play_intro() -> void:
	await get_tree().process_frame
	var target_y: float = _receipt.position.y
	_receipt.position.y = target_y - _receipt.size.y - 60.0
	_logo.modulate.a = 0.0
	_logo.scale = Vector2(1.35, 1.35)
	var tw := create_tween()
	tw.tween_property(_receipt, "position:y", target_y, 0.85).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_logo, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(_logo, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_intro_done = true
		_place_receipt(_portrait, _ui_root.size)
		var sway := create_tween().set_loops()
		sway.tween_property(_logo, "rotation_degrees", 0.8, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		sway.tween_property(_logo, "rotation_degrees", -0.8, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT))


# ======================================================================
#  Screen adaptation (UI units come from menu_ui_root.gd)
# ======================================================================

func _on_layout_changed(portrait: bool, ui_size: Vector2) -> void:
	_portrait = portrait
	_hints.visible = not portrait

	# The logo keeps its real proportions.
	var aspect: float = 2.16
	if _logo.texture != null:
		var ts: Vector2 = _logo.texture.get_size()
		if ts.y > 0.0:
			aspect = ts.x / ts.y
	_logo.custom_minimum_size = Vector2(320.0, 320.0 / aspect)
	_place_receipt(portrait, ui_size)
	_setup_camera(portrait, ui_size)


## Landscape: the receipt hangs at the top-left. Portrait: it is centred at the top.
func _place_receipt(portrait: bool, ui_size: Vector2) -> void:
	if not _intro_done and _receipt.position.y < 0.0:
		return  # the intro tween owns the position while the paper is printing
	if portrait:
		_receipt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 0)
		_receipt.grow_horizontal = Control.GROW_DIRECTION_BOTH
		var h: float = _receipt.get_combined_minimum_size().y
		_receipt.offset_top = 14.0
		_receipt.offset_bottom = 14.0 + h
	else:
		_receipt.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 0)
		_receipt.grow_horizontal = Control.GROW_DIRECTION_END
		_receipt.position = Vector2(clampf(ui_size.x * 0.06, 40.0, 120.0), 10.0)


func _setup_camera(portrait: bool, ui_size: Vector2) -> void:
	var aspect_vp: float = ui_size.x / maxf(ui_size.y, 1.0)
	var eye := Vector3(0.0, 1.45, -5.6)
	if portrait:
		# Keep the same width of aisle, and tilt up so the cart sits in the free space under the receipt.
		_camera.keep_aspect = Camera3D.KEEP_WIDTH
		_camera.fov = 58.0
		var half_h: float = tan(deg_to_rad(29.0)) / maxf(aspect_vp, 0.1)  # tan of half the vertical fov
		var cart_frac: float = clampf((600.0 + (ui_size.y - 600.0) * 0.5) / ui_size.y, 0.55, 0.85)
		var tilt: float = (cart_frac - 0.5) * 2.0 * half_h * 5.6
		_camera.look_at_from_position(eye, Vector3(0.0, 1.05 + clampf(tilt, 0.0, 3.2), 0.0), Vector3.UP)
	else:
		if aspect_vp >= WIDE_ASPECT:
			_camera.keep_aspect = Camera3D.KEEP_HEIGHT
			_camera.fov = LAND_FOV_V
		else:
			_camera.keep_aspect = Camera3D.KEEP_WIDTH
			_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(LAND_FOV_V) * 0.5) * WIDE_ASPECT))
		_camera.look_at_from_position(eye, Vector3(0.0, 1.05, 0.0), Vector3.UP)
		# slide the view so the cart sits to the right of the receipt
		_camera.translate_object_local(Vector3(-2.0, 0.0, 0.0))
	_cam_base = _camera.position
	_cam_right = _camera.global_transform.basis.x


# ======================================================================
#  CREATE / JOIN logic
# ======================================================================

func _select_mode(mode: int) -> void:
	if _joining or _entering:
		return
	if mode == _mode:
		_close_panel()
		return
	_mode = mode
	_host_extras.visible = mode == Mode.HOST
	_settings_extras.visible = mode == Mode.SETTINGS
	_set_status("", C_INFO)
	if mode == Mode.HOST:
		_set_status("Share this code with your friend, then press GO.", C_INFO)
	elif mode == Mode.JOIN:
		_set_status("Type your friend's room code, then press GO.", C_INFO)
		if not _join_edit.has_focus():
			_join_edit.grab_focus()
	_queue_refresh()


func _close_panel() -> void:
	_mode = Mode.NONE
	_host_extras.visible = false
	_settings_extras.visible = false
	_set_status("", C_INFO)
	if _join_edit.has_focus():
		_btn_join.grab_focus()
	_queue_refresh()


func _on_join_go() -> void:
	if _entering:
		return
	if _joining:
		_cancel_join()
	else:
		_start_join()


func _start_host() -> void:
	if _entering:
		return
	var err: Error = NetworkManager.host_game(NetworkConfig.DEFAULT_PORT)
	if err != OK:
		_set_status("Could not host: %s" % error_string(err), C_ERR)
		return
	_set_status("Room created - loading...", C_OK)
	_enter_game()


func _start_join() -> void:
	var target: Dictionary = JoinCode.parse(_join_edit.text)
	if not bool(target.get("ok", false)):
		_set_status(str(target.get("error", "That code doesn't look right")), C_ERR)
		return
	var err: Error = NetworkManager.join_game(str(target["ip"]), int(target["port"]))
	if err != OK:
		_set_status("Could not connect: %s" % error_string(err), C_ERR)
		return
	_set_joining(true)
	_set_status("Connecting...", C_WARN)


func _cancel_join() -> void:
	NetworkManager.disconnect_session()
	_set_joining(false)
	_set_status("Cancelled", C_DIM)


func _set_joining(joining: bool) -> void:
	_joining = joining
	_join_edit.editable = not joining
	_join_go.text = "CANCEL" if joining else "GO"
	_btn_create.disabled = joining
	_btn_join.disabled = joining


func _on_connected_to_host() -> void:
	_set_status("Connected! Loading...", C_OK)
	_enter_game()


func _on_connection_failed(reason: String) -> void:
	_set_joining(false)
	var msg: String = "Connection failed"
	if reason != "":
		msg += ": " + reason
	_set_status(msg, C_ERR)


func _enter_game() -> void:
	if _entering:
		return
	_entering = true
	var err: Error = get_tree().change_scene_to_file(GAME_SCENE)
	if err != OK:
		_entering = false
		NetworkManager.disconnect_session()
		_set_joining(false)
		_set_status("Could not load the game scene", C_ERR)


func _on_copy_pressed() -> void:
	DisplayServer.clipboard_set(_host_code)
	_set_status("Code copied!", C_OK)


## Uppercase what the player types in a code (but leave typed IP addresses alone).
func _on_code_changed(new_text: String) -> void:
	if new_text.contains(".") or new_text.contains(":"):
		return
	var up: String = new_text.to_upper()
	if up != new_text:
		var caret: int = _join_edit.caret_column
		_join_edit.text = up
		_join_edit.caret_column = caret


func _set_status(text: String, color: Color) -> void:
	_status.text = text
	_status.visible = text != ""
	_status.add_theme_color_override("font_color", color)


## The code the host shares: this PC's LAN address + the default port.
func _make_host_code() -> String:
	var found: Array[String] = []
	var rx := RegEx.new()
	rx.compile("^\\d{1,3}(\\.\\d{1,3}){3}$")
	for a: String in IP.get_local_addresses():
		if rx.search(a) == null:
			continue
		if a.begins_with("127.") or a.begins_with("169.254."):
			continue
		found.append(a)
	found.sort_custom(func(x: String, y: String) -> bool:
		return _ip_score(x) < _ip_score(y))
	var ip: String = "127.0.0.1" if found.is_empty() else found[0]
	return JoinCode.encode(ip, NetworkConfig.DEFAULT_PORT)


## Lower = better. Pushes VirtualBox / Docker / hotspot adapters to the back so the code uses the real LAN address.
static func _ip_score(a: String) -> int:
	if a.begins_with("192.168.56.") or a.begins_with("192.168.99.") or a.begins_with("192.168.137."):
		return 9
	if a.begins_with("192.168."):
		return 0
	if a.begins_with("10."):
		return 1
	if a.begins_with("172."):
		return 5
	return 3
