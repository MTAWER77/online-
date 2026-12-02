class_name CityPlayer
extends CharacterBody3D
## Third-person player. Movement is client-authoritative (fine for a 20-player co-op/social
## server, NOT cheat-proof). The owner simulates physics; everybody else just interpolates
## the replicated net_pos / net_yaw.

@export var walk_speed := 5.0
@export var sprint_speed := 9.0
@export var jump_velocity := 6.0

var peer_id := 1
var display_name := "Player"
var world: ChunkManager = null

# replicated by the MultiplayerSynchronizer
var net_pos := Vector3.ZERO
var net_yaw := 0.0
var net_speed := 0.0

var _body: Node3D
var _pivot: Node3D
var _yaw := 0.0
var _pitch := -0.25
var _spawn_pos := Vector3.ZERO


func _ready() -> void:
	collision_layer = 2   # players don't collide with each other
	collision_mask = 1
	_spawn_pos = position
	net_pos = position
	_build_visuals()
	_build_sync()
	if is_multiplayer_authority():
		_build_camera()


func _build_visuals() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)

	_body = Node3D.new()
	add_child(_body)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.from_hsv(fmod(float(peer_id) * 0.173, 1.0), 0.65, 0.9)
	var cm := CapsuleMesh.new()
	cm.radius = 0.35
	cm.height = 1.8
	cm.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.position.y = 0.9
	_body.add_child(mi)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.3, 0.15, 0.3)
	var nose := MeshInstance3D.new()
	nose.mesh = bm
	nose.position = Vector3(0.0, 1.45, -0.35)
	_body.add_child(nose)

	if not is_multiplayer_authority():
		var label := Label3D.new()
		label.text = display_name
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.pixel_size = 0.006
		label.position.y = 2.2
		label.no_depth_test = true
		add_child(label)


func _build_sync() -> void:
	var cfg := SceneReplicationConfig.new()
	for p in [":net_pos", ":net_yaw", ":net_speed"]:
		var np := NodePath(p)
		cfg.add_property(np)
		cfg.property_set_spawn(np, true)
		cfg.property_set_replication_mode(np, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	sync.replication_interval = 0.05   # 20 Hz is plenty with interpolation
	add_child(sync)
	sync.set_multiplayer_authority(peer_id)


func _build_camera() -> void:
	_pivot = Node3D.new()
	_pivot.top_level = true
	add_child(_pivot)
	var arm := SpringArm3D.new()
	arm.spring_length = 5.0
	arm.margin = 0.3
	arm.collision_mask = 1
	arm.add_excluded_object(get_rid())
	_pivot.add_child(arm)
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.far = 600.0
	arm.add_child(cam)
	cam.make_current()


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := event as InputEventMouseMotion
		_yaw -= m.relative.x * 0.0025
		_pitch = clampf(_pitch - m.relative.y * 0.0025, -1.2, 0.35)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		var w := clampf(delta * 12.0, 0.0, 1.0)
		position = position.lerp(net_pos, w)
		_body.rotation.y = lerp_angle(_body.rotation.y, net_yaw, w)
		return

	# wait until the chunk under us exists (collision), otherwise we'd fall through
	if world != null and not world.is_ready_at(global_position):
		velocity = Vector3.ZERO
		_update_camera()
		return

	if not is_on_floor():
		velocity.y -= 22.0 * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	var input2 := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Basis(Vector3.UP, _yaw) * Vector3(input2.x, 0.0, input2.y)
	var spd := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	if dir.length() > 0.01:
		dir = dir.normalized()
		velocity.x = dir.x * spd
		velocity.z = dir.z * spd
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 12.0, 0.0, 1.0))
	else:
		velocity.x = move_toward(velocity.x, 0.0, spd * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, spd * 8.0 * delta)
	move_and_slide()

	if global_position.y < -20.0:
		position = _spawn_pos
		velocity = Vector3.ZERO

	net_pos = position
	net_yaw = _body.rotation.y
	net_speed = Vector2(velocity.x, velocity.z).length()
	_update_camera()


func _update_camera() -> void:
	if _pivot == null:
		return
	_pivot.global_position = global_position + Vector3(0.0, 1.6, 0.0)
	_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
