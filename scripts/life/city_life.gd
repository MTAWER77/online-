class_name CityLife
extends Node3D
## Cosmetic "life": cars on the lanes (with traffic lights) and pedestrians on the sidewalks.
## Nothing here is networked: every client simulates its own copy near its own player, and the
## traffic lights follow the system clock so they are in sync between players.
## The kit has no car/character meshes, so these are placeholder boxes/capsules (MultiMesh).

@export var car_count := 60
@export var ped_count := 120
@export var recycle_radius := 170.0

const P := CityConfig.CELL_SIZE
const LANE_IN := 1.5
const LANE_OUT := 4.5
const CORNER := 7.5
const LIGHT_PERIOD := 34.0
const DIRS := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
const CAR_COLORS := [Color(0.75, 0.1, 0.1), Color(0.1, 0.25, 0.7), Color(0.85, 0.85, 0.85), Color(0.1, 0.1, 0.1), Color(0.9, 0.75, 0.1), Color(0.2, 0.5, 0.3)]

var focus_provider: Callable = Callable()
var _rng := RandomNumberGenerator.new()
var _cars: Array = []
var _peds: Array = []
var _car_mm: MultiMesh
var _ped_mm: MultiMesh
var _recycle_t := 0.0
var _inited := false


func _ready() -> void:
	_rng.randomize()
	var car_mesh := BoxMesh.new()
	car_mesh.size = Vector3(1.9, 1.4, 4.4)
	var car_mat := StandardMaterial3D.new()
	car_mat.vertex_color_use_as_albedo = true
	car_mat.roughness = 0.35
	car_mat.metallic = 0.4
	car_mesh.material = car_mat
	_car_mm = _make_mm(car_mesh, car_count)

	var ped_mesh := CapsuleMesh.new()
	ped_mesh.radius = 0.25
	ped_mesh.height = 1.7
	var ped_mat := StandardMaterial3D.new()
	ped_mat.vertex_color_use_as_albedo = true
	ped_mesh.material = ped_mat
	_ped_mm = _make_mm(ped_mesh, ped_count)


func _make_mm(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mm


func _focus() -> Vector3:
	if focus_provider.is_valid():
		return focus_provider.call()
	return Vector3.ZERO


func _process(delta: float) -> void:
	var dt := minf(delta, 0.1)
	var f := _focus()
	if not _inited:
		_init_agents(f)
		_inited = true
	_update_cars(dt)
	_update_peds(dt)
	_recycle_t -= dt
	if _recycle_t <= 0.0:
		_recycle_t = 1.0
		_recycle(f)


func _init_agents(f: Vector3) -> void:
	for i in car_count:
		var car := _new_car(i)
		_respawn_car(car, f, true)
		_cars.append(car)
		_car_mm.set_instance_color(i, CAR_COLORS[_rng.randi() % CAR_COLORS.size()])
	for i in ped_count:
		var ped := _new_ped(i)
		_respawn_ped(ped, f, true)
		_peds.append(ped)
		_ped_mm.set_instance_color(i, Color.from_hsv(_rng.randf(), 0.5, _rng.randf_range(0.4, 0.95)))


func _recycle(f: Vector3) -> void:
	var f2 := Vector2(f.x, f.z)
	for car in _cars:
		if (car["pos"] as Vector2).distance_to(f2) > recycle_radius:
			_respawn_car(car, f, false)
	for ped in _peds:
		if (ped["pos"] as Vector2).distance_to(f2) > recycle_radius:
			_respawn_ped(ped, f, false)


# --- traffic lights (system-clock driven) ---------------------------------------

func _light_t() -> float:
	return fposmod(Time.get_unix_time_from_system(), LIGHT_PERIOD)


## 14 s green X, 3 s all red, 14 s green Z, 3 s all red.
func _is_green(axis_x: bool) -> bool:
	var t := _light_t()
	if axis_x:
		return t < 14.0
	return t >= 17.0 and t < 31.0


## Pedestrians only START crossing a road while its cars are red (and stay red long enough).
func _ped_may_cross(road_axis_x: bool) -> bool:
	var t := _light_t()
	if road_axis_x:
		return t >= 14.0 and t < 20.0
	return t < 6.0 or t >= 31.0


# --- cars ---------------------------------------------------------------------------

func _lane_pt(node: Vector2i, d: Vector2, off: float, along: float) -> Vector2:
	var c := Vector2(node.x * P, node.y * P)
	var right := Vector2(-d.y, d.x)   # right-hand traffic
	return c + d * along + right * off


func _yaw_of(v: Vector2) -> float:
	return atan2(-v.x, -v.y)


func _new_car(id: int) -> Dictionary:
	return {"id": id, "node": Vector2i.ZERO, "dir": Vector2(1, 0), "off": LANE_IN, "phase": 0,
		"pos": Vector2.ZERO, "yaw": 0.0, "speed": 0.0, "cruise": 10.0, "t": 0.0,
		"p0": Vector2.ZERO, "p1": Vector2.ZERO, "p2": Vector2.ZERO, "seg_len": 1.0,
		"nd": Vector2(1, 0), "noff": LANE_IN}


func _place_car(car: Dictionary, node: Vector2i) -> void:
	var d: Vector2 = DIRS[_rng.randi() % 4]
	var off := LANE_IN if _rng.randf() < 0.5 else LANE_OUT
	car["dir"] = d
	car["off"] = off
	car["node"] = node
	car["phase"] = 0
	car["pos"] = _lane_pt(node, d, off, -9.0 - _rng.randf_range(2.0, 46.0))
	car["yaw"] = _yaw_of(d)
	car["speed"] = 0.0
	car["cruise"] = _rng.randf_range(8.0, 13.0)


func _respawn_car(car: Dictionary, f: Vector3, anywhere: bool) -> void:
	var fc := ChunkManager.world_to_cell(f)
	for attempt in 6:
		_place_car(car, fc + Vector2i(_rng.randi_range(-2, 2), _rng.randi_range(-2, 2)))
		var d := (car["pos"] as Vector2).distance_to(Vector2(f.x, f.z))
		if anywhere or (d > 80.0 and d < recycle_radius - 10.0):
			return


func _lane_key(car: Dictionary) -> Vector4i:
	var n: Vector2i = car["node"]
	var d: Vector2 = car["dir"]
	return Vector4i(n.x, n.y, int(d.x) * 2 + int(d.y), int(float(car["off"]) * 10.0))


func _update_cars(dt: float) -> void:
	var lanes: Dictionary = {}
	for c in _cars:
		if int(c["phase"]) == 0:
			var k := _lane_key(c)
			if not lanes.has(k):
				lanes[k] = []
			lanes[k].append(c)
	for i in _cars.size():
		var car: Dictionary = _cars[i]
		_step_car(car, dt, lanes)
		var p: Vector2 = car["pos"]
		_car_mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(car["yaw"])), Vector3(p.x, 0.55, p.y)))


