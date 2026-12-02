extends Node3D
## Entry point: builds the world (day/night, streamed city, city life) and the network layer.

const SPAWN_POINT := Vector3(33.0, 0.0, 33.0)

var net: NetManager
var chunk_mgr: ChunkManager
var life: CityLife
var day_night: DayNight

var _menu: Control
var _status: Label
var _name_edit: LineEdit
var _addr_edit: LineEdit
var _hud: Label
var _hud_t := 0.0


func _ready() -> void:
	InputSetup.ensure_actions()
	var args := OS.get_cmdline_user_args()
	var dedicated := args.has("--server") or DisplayServer.get_name() == "headless"
	var port: int = CityConfig.DEFAULT_PORT
	for a in args:
		if a.begins_with("--port="):
			port = int(a.substr(7))

	net = NetManager.new()
	net.name = "Net"
	add_child(net)

	if dedicated:
		# the server doesn't need the city: movement is client-authoritative
		net.setup(null)
		var err := net.host(port, true)
		print("Dedicated server on port %d: %s" % [port, error_string(err)])
		return

	CityAssets.load_all()

	day_night = DayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)

	chunk_mgr = ChunkManager.new()
	chunk_mgr.name = "City"
	chunk_mgr.focus_provider = _focus_pos
	add_child(chunk_mgr)

	life = CityLife.new()
	life.name = "Life"
	life.focus_provider = _focus_pos
	add_child(life)

	net.setup(chunk_mgr)
	net.started.connect(_on_started)
	net.failed.connect(_on_failed)

	var cam := Camera3D.new()
	cam.far = 600.0
	add_child(cam)
	cam.look_at_from_position(Vector3(80.0, 35.0, 80.0), Vector3(33.0, 2.0, 33.0))
	cam.make_current()

	_build_ui()


func _focus_pos() -> Vector3:
	var p := net.local_player()
	if p != null:
		return p.global_position
	return SPAWN_POINT


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	_hud = Label.new()
	_hud.position = Vector2(12, 8)
	layer.add_child(_hud)

	_menu = CenterContainer.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_menu)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(320, 0)
	_menu.add_child(box)

	var title := Label.new()
	title.text = "Online City"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Name"
	_name_edit.text = "Player%d" % (randi() % 1000)
	box.add_child(_name_edit)

	_addr_edit = LineEdit.new()
	_addr_edit.placeholder_text = "Server IP"
	_addr_edit.text = "127.0.0.1"
	box.add_child(_addr_edit)

	var host_btn := Button.new()
	host_btn.text = "Host (you + up to 19 friends)"
	host_btn.pressed.connect(_on_host)
	box.add_child(host_btn)

	var join_btn := Button.new()
	join_btn.text = "Join"
	join_btn.pressed.connect(_on_join)
	box.add_child(join_btn)

	_status = Label.new()
	box.add_child(_status)


func _on_host() -> void:
	var err := net.host(CityConfig.DEFAULT_PORT, false, _name_edit.text)
	if err != OK:
		_status.text = "Host failed: %s" % error_string(err)


func _on_join() -> void:
	_status.text = "Connecting..."
	var err := net.join(_addr_edit.text.strip_edges(), CityConfig.DEFAULT_PORT, _name_edit.text)
	if err != OK:
		_status.text = "Join failed: %s" % error_string(err)


func _on_started() -> void:
	_menu.visible = false


func _on_failed(reason: String) -> void:
	_status.text = reason
	_menu.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if _hud == null:
		return
	_hud_t -= delta
	if _hud_t > 0.0:
		return
	_hud_t = 0.5
	_hud.text = "FPS %d | players %d/%d | chunks %d" % [
		Engine.get_frames_per_second(), net.players_root.get_child_count(),
		CityConfig.MAX_PLAYERS, chunk_mgr.chunks.size()]
