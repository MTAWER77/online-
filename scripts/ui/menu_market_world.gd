extends Node3D
## The 3D set behind the main menu: "AISLE 2P" - a night-time supermarket aisle.
## Gag loop (about 9 seconds, forever):
##   1. REV    the cart revs on the spot, the pusher runs in place
##   2. RUN    the aisle zooms past (the whole shop is a looping belt), the cart zig-zags like a drunk,
##             the BIG rider (legs sticking out of the basket) flaps about
##   3. FLY    a banana peel slides in -> the cart spins out, the pusher is launched and somersaults
##   4. LIE    BONK! The pusher lies on his back kicking, little stars orbit his head
##   5. GETUP  he pops up, shouts AGAIN?!, sprints back to the handle  ->  back to 1
## Sky / fog / glow live in main_menu.tscn (WorldEnvironment); everything else is built here.
##
## Change the PALETTE below to re-colour the whole world. RUN_SPEED / RIDER_K / WEAVE_AMP tune the gag.

const CART_SCENE: String = "res://scenes/vehicles/shopping_cart.tscn"
const LOWPOLY: Shader = preload("res://assets/shaders/lowpoly.gdshader")
const FLOOR_SHADER: Shader = preload("res://assets/shaders/market_floor.gdshader")
const FONT_PATH: String = "res://assets/ui/font_display.ttf"

## The aisle runs along Z. The cart faces -Z (towards the camera) and runs "on the spot":
## the shop scrolls away behind it towards +Z.
const Z_NEAR: float = -12.0
const Z_FAR: float = 38.0
const AISLE_HALF: float = 3.4
const CEIL_Y: float = 4.3
const LIGHT_PERIOD: float = 5.0

## Everything that scrolls is built from cells that repeat every PERIOD metres, so the loop is seamless.
const PERIOD: float = 15.0
const BELT_START: float = -21.0
const BELT_CELLS: int = 4
const SLOT: float = 0.375
const CELL_SLOTS: int = 40  # PERIOD / SLOT

const RUN_SPEED: float = 6.5
const WEAVE_AMP: float = 0.8
const RIDER_K: float = 2.1                       # how much bigger than normal the rider is
const RIDER_P0 := Vector3(0.0, 0.5, 0.08)        # where the rider sits in the basket (cart scene)
const FLY_T: float = 1.05
const LIE_T: float = 1.7
const GETUP_T: float = 1.3
const REV_T: float = 0.9

# ---------------------------------------------------------------- PALETTE
const INK := Color("17151c")
const RED := Color("e8352b")
const YELLOW := Color("ffe53b")
const PAPER := Color("f5f1e6")
const STEEL := Color("2b3844")
const STEEL_LIGHT := Color("5d6e7d")
const WALL := Color("0f1822")
const TUBE := Color("d8f1ff")
const WOOD := Color("7a5a3a")
const CARDBOARD := Color("c8a46a")
const PRODUCT_COLORS: Array[Color] = [
	Color("e8352b"), Color("ffe53b"), Color("f5f1e6"), Color("19b5b0"),
	Color("ff8a3d"), Color("ff5c9a"), Color("2f6df6"), Color("35c46b"),
	Color("e8352b"), Color("f5f1e6"),
]
const LEVELS: Array[float] = [0.12, 0.8, 1.45, 2.1]

enum Phase { REV, RUN, FLY, LIE, GETUP }

var _t: float = 0.0
var _rng := RandomNumberGenerator.new()
var _mats: Dictionary = {}
var _font: Font = null

var _belt: Node3D
var _floor_mat: ShaderMaterial
var _tube_mat: StandardMaterial3D
var _tags: Array = []        # [{node, speed, spin, phase, x}]
var _signs: Array = []       # Node3D roots that sway a little
var _scroll: float = 0.0
var _speed: float = 0.0

var _cart: Node3D
var _cart_visual: Node3D
var _cart_rot_y: float = 0.0
var _pusher: Node3D
var _pusher_base: Transform3D
var _rider: Node3D
var _trees: Dictionary = {}
var _pbs: Dictionary = {}
var _pusher_speed: float = 1.0
var _rider_speed: float = 1.0

var _phase: int = Phase.REV
var _pt: float = 0.0
var _weave_t: float = 0.0
var _run_len: float = 3.0
var _cart_x: float = 0.0
var _pitch: float = 0.0
var _roll: float = 0.0
var _shake: float = 0.0
var _said: bool = false

var _banana: Node3D
var _banana_on: bool = false
var _banana_vel: Vector3 = Vector3.ZERO
var _stars: Node3D
var _star_nodes: Array[Node3D] = []