func _step_car(car: Dictionary, dt: float, lanes: Dictionary) -> void:
	var d: Vector2 = car["dir"]
	var pos: Vector2 = car["pos"]
	var speed: float = car["speed"]
	var cruise: float = car["cruise"]

	if int(car["phase"]) == 0:
		var node: Vector2i = car["node"]
		var entry := _lane_pt(node, d, float(car["off"]), -9.0)
		var dist := (entry - pos).dot(d)
		var desired := cruise
		if not _is_green(d.x != 0.0) and dist < 16.0:
			desired = minf(desired, maxf(0.0, (dist - 0.8) * 1.4))
		var group: Array = lanes.get(_lane_key(car), [])
		for other in group:
			if int(other["id"]) == int(car["id"]):
				continue
			var gap := ((other["pos"] as Vector2) - pos).dot(d)
			if gap > 0.0 and gap < 11.0:
				desired = minf(desired, maxf(0.0, (gap - 5.5) * 1.2))
		speed = move_toward(speed, desired, (4.0 if desired > speed else 14.0) * dt)
		var step := speed * dt
		car["speed"] = speed
		if dist <= step + 0.02:
			_begin_turn(car, entry)
			return
		car["pos"] = pos + d * step
		car["yaw"] = lerp_angle(float(car["yaw"]), _yaw_of(d), clampf(dt * 6.0, 0.0, 1.0))
	else:
		speed = move_toward(speed, cruise * 0.55, 6.0 * dt)
		car["speed"] = speed
		var t: float = float(car["t"]) + speed * dt / float(car["seg_len"])
		var p0: Vector2 = car["p0"]
		var p1: Vector2 = car["p1"]
		var p2: Vector2 = car["p2"]
		if t >= 1.0:
			car["pos"] = p2
			car["dir"] = car["nd"]
			car["off"] = car["noff"]
			car["node"] = (car["node"] as Vector2i) + Vector2i(car["nd"] as Vector2)
			car["phase"] = 0
			return
		var u := 1.0 - t
		car["pos"] = p0 * (u * u) + p1 * (2.0 * u * t) + p2 * (t * t)
		car["t"] = t
		var tang := ((p1 - p0) * (2.0 * u) + (p2 - p1) * (2.0 * t)).normalized()
		car["yaw"] = lerp_angle(float(car["yaw"]), _yaw_of(tang), clampf(dt * 8.0, 0.0, 1.0))


