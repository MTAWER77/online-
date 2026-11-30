extends Node3D
## Game scene: simple arena + shopping cart + small HUD.
## The session is created in the main menu (scenes/ui/main_menu.tscn); this scene only
## picks up the already-running NetworkManager session.
## Root name "CartSyncTest" + cart name "ShoppingCart" => same RPC path on both machines:
## /root/CartSyncTest/ShoppingCart/CartSync
##
## HOST   : A/D steer + SPACE jump
## CLIENT : W gas + S brake (inputs are sent to the host)
## F3 = debug info, ESC / LEAVE = back to menu

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"
const CART_SCENE_PATHS: Array = [
	"res://scenes/vehicles/shopping_cart.tscn",
]
const LEVEL_SCENE: String = "res://scenes/levels/level_01_proto.tscn"
const INFO_INTERVAL_SEC: float = 0.2
const ARENA_HALF: float = 25.0
const _CS = NetworkConfig.ConnectionState

@onready var _camera: Camera3D = %Camera
@onready var _sun: DirectionalLight3D = %Sun
@onready var _hud_root: Control = %HudRoot
@onready var _leave_button: Button = %LeaveButton
@onready var _status_label: Label = %StatusLabel
@onready var _info_label: Label = %InfoLabel
@onready var _help_label: Label = %HelpLabel

var _note: String = ""
var _info_accum: float = 0.0
var _spawn_xf: Transform3D = Transform3D.IDENTITY
var _has_level: bool = false


func _ready() -> void:
	_sun.rotation_degrees = Vector3(-55.0, 30.0, 0.0)
	if not _load_level():
		_build_decor()
	_hud_root.theme = UITheme.build()
	_info_label.visible = false
	_leave_button.pressed.connect(_leave)
	NetworkEvents.connection_state_changed.connect(_on_any_state_event.unbind(2))
	NetworkEvents.connection_failed.connect(_on_connection_failed)
	NetworkEvents.server_disconnected.connect(_on_server_disconnected)
	NetworkEvents.player_connected.connect(_on_player_joined)
	NetworkEvents.player_disconnected.connect(_on_player_left)
	NetworkEvents.session_ended.connect(_on_session_ended)
	_load_cart()
	_refresh_ui()
	_fade_in()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F3:
		_info_label.visible = not _info_label.visible


func _process(delta: float) -> void:
	if not _info_label.visible:
		return
	_info_accum += delta
	if _info_accum >= INFO_INTERVAL_SEC:
		_info_accum = 0.0
		_refresh_info()


# ---------------- المستوى ----------------
# Both host and client run this same code, so both build the same world.
# Hazards only hurt on the host; all motion follows the shared network clock (LevelTime).

func _load_level() -> bool:
	if not ResourceLoader.exists(LEVEL_SCENE):
		push_warning("CartSyncTest: level not found (%s) - using the old arena." % LEVEL_SCENE)
		return false
	var scene: PackedScene = load(LEVEL_SCENE) as PackedScene
	if scene == null:
		return false
	var level: Node3D = scene.instantiate() as Node3D
	if level == null:
		return false
	level.name = "Level"
	add_child(level)
	var old_floor: Node = get_node_or_null("Floor")
	if old_floor != null:
		old_floor.free()
	var spawn: Node3D = level.get_node_or_null("PlayerSpawn") as Node3D
	if spawn != null:
		_spawn_xf = spawn.global_transform
	_has_level = true
	return true

# ---------------- العربية ----------------

func _load_cart() -> void:
	for candidate: String in CART_SCENE_PATHS:
		if not ResourceLoader.exists(candidate):
			continue
		var scene: PackedScene = load(candidate) as PackedScene
		if scene == null:
			continue
		var cart: Node3D = scene.instantiate() as Node3D
		if cart == null:
			continue
		cart.name = "ShoppingCart"
		if _has_level:
			cart.transform = _spawn_xf
		add_child(cart)
		print("CartSyncTest: cart loaded from ", candidate)
		return
	push_warning("CartSyncTest: cart scene not found (looked in %s) — no cart in the test world." % str(CART_SCENE_PATHS))


func _get_cart() -> Node3D:
	for child: Node in get_children():
		if child is Node3D and child.is_in_group("cart"):
			return child as Node3D
	return null


func _get_cart_sync() -> CartSync:
	var cart: Node3D = _get_cart()
	if cart == null:
		return null
	return cart.get_node_or_null("CartSync") as CartSync