var _fly_from: Transform3D = Transform3D.IDENTITY
var _land: Vector3 = Vector3.ZERO
var _land_spin: float = 0.0


func _ready() -> void:
	_rng.randomize()
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH) as Font
	_belt = Node3D.new()
	_belt.name = "Belt"
	add_child(_belt)
	_tube_mat = _glow_mat(TUBE, 3.2)
	_build_shell()
	_build_shelves()
	_build_lights()
	_build_end_of_aisle()
	for k: int in BELT_CELLS:
		_build_cell(BELT_START + float(k) * PERIOD)
	_build_products()
	_build_tags()
	_build_banana()
	_build_stars()
	_build_cart()
	if _cart != null:
		_enter(Phase.REV)


func _process(delta: float) -> void:
	_t += delta
	_update_phase(delta)
	_update_world(delta)
	_update_crew(delta)
	_update_fx(delta)


# ======================================================================
#  Helpers
# ======================================================================

## One cached flat-shaded material per colour.
func _lp(color: Color, rough: float = 0.85, glow: float = 0.0) -> ShaderMaterial:
	var key: String = "%s_%.2f_%.2f" % [color.to_html(false), rough, glow]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = LOWPOLY
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("roughness", rough)
	m.set_shader_parameter("glow", glow)
	_mats[key] = m
	return m