## Entering an intersection: quadratic Bezier from the stop line to the exit lane.
func _begin_turn(car: Dictionary, entry: Vector2) -> void:
	var d: Vector2 = car["dir"]
	var node: Vector2i = car["node"]
	var off: float = car["off"]
	var right := Vector2(-d.y, d.x)
	var roll := _rng.randf()
	var nd := d
	var noff := off
	if roll < 0.2:
		nd = right
		noff = LANE_OUT
	elif roll < 0.4:
		nd = -right
		noff = LANE_IN
	var c := Vector2(node.x * P, node.y * P)
	var right2 := Vector2(-nd.y, nd.x)
	var exit_pt := c + nd * 9.0 + right2 * noff
	var ctrl := (entry + exit_pt) * 0.5
	if nd != d:
		ctrl = c + right * off + right2 * noff   # where the two lane lines cross
	car["phase"] = 1
	car["t"] = 0.0
	car["p0"] = entry
	car["p1"] = ctrl
	car["p2"] = exit_pt
	car["nd"] = nd
	car["noff"] = noff
	car["seg_len"] = maxf(0.5, (2.0 * entry.distance_to(exit_pt) + entry.distance_to(ctrl) + ctrl.distance_to(exit_pt)) / 3.0)


# --- pedestrians ----------------------------------------------------------------------
# A pedestrian walks between sidewalk corners: (cell, sx, sz) is the corner of the
# intersection at cell*P offset by (sx*7.5, sz*7.5).

func _corner(c: Vector2i, sx: int, sz: int) -> Vector2:
	return Vector2(c.x * P + sx * CORNER, c.y * P + sz * CORNER)


func _new_ped(id: int) -> Dictionary:
	return {"id": id, "pos": Vector2.ZERO, "tcell": Vector2i.ZERO, "tsx": 1, "tsz": 1,
		"pcell": Vector2i(999999, 999999), "psx": 1, "psz": 1, "kind": 0, "speed": 1.4, "phase": 0.0}


func _respawn_ped(ped: Dictionary, f: Vector3, anywhere: bool) -> void:
	var fc := ChunkManager.world_to_cell(f)
	for attempt in 6:
		var c := fc + Vector2i(_rng.randi_range(-2, 2), _rng.randi_range(-2, 2))
		var sx := 1 if _rng.randf() < 0.5 else -1
		var sz := 1 if _rng.randf() < 0.5 else -1
		ped["tcell"] = c
		ped["tsx"] = sx
		ped["tsz"] = sz
		ped["pos"] = _corner(c, sx, sz)
		ped["speed"] = _rng.randf_range(1.1, 1.7)
		ped["pcell"] = Vector2i(999999, 999999)
		_ped_next(ped)
		var d := (ped["pos"] as Vector2).distance_to(Vector2(f.x, f.z))
		if anywhere or (d > 60.0 and d < recycle_radius - 10.0):
			return


## Pick the next corner. kind: 0 = along a sidewalk, 1 = crossing the road that runs along Z,
## 2 = crossing the road that runs along X.
func _ped_next(ped: Dictionary) -> void:
	var c: Vector2i = ped["tcell"]
	var sx: int = ped["tsx"]
	var sz: int = ped["tsz"]
	var pc: Vector2i = ped["pcell"]
	var psx: int = ped["psx"]
	var psz: int = ped["psz"]
	var nc := c
	var nsx := sx
	var nsz := sz
	var kind := 0
	for attempt in 3:
		var r := _rng.randf() * 10.0
		nc = c
		nsx = sx
		nsz = sz
		if r < 1.5:
			nsx = -sx
			kind = 1
		elif r < 3.0:
			nsz = -sz
			kind = 2
		elif r < 6.5:
			nc = c + Vector2i(sx, 0)
			nsx = -sx
			kind = 0
		else:
			nc = c + Vector2i(0, sz)
			nsz = -sz
			kind = 0
		var back := (nc == pc and nsx == psx and nsz == psz)
		if not back or _rng.randf() < 0.1:
			break
	ped["pcell"] = c
	ped["psx"] = sx
	ped["psz"] = sz
	ped["tcell"] = nc
	ped["tsx"] = nsx
	ped["tsz"] = nsz
	ped["kind"] = kind


func _update_peds(dt: float) -> void:
	for i in _peds.size():
		var ped: Dictionary = _peds[i]
		_step_ped(ped, dt)
		var p: Vector2 = ped["pos"]
		var y := 0.85 + sin(float(ped["phase"])) * 0.04
		_ped_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p.x, y, p.y)))


func _step_ped(ped: Dictionary, dt: float) -> void:
	var pos: Vector2 = ped["pos"]
	var kind := int(ped["kind"])
	if kind != 0:
		var prev := _corner(ped["pcell"], int(ped["psx"]), int(ped["psz"]))
		if pos.distance_squared_to(prev) < 0.01 and not _ped_may_cross(kind == 2):
			return   # waiting at the kerb
	var tgt := _corner(ped["tcell"], int(ped["tsx"]), int(ped["tsz"]))
	var to := tgt - pos
	var step := float(ped["speed"]) * dt
	if to.length() <= step:
		ped["pos"] = tgt
		_ped_next(ped)
	else:
		ped["pos"] = pos + to.normalized() * step
	ped["phase"] = float(ped["phase"]) + dt * float(ped["speed"]) * 5.5