# ---------------- HUD ----------------

func _leave() -> void:
	NetworkManager.disconnect_session()
	get_tree().change_scene_to_file(MENU_SCENE)


func _fade_in() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var rect := ColorRect.new()
	rect.color = Color(0.07, 0.09, 0.24, 1.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw := create_tween()
	tw.tween_property(rect, "modulate:a", 0.0, 0.6)
	tw.tween_callback(layer.queue_free)


func _on_any_state_event() -> void:
	_refresh_ui()


func _on_connection_failed(reason: String) -> void:
	_set_note("Connection failed: %s" % reason)


func _on_server_disconnected() -> void:
	_set_note("Host disconnected")


func _on_player_joined(_peer_id: int) -> void:
	_set_note("Player joined")


func _on_player_left(_peer_id: int) -> void:
	_set_note("Player left")


func _on_session_ended() -> void:
	_set_note("Session ended")


func _set_note(text: String) -> void:
	_note = text
	_refresh_ui()


func _refresh_ui() -> void:
	var state: int = NetworkManager.get_state()
	var text: String = "OFFLINE"
	var help: String = "Offline: A/D steer, W gas, S brake, SPACE jump"
	if state == _CS.HOSTING:
		text = "HOSTING"
		help = "You are HOST:  A / D = steer   |   SPACE = jump"
	elif state == _CS.CONNECTED:
		text = "CONNECTED"
		help = "You are CLIENT:  W = gas   |   S = brake"
	elif state == _CS.CONNECTING:
		text = "CONNECTING..."
	if not _note.is_empty():
		text += "  -  " + _note
	_status_label.text = text
	_help_label.text = help + "   |   F3 = debug   |   ESC = leave"
	_refresh_info()


func _refresh_info() -> void:
	var clock: NetworkClock = NetworkManager.get_clock()
	var text: String = ""
	if clock != null:
		text += "Clock: %s | RTT %.1f ms\n" % [clock.get_state_text(), clock.get_rtt_ms()]
	text += "Local Peer: %d\n" % NetworkManager.get_local_peer_id()
	var cart: Node3D = _get_cart()
	if cart == null:
		text += "NO CART IN SCENE"
	else:
		var pos: Vector3 = cart.global_position
		text += "Cart pos(%.2f, %.2f, %.2f)\n" % [pos.x, pos.y, pos.z]
		var sync: CartSync = _get_cart_sync()
		if sync != null:
			var s: Dictionary = sync.get_stats()
			text += "sent %d | recv %d | rej %d | in %d | buf %d | peers %d | ext %d\n" % [
				int(s["sent"]), int(s["received"]), int(s["rejected"]), int(s["inputs"]),
				int(s["buffered"]), int(s["peers"]), int(s["extrapolations"])]
	_info_label.text = text

# ---------------- ديكور العالم (محلي بالكامل، بدون شبكة) ----------------

func _build_decor() -> void:
	var decor: Node3D = Node3D.new()
	decor.name = "Decor"
	add_child(decor)
	var wall_len: float = ARENA_HALF * 2.0 + 2.0
	var wall_color: Color = Color(0.5, 0.5, 0.55)
	_add_box(decor, Vector3(ARENA_HALF + 0.5, 1.5, 0.0), Vector3(1.0, 3.0, wall_len), wall_color)
	_add_box(decor, Vector3(-ARENA_HALF - 0.5, 1.5, 0.0), Vector3(1.0, 3.0, wall_len), wall_color)
	_add_box(decor, Vector3(0.0, 1.5, ARENA_HALF + 0.5), Vector3(wall_len, 3.0, 1.0), wall_color)
	_add_box(decor, Vector3(0.0, 1.5, -ARENA_HALF - 0.5), Vector3(wall_len, 3.0, 1.0), wall_color)
	for i: int in 8:
		var angle: float = TAU * float(i) / 8.0
		var pos: Vector3 = Vector3(cos(angle) * 12.0, 1.5, sin(angle) * 12.0)
		_add_box(decor, pos, Vector3(1.5, 3.0, 1.5), Color.from_hsv(float(i) / 8.0, 0.7, 0.9))


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = pos
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	var mesh: MeshInstance3D = MeshInstance3D.new()
	var box_mesh: BoxMesh = BoxMesh.new()
	box_mesh.size = size
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	box_mesh.material = mat
	mesh.mesh = box_mesh
	body.add_child(shape)
	body.add_child(mesh)
	parent.add_child(body)