func _glow_mat(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.5
	return m


func _box(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


func _add(mesh: Mesh, pos: Vector3, mat: Material = null, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mat != null:
		mi.material_override = mat
	mi.position = pos
	(parent if parent != null else self).add_child(mi)
	return mi


func _label(text: String, size: int, px: float, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	if _font != null:
		l.font = _font
	l.font_size = size
	l.pixel_size = px
	l.modulate = color
	l.outline_size = 0
	return l


func _ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


## Overshoots a little before settling - the "boing" of the pusher jumping back up.
func _ease_out_back(x: float) -> float:
	var c1: float = 1.70158
	var c3: float = c1 + 1.0
	var u: float = clampf(x, 0.0, 1.0) - 1.0
	return 1.0 + c3 * u * u * u + c1 * u * u


# ======================================================================
#  Static shell: floor, ceiling, walls, shelf boards (never move)
# ======================================================================

func _build_shell() -> void:
	var span: float = Z_FAR - Z_NEAR
	var zc: float = (Z_FAR + Z_NEAR) * 0.5
	var width: float = AISLE_HALF * 2.0 + 3.0

	var plane := PlaneMesh.new()
	plane.size = Vector2(width, span)
	_floor_mat = ShaderMaterial.new()
	_floor_mat.shader = FLOOR_SHADER
	_floor_mat.set_shader_parameter("light_period", LIGHT_PERIOD)
	_add(plane, Vector3(0.0, 0.0, zc), _floor_mat)

	_add(_box(width, 0.2, span), Vector3(0.0, CEIL_Y + 0.1, zc), _lp(WALL, 0.9))
	_add(_box(width, CEIL_Y + 0.4, 0.3), Vector3(0.0, CEIL_Y * 0.5, Z_FAR + 0.2), _lp(WALL, 0.9))
	for sgn: float in [-1.0, 1.0]:
		_add(_box(0.2, CEIL_Y + 0.2, span), Vector3(sgn * (AISLE_HALF + 1.0), CEIL_Y * 0.5, zc), _lp(WALL, 0.9))
		# brand ribbons above the shelves: stamp red + highlighter yellow
		_add(_box(0.04, 0.14, span), Vector3(sgn * (AISLE_HALF + 0.88), 3.15, zc), _glow_mat(RED, 1.6))
		_add(_box(0.04, 0.05, span), Vector3(sgn * (AISLE_HALF + 0.88), 3.38, zc), _glow_mat(YELLOW, 1.4))
		# air-conditioning duct + cable tray along the ceiling
		_add(_box(0.4, 0.32, span), Vector3(sgn * 2.45, CEIL_Y - 0.2, zc), _lp(STEEL_LIGHT, 0.45))
		_add(_box(0.2, 0.06, span), Vector3(sgn * 2.95, CEIL_Y - 0.1, zc), _lp(INK, 0.6))


func _build_shelves() -> void:
	var span: float = Z_FAR - Z_NEAR
	var zc: float = (Z_FAR + Z_NEAR) * 0.5
	for sgn: float in [-1.0, 1.0]:
		_add(_box(0.1, 2.75, span), Vector3(sgn * (AISLE_HALF + 0.85), 1.375, zc), _lp(STEEL, 0.7))
		for ly: float in LEVELS:
			_add(_box(0.85, 0.05, span), Vector3(sgn * (AISLE_HALF + 0.42), ly, zc), _lp(STEEL_LIGHT, 0.5))
			# the yellow price rail along the front lip of every board
			_add(_box(0.03, 0.08, span), Vector3(sgn * AISLE_HALF, ly + 0.04, zc), _lp(YELLOW, 0.6, 0.3))
		_add(_box(0.9, 0.06, span), Vector3(sgn * (AISLE_HALF + 0.42), 2.75, zc), _lp(STEEL, 0.6))


func _build_lights() -> void:
	# cold fill lights down the aisle (no shadows - they are cheap)
	for lz: float in [-3.0, 4.0, 12.0, 22.0, 32.0]:
		var o := OmniLight3D.new()
		o.position = Vector3(0.0, CEIL_Y - 0.6, lz)
		o.light_color = Color(0.74, 0.9, 1.0)
		o.light_energy = 1.5
		o.omni_range = 11.0
		add_child(o)

	# colour accents: stamp red from the left, cold teal from the right
	var red := OmniLight3D.new()
	red.position = Vector3(-3.0, 1.3, 1.0)
	red.light_color = RED
	red.light_energy = 1.1
	red.omni_range = 6.5
	add_child(red)
	var teal := OmniLight3D.new()
	teal.position = Vector3(3.0, 1.6, -1.5)
	teal.light_color = Color(0.2, 0.8, 0.9)
	teal.light_energy = 0.9
	teal.omni_range = 6.0
	add_child(teal)

	# the key light: warm spot from above-front that makes the cart pop
	var spot := SpotLight3D.new()
	add_child(spot)
	spot.look_at_from_position(Vector3(0.9, CEIL_Y - 0.3, -2.4), Vector3(0.0, 0.4, 0.0), Vector3.UP)
	spot.light_color = Color(1.0, 0.94, 0.82)
	spot.light_energy = 6.0
	spot.spot_range = 10.0
	spot.spot_angle = 34.0
	spot.spot_attenuation = 0.8
	spot.shadow_enabled = true


## Bright doorway + green EXIT sign at the far end: gives the long aisle a destination.
func _build_end_of_aisle() -> void:
	_add(_box(2.8, 3.0, 0.1), Vector3(0.0, 1.5, Z_FAR - 0.05), _glow_mat(Color(1.0, 0.95, 0.85), 2.4))
	_add(_box(1.3, 0.38, 0.1), Vector3(0.0, 3.55, Z_FAR - 0.2), _glow_mat(Color("35c46b"), 2.2))
	var ex: Label3D = _label("EXIT", 120, 0.0034, INK)
	ex.position = Vector3(0.0, 3.55, Z_FAR - 0.27)
	ex.rotation.y = PI
	add_child(ex)


# ======================================================================
#  The scrolling belt: posts, tubes, signs, pallets, products
# ======================================================================

func _build_cell(z0: float) -> void:
	for sgn: float in [-1.0, 1.0]:
		# shelf posts every 3 m
		for i: int in 5:
			_add(_box(0.07, 2.75, 0.07), Vector3(sgn * AISLE_HALF, 1.375, z0 + float(i) * 3.0), _lp(STEEL, 0.5), _belt)
		# ceiling tubes every 5 m (the floor shader paints a pool of light under each one)
		for i: int in 3:
			var tz: float = z0 + 1.0 + float(i) * 5.0
			_add(_box(0.42, 0.06, 2.4), Vector3(sgn * 1.4, CEIL_Y - 0.01, tz), _lp(INK, 0.6), _belt)
			_add(_box(0.3, 0.05, 2.2), Vector3(sgn * 1.4, CEIL_Y - 0.05, tz), _tube_mat, _belt)

	_build_sign(z0 + 4.5, "AISLE 2P", "ONE CART / TWO PLAYERS", RED, PAPER, YELLOW)
	_build_sign(z0 + 12.0, "WATCH OUT", "BANANAS ON THE FLOOR", YELLOW, INK, RED)

	# category plates on top of the shelves
	var left_names: Array[String] = ["SNACKS", "NOODLES"]
	var left_z: Array[float] = [2.5, 9.0]
	var right_names: Array[String] = ["SODA", "CEREAL"]
	var right_z: Array[float] = [5.5, 12.0]
	for i: int in 2:
		_build_plate(-1.0, z0 + left_z[i], left_names[i], RED if i == 0 else INK)
		_build_plate(1.0, z0 + right_z[i], right_names[i], INK if i == 0 else RED)

	# stock pallets with cardboard boxes at the foot of the shelves
	_build_pallet(-1.0, z0 + 7.0)
	_build_pallet(1.0, z0 + 1.5)
	_build_pallet(1.0, z0 + 10.5)

	# wet-floor sign
	var prism := PrismMesh.new()
	prism.size = Vector3(0.42, 0.64, 0.32)
	_add(prism, Vector3(-2.15, 0.32, z0 + 10.2), _lp(YELLOW, 0.5, 0.2), _belt)
	var bang: Label3D = _label("!", 90, 0.004, INK)
	bang.position = Vector3(-2.15, 0.24, z0 + 10.2 - 0.17)
	bang.rotation.y = PI
	_belt.add_child(bang)


func _build_sign(z: float, title: String, sub: String, color: Color, title_color: Color, sub_color: Color) -> void:
	var root := Node3D.new()
	root.position = Vector3(0.0, 0.0, z)
	_belt.add_child(root)
	_signs.append(root)

	var rod_len: float = CEIL_Y - 3.4
	for sx: float in [-1.0, 1.0]:
		var rod := CylinderMesh.new()
		rod.top_radius = 0.02
		rod.bottom_radius = 0.02
		rod.height = rod_len
		rod.radial_segments = 6
		rod.rings = 1
		_add(rod, Vector3(sx * 1.1, CEIL_Y - rod_len * 0.5, 0.0), _lp(STEEL_LIGHT, 0.4), root)
	_add(_box(2.9, 0.95, 0.1), Vector3(0.0, 3.4, 0.0), _lp(color, 0.55, 0.22), root)
	_add(_box(3.0, 0.05, 0.12), Vector3(0.0, 3.4 + 0.5, 0.0), _lp(YELLOW, 0.5, 0.5), root)

	# Label3D's front faces +Z, the camera looks from -Z, so turn the text around.
	var big: Label3D = _label(title, 180, 0.0034, title_color)
	big.position = Vector3(0.0, 3.5, -0.07)
	big.rotation.y = PI
	root.add_child(big)
	var small: Label3D = _label(sub, 64, 0.0034, sub_color)
	small.position = Vector3(0.0, 3.17, -0.07)
	small.rotation.y = PI
	root.add_child(small)


func _build_plate(sgn: float, z: float, text: String, color: Color) -> void:
	var x: float = sgn * (AISLE_HALF + 0.05)
	_add(_box(0.08, 0.36, 1.7), Vector3(x, 2.98, z), _lp(color, 0.55, 0.15), _belt)
	var l: Label3D = _label(text, 110, 0.0027, PAPER)
	l.position = Vector3(x - sgn * 0.045, 2.98, z)
	l.rotation.y = PI * 0.5 * -sgn   # faces the aisle
	_belt.add_child(l)


func _build_pallet(sgn: float, z: float) -> void:
	var x: float = sgn * (AISLE_HALF - 0.62)
	_add(_box(0.95, 0.12, 1.15), Vector3(x, 0.06, z), _lp(WOOD, 0.9), _belt)
	var r := RandomNumberGenerator.new()
	r.seed = int(z * 10.0) + 77
	_add(_box(0.52, 0.4, 0.52), Vector3(x, 0.32, z - 0.28), _lp(CARDBOARD, 0.9), _belt).rotation.y = r.randf_range(-0.12, 0.12)
	_add(_box(0.46, 0.34, 0.5), Vector3(x + sgn * 0.02, 0.29, z + 0.3), _lp(CARDBOARD.darkened(0.12), 0.9), _belt).rotation.y = r.randf_range(-0.12, 0.12)
	_add(_box(0.42, 0.32, 0.44), Vector3(x, 0.68, z - 0.2), _lp(CARDBOARD.lightened(0.08), 0.9), _belt).rotation.y = r.randf_range(-0.2, 0.2)


## Boxes and cans on every shelf. Seeded per slot so every 15 m cell is identical (seamless scroll).
func _build_products() -> void:
	var bx: Array[Transform3D] = []
	var bc: Array[Color] = []
	var cx: Array[Transform3D] = []
	var cc: Array[Color] = []
	for sgn: float in [-1.0, 1.0]:
		for li: int in LEVELS.size():
			var ly: float = LEVELS[li]
			for k: int in BELT_CELLS:
				for j: int in CELL_SLOTS:
					var rng := RandomNumberGenerator.new()
					rng.seed = 9000 + (0 if sgn < 0.0 else 5000) + li * 100 + j
					if rng.randf() < 0.08:
						continue
					var z: float = BELT_START + float(k) * PERIOD + (float(j) + 0.5) * SLOT
					var col: Color = PRODUCT_COLORS[rng.randi() % PRODUCT_COLORS.size()].darkened(rng.randf() * 0.22)
					var front: float = sgn * (AISLE_HALF + 0.4 + rng.randf_range(-0.04, 0.04))
					if rng.randf() < 0.55:
						var h: float = rng.randf_range(0.28, 0.5)
						var w: float = rng.randf_range(0.26, 0.34)
						var d: float = rng.randf_range(0.4, 0.62)
						var yaw: float = rng.randf_range(-0.07, 0.07)
						var basis: Basis = Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(d, h, w))
						bx.append(Transform3D(basis, Vector3(front, ly + 0.025 + h * 0.5, z)))
						bc.append(col)
					else:
						var ch: float = rng.randf_range(0.18, 0.28)
						var cb: Basis = Basis.from_scale(Vector3(0.15, ch, 0.15))
						for row: float in [0.16, 0.4]:
							for side: float in [-0.085, 0.085]:
								cx.append(Transform3D(cb, Vector3(sgn * (AISLE_HALF + row), ly + 0.025 + ch * 0.5, z + side)))
								cc.append(col)
	_add_multimesh(_box(1.0, 1.0, 1.0), bx, bc)
	var can := CylinderMesh.new()
	can.top_radius = 0.5
	can.bottom_radius = 0.5
	can.height = 1.0
	can.radial_segments = 8
	can.rings = 1
	_add_multimesh(can, cx, cc)


func _add_multimesh(mesh: Mesh, xforms: Array[Transform3D], colors: Array[Color]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.55
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	_belt.add_child(mmi)


# ======================================================================
#  Floating price tags (confetti), banana, stars
# ======================================================================

func _build_tags() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var mats: Array[StandardMaterial3D] = [_glow_mat(YELLOW, 0.5), _glow_mat(RED, 0.5), _glow_mat(PAPER, 0.35)]
	var mesh: BoxMesh = _box(0.22, 0.14, 0.012)
	for i: int in 42:
		var x: float = rng.randf_range(-2.8, 2.8)
		var n: MeshInstance3D = _add(mesh, Vector3(x, rng.randf_range(0.3, CEIL_Y - 0.6), rng.randf_range(-7.0, 14.0)), mats[i % mats.size()])
		n.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		_tags.append({
			"node": n,
			"speed": rng.randf_range(0.08, 0.28),
			"spin": Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8)),
			"phase": rng.randf() * TAU,
			"x": x,
		})


func _build_banana() -> void:
	_banana = Node3D.new()
	_banana.visible = false
	add_child(_banana)
	var yel: ShaderMaterial = _lp(YELLOW, 0.5, 0.3)
	var cap := CapsuleMesh.new()
	cap.radius = 0.07
	cap.height = 0.5
	cap.radial_segments = 6
	cap.rings = 2
	_add(cap, Vector3.ZERO, yel, _banana).rotation.z = PI * 0.5
	# two peel flaps
	for s: float in [-1.0, 1.0]:
		var flap: MeshInstance3D = _add(_box(0.3, 0.015, 0.11), Vector3(-0.02, 0.02, s * 0.1), _lp(Color("e0c21f"), 0.6), _banana)
		flap.rotation = Vector3(0.0, s * 0.6, -s * 0.0 + 0.3)
	_add(_box(0.06, 0.06, 0.06), Vector3(0.27, 0.0, 0.0), _lp(INK, 0.7), _banana)


func _build_stars() -> void:
	_stars = Node3D.new()
	_stars.visible = false
	add_child(_stars)
	var mesh := SphereMesh.new()
	mesh.radius = 0.08
	mesh.height = 0.16
	mesh.radial_segments = 4
	mesh.rings = 2
	var mat: StandardMaterial3D = _glow_mat(YELLOW, 2.5)
	for i: int in 4:
		var s: MeshInstance3D = _add(mesh, Vector3.ZERO, mat, _stars)
		_star_nodes.append(s)


# ======================================================================
#  The cart + its crew
# ======================================================================

## Re-uses the real cart scene (same pusher, same rider, same animations), but strips everything
## that makes it playable, makes the rider HUGE and drives the animations from this script.
func _build_cart() -> void:
	var packed: PackedScene = load(CART_SCENE) as PackedScene
	if packed == null:
		push_warning("MainMenu: cart scene not found: %s" % CART_SCENE)
		return
	var cart: Node3D = packed.instantiate() as Node3D
	if cart == null:
		return
	cart.set_script(null)
	for node_name: String in ["CartSync", "MobileControls", "HUD", "CameraRig", "CrewBrain"]:
		var n: Node = cart.get_node_or_null(node_name)
		if n != null:
			cart.remove_child(n)
			n.free()
	# the rider is normally a see-through ghost: make him a solid, giant passenger instead
	var driver: Node = cart.get_node_or_null("Visual/DriverRig/Driver")
	if driver != null:
		driver.set_script(null)
	cart.name = "MenuCart"
	cart.position = Vector3.ZERO
	add_child(cart)
	_cart = cart
	_cart_rot_y = cart.rotation.y
	_cart_visual = cart.get_node_or_null("Visual") as Node3D

	_pusher = cart.get_node_or_null("Visual/Pusher") as Node3D
	if _pusher != null:
		_pusher_base = _pusher.transform
	_rider = cart.get_node_or_null("Visual/DriverRig") as Node3D
	if _rider != null:
		# grow him around his seat so his bum stays in the basket and his legs stick out the front
		_rider.scale = Vector3.ONE * RIDER_K
		_rider.position = RIDER_P0 * (1.0 - RIDER_K)

	for n: String in ["Pusher", "DriverRig"]:
		var tree: AnimationTree = cart.get_node_or_null("Visual/" + n + "/AnimationTree") as AnimationTree
		if tree == null:
			continue
		tree.active = true
		tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_trees[n] = tree
		_pbs[n] = tree.get("parameters/playback")
	# the rider sits with his legs out of the basket for the whole show
	var rpb: AnimationNodeStateMachinePlayback = _pbs.get("DriverRig") as AnimationNodeStateMachinePlayback
	if rpb != null:
		rpb.start("legs_out_enter")


func _pusher_play(state: String, spd: float) -> void:
	_pusher_speed = spd
	var pb: AnimationNodeStateMachinePlayback = _pbs.get("Pusher") as AnimationNodeStateMachinePlayback
	if pb == null:
		return
	if String(pb.get_current_node()) != state:
		pb.start(state)


func _update_crew(delta: float) -> void:
	var pt: AnimationTree = _trees.get("Pusher") as AnimationTree
	if pt != null:
		pt.advance(delta * _pusher_speed)
	var rt: AnimationTree = _trees.get("DriverRig") as AnimationTree
	if rt != null:
		rt.advance(delta * _rider_speed)


# ======================================================================
#  The gag loop
# ======================================================================

func _enter(p: int) -> void:
	_phase = p
	_pt = 0.0
	match p:
		Phase.REV:
			_pusher_play("run", 2.0)
			_rider_speed = 2.0
		Phase.RUN:
			_weave_t = 0.0
			_banana_on = false
			_banana.visible = false
			_run_len = _rng.randf_range(2.8, 4.4)
			_pusher_play("run", 2.4)
			_rider_speed = 1.8
			_pop("GO!!", YELLOW, Vector3(_cart_x, 2.8, 0.0))
		Phase.FLY:
			_begin_fly()
		Phase.LIE:
			_shake = 1.0
			_pusher_play("run", 2.8)
			_rider_speed = 0.6
			_pop("BONK!", RED, Vector3(_land.x, 2.3, _land.z))
		Phase.GETUP:
			_said = false
			_pusher_play("idle", 1.0)
			_rider_speed = 1.0


func _update_phase(delta: float) -> void:
	if _cart == null:
		return
	_pt += delta
	match _phase:
		Phase.REV:
			_do_rev(delta)
		Phase.RUN:
			_do_run(delta)
		Phase.FLY:
			_do_fly(delta)
		Phase.LIE:
			_do_lie(delta)
		Phase.GETUP:
			_do_getup(delta)


func _pose(x: float, yaw: float, pitch: float, roll: float, bob: float) -> void:
	_cart_x = x
	_pitch = pitch
	_roll = roll
	_cart.position = Vector3(x, 0.0, 0.0)
	_cart.rotation = Vector3(pitch, _cart_rot_y + yaw, 0.0)
	if _cart_visual != null:
		_cart_visual.rotation.z = roll
		_cart_visual.position.y = bob


func _rider_pose(pitch: float, roll: float) -> void:
	if _rider != null:
		_rider.rotation = Vector3(pitch, 0.0, roll)


## 1. The cart revs on the spot (shakes, nose down), the pusher sprints in place.
func _do_rev(delta: float) -> void:
	_speed = 0.0
	var k: float = 1.0 - exp(-6.0 * delta)
	var x: float = lerpf(_cart_x, 0.0, k)
	var shake: float = sin(_pt * 90.0) * 0.025 * clampf(_pt * 3.0, 0.0, 1.0)
	_pose(x + shake, 0.0, lerpf(_pitch, -0.09, k), sin(_pt * 70.0) * 0.03, 0.0)
	_rider_pose(sin(_pt * 30.0) * 0.12, sin(_pt * 24.0) * 0.12)
	if _pt >= REV_T:
		_enter(Phase.RUN)


## 2. Full speed, zig-zagging like a maniac.
func _do_run(delta: float) -> void:
	_weave_t += delta
	_speed = move_toward(_speed, RUN_SPEED, 22.0 * delta)
	var ramp: float = clampf(_pt * 2.0, 0.0, 1.0)
	var w: float = _weave_t * 2.1
	var x: float = sin(w) * WEAVE_AMP * ramp
	var yaw: float = -cos(w) * 0.32 * ramp
	var roll: float = cos(w) * 0.10 * ramp
	var pitch: float = 0.22 * exp(-_pt * 5.0)                     # launch wheelie
	var bob: float = absf(sin(_weave_t * 11.0)) * 0.07
	_pose(x, yaw, pitch, roll, bob)
	_rider_pose(sin(_weave_t * 5.3) * 0.09, sin(_weave_t * 10.0) * 0.12)

	if not _banana_on and _pt >= _run_len:
		_banana_on = true
		_banana.visible = true
		# drop it right where the cart will be in 0.4 s
		_banana.position = Vector3(sin((_weave_t + 0.4) * 2.1) * WEAVE_AMP, 0.06, -3.0)
		_banana.rotation = Vector3.ZERO
	if _banana_on:
		_banana.position.z += _speed * delta
		_banana.rotation.y += delta * 3.0
		if _banana.position.z >= -0.5:
			_enter(Phase.FLY)


func _begin_fly() -> void:
	_pop("WHOA!!", PAPER, Vector3(_cart_x, 2.9, 0.0))
	if _pusher != null:
		_fly_from = _pusher.global_transform
		_pusher.top_level = true
		_pusher.global_transform = _fly_from
	_land = Vector3(clampf(_cart_x - 1.2, -1.7, -0.7), 0.2, 0.2)    # lands to the right of the cart on screen
	_land_spin = _rng.randf_range(-0.6, 0.6)
	_pusher_play("run", 3.2)
	_rider_speed = 2.5
	_banana_vel = Vector3(0.0, 6.0, 2.0)


## 3. The banana peel: cart spins out, the pusher is launched and somersaults.
func _do_fly(delta: float) -> void:
	var u: float = clampf(_pt / FLY_T, 0.0, 1.0)
	var brake: float = clampf(_pt / 0.55, 0.0, 1.0)
	_speed = RUN_SPEED * (1.0 - brake) * (1.0 - brake)
	var spin: float = _ease_out(u) * 4.0 * PI                    # two full pirouettes
	var wheelie: float = 0.45 * sin(PI * clampf(u * 1.3, 0.0, 1.0))
	_pose(_cart_x, spin, wheelie, 0.0, 0.0)
	_rider_pose(-0.7 * sin(PI * u), sin(_pt * 18.0) * 0.2 * (1.0 - u))

	if _pusher != null:
		var p0: Vector3 = _fly_from.origin
		var pos: Vector3 = p0.lerp(_land, u)
		pos.y = lerpf(p0.y, _land.y, u) + sin(PI * u) * 2.1
		var rot: Basis = Basis(Vector3.UP, _land_spin * u) * Basis(Vector3.RIGHT, -1.5 * PI * u)
		_pusher.global_transform = Transform3D(rot * _fly_from.basis, pos)

	# the banana is flung up and away
	if _banana.visible:
		_banana_vel.y -= 9.8 * delta
		_banana.position += _banana_vel * delta
		_banana.rotation.z += delta * 14.0
		if _banana.position.y < -0.3:
			_banana.visible = false
	if _pt >= FLY_T:
		_enter(Phase.LIE)


## 4. Splat. Lies on his back pedalling the air, stars circle his head.
func _do_lie(delta: float) -> void:
	_speed = 0.0
	var k: float = 1.0 - exp(-7.0 * delta)
	_pose(lerpf(_cart_x, 0.0, 1.0 - exp(-2.5 * delta)), 0.0, lerpf(_pitch, 0.0, k), lerpf(_roll, 0.0, k), 0.0)
	_rider_pose(sin(_t * 2.2) * 0.10, sin(_t * 3.0) * 0.22)       # dazed, head lolling
	if _pt > 1.0:
		_pusher_play("idle", 1.0)
	if _pusher != null:
		var lying: Basis = Basis(Vector3.UP, _land_spin) * Basis(Vector3.RIGHT, PI * 0.5) * _fly_from.basis
		_pusher.global_transform = Transform3D(lying, _land)
	if _pt >= LIE_T:
		_enter(Phase.GETUP)


## 5. Boing! Pops up, shouts, sprints back to the handle.
func _do_getup(delta: float) -> void:
	_speed = 0.0
	var k: float = 1.0 - exp(-7.0 * delta)
	_pose(lerpf(_cart_x, 0.0, 1.0 - exp(-3.0 * delta)), 0.0, lerpf(_pitch, -0.05, k), lerpf(_roll, 0.0, k), 0.0)
	_rider_pose(0.0, sin(_t * 3.0) * 0.12)
	var stand_t: float = 0.65
	if _pusher == null:
		_enter(Phase.REV)
		return
	if _pt < stand_t:
		var e: float = _ease_out_back(_pt / stand_t)
		var rot: Basis = Basis(Vector3.UP, _land_spin * (1.0 - e)) * Basis(Vector3.RIGHT, PI * 0.5 * (1.0 - e))
		_pusher.global_transform = Transform3D(rot * _fly_from.basis, Vector3(_land.x, lerpf(_land.y, 0.0, e), _land.z))
		if _pt > 0.3 and not _said:
			_said = true
			_pop("AGAIN?!", YELLOW, Vector3(_land.x, 2.5, _land.z))
	else:
		if _pt - delta < stand_t:
			_pusher_play("run", 2.6)
		var u2: float = clampf((_pt - stand_t) / (GETUP_T - stand_t), 0.0, 1.0)
		var s: float = u2 * u2 * (3.0 - 2.0 * u2)
		var stand_pos := Vector3(_land.x, 0.0, _land.z)
		var target: Transform3D = _cart.global_transform * _pusher_base
		var q: Quaternion = Quaternion(_fly_from.basis.orthonormalized()).slerp(Quaternion(target.basis.orthonormalized()), s)
		var b: Basis = Basis(q).scaled(Vector3.ONE * _pusher_base.basis.get_scale().x)
		_pusher.global_transform = Transform3D(b, stand_pos.lerp(target.origin, s))
		if _pt >= GETUP_T:
			_pusher.top_level = false
			_pusher.transform = _pusher_base
			_enter(Phase.REV)


# ======================================================================
#  World scroll + effects
# ======================================================================

func _update_world(delta: float) -> void:
	_scroll = fmod(_scroll + _speed * delta, 90.0)
	_belt.position.z = fmod(_scroll, PERIOD)
	_floor_mat.set_shader_parameter("scroll", _scroll)
	for i: int in _signs.size():
		var s: Node3D = _signs[i]
		s.rotation.z = sin(_t * 0.9 + float(i) * 1.7) * 0.012 + _speed * 0.002
	for d: Dictionary in _tags:
		var n: Node3D = d["node"]
		n.position.y += float(d["speed"]) * delta
		n.position.z += _speed * delta * 0.9
		n.position.x = float(d["x"]) + sin(_t * 0.6 + float(d["phase"])) * 0.25
		if n.position.y > CEIL_Y - 0.5:
			n.position.y = 0.2
		if n.position.z > 14.0:
			n.position.z -= 21.0
		var spin: Vector3 = d["spin"]
		n.rotate_x(spin.x * delta)
		n.rotate_y(spin.y * delta)
		n.rotate_z(spin.z * delta)


func _update_fx(delta: float) -> void:
	# camera shake on impact (main_menu.gd sets the camera position every frame before this runs)
	_shake = maxf(_shake - delta * 0.7, 0.0)
	if _shake > 0.0:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			var amp: float = _shake * _shake * 0.2
			cam.position += Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), 0.0) * amp

	# stars circling the pusher's head while he is out cold
	var show_stars: bool = _pusher != null and (_phase == Phase.LIE or (_phase == Phase.GETUP and _pt < 0.25))
	_stars.visible = show_stars
	if show_stars:
		_stars.global_position = _pusher.global_transform * Vector3(0.0, 1.9, 0.0) + Vector3(0.0, 0.2, 0.0)
		for i: int in _star_nodes.size():
			var a: float = _t * 5.0 + float(i) * TAU / float(_star_nodes.size())
			_star_nodes[i].position = Vector3(cos(a) * 0.38, sin(_t * 4.0 + float(i)) * 0.05, sin(a) * 0.38)
			_star_nodes[i].rotate_y(delta * 6.0)


## A comic-book word that pops up, floats and fades.
func _pop(text: String, color: Color, pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	if _font != null:
		l.font = _font
	l.font_size = 150
	l.pixel_size = 0.0042
	l.modulate = color
	l.outline_modulate = INK
	l.outline_size = 30
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 5
	l.position = pos
	l.scale = Vector3.ZERO
	add_child(l)
	var tw: Tween = l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE * 1.25, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector3.ONE, 0.1)
	tw.tween_property(l, "position:y", pos.y + 0.7, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.25)
	tw.tween_callback(l.queue_free)
