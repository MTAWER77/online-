extends Node3D
## The 3D set behind the main menu: a cinematic floating island at golden hour.
## The cart stands on a warm sand-orange island that hovers over a deep teal sea. Under it hangs a
## rocky underbelly; emerald trees frame it from behind, a short jetty with a glowing lantern
## juts out over the void, and a few rock fragments drift around it. Layers of far islands,
## sea stacks and a small sailboat fade into the haze for depth.
## Sea, sky, sun, fog and camera are real nodes in main_menu.tscn.
##
## Every prop uses lowpoly.gdshader (flat normals + soft rim light). Change the PALETTE below to
## re-colour the whole world.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const LOWPOLY: Shader = preload("res://assets/shaders/lowpoly.gdshader")
const CART_SCENE: String = "res://scenes/vehicles/shopping_cart.tscn"
## Water level. The main island's top is at y = 0 and its tip hangs to about y = -2.9.
const SEA_Y: float = -3.7

# Direction the camera looks along (xz) and screen-right, used to place scenery.
const FWD := Vector3(0.6, 0.0, 0.8)
const RGT := Vector3(-0.8, 0.0, 0.6)

# ---------------------------------------------------------------- PALETTE (muted, warm)
const SAND := Color("d9a066")          # warm sandy orange terrain
const SAND_LIGHT := Color("e6b983")
const SAND_DARK := Color("b9783f")
const ROCK := Color("8a6650")
const ROCK_LIGHT := Color("a98467")
const ROCK_DARK := Color("5f4638")
const WOOD := Color("8a5a34")
const WOOD_DARK := Color("5e3b22")
const TRUNK := Color("7a5232")
const CREAM := Color("f3e3c3")
const LAMP := Color("ffc56b")
const EMERALDS: Array[Color] = [Color("1f6b4a"), Color("2a8a5e"), Color("175a40"), Color("3f9d6b"), Color("2d7a52")]
const CORALS: Array[Color] = [Color("e0765f"), Color("ec9a85"), Color("c9604f")]

var _t: float = 0.0
var _mats: Dictionary = {}
var _bobbers: Array = []     # [{node, y, phase, amp}]
var _clouds: Array = []      # Node3D roots that drift slowly
var _platform: Node3D
var _cart: Node3D
var _cart_visual: Node3D
var _cart_rot_y: float = 0.0


func _ready() -> void:
	_build_island()
	_build_cart()
	_build_jetty()
	_build_debris()
	_build_scenery()


func _process(delta: float) -> void:
	_t += delta
	# The whole island hovers gently; the cart hops with a little squash on landing.
	if _platform != null:
		_platform.position.y = sin(_t * 0.8) * 0.05
	if _cart != null:
		var hop: float = pow(maxf(0.0, sin(_t * 2.4)), 4.0)
		_cart.position.y = hop * 0.22
		_cart.rotation.y = _cart_rot_y + sin(_t * 1.2) * 0.12
		if _cart_visual != null:
			_cart_visual.scale = Vector3(1.0 - hop * 0.06, 1.0 + hop * 0.12, 1.0 - hop * 0.06)

	for b: Dictionary in _bobbers:
		var n: Node3D = b["node"]
		n.position.y = float(b["y"]) + sin(_t * 0.9 + float(b["phase"])) * float(b["amp"])
		n.rotation.y += delta * 0.05
		n.rotation.z = sin(_t * 0.7 + float(b["phase"])) * 0.05
	for c: Node3D in _clouds:
		c.position += RGT * 0.25 * delta
		if c.position.dot(RGT) > 75.0:
			c.position -= RGT * 150.0


# ======================================================================
#  Helpers
# ======================================================================

func _seeded(s: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	return rng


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


## Small random hue / saturation / value shift so no two trees or rocks look identical.
func _jit(c: Color, rng: RandomNumberGenerator, amt: float = 0.05) -> Color:
	return Color.from_hsv(
		fposmod(c.h + rng.randf_range(-amt, amt) * 0.3, 1.0),
		clampf(c.s + rng.randf_range(-amt, amt), 0.0, 1.0),
		clampf(c.v + rng.randf_range(-amt, amt), 0.0, 1.0))


func _pick(arr: Array[Color], rng: RandomNumberGenerator) -> Color:
	return arr[rng.randi() % arr.size()]


func _cyl(top: float, bottom: float, h: float, seg: int) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m


func _blob(r: float, seg: int = 6, rings: int = 3) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = seg
	m.rings = rings
	return m


func _box(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


func _add(mesh: Mesh, pos: Vector3, mat: Material = null, rot: Vector3 = Vector3.ZERO, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mat != null:
		mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	(parent if parent != null else self).add_child(mi)
	return mi


func _at(depth: float, side: float, y: float = 0.0) -> Vector3:
	var p: Vector3 = FWD * depth + RGT * side
	p.y = y
	return p


# ======================================================================
#  Props: trees, rocks
# ======================================================================

func _pine(pos: Vector3, size: float, rng: RandomNumberGenerator, parent: Node) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rng.randf() * TAU
	parent.add_child(root)
	var g: Color = _jit(_pick(EMERALDS, rng), rng)
	_add(_cyl(0.06 * size, 0.09 * size, 0.4 * size, 5), Vector3(0.0, 0.2 * size, 0.0), _lp(_jit(TRUNK, rng, 0.03), 0.9), Vector3.ZERO, root)
	for i in 3:
		var r: float = (0.5 - float(i) * 0.12) * size
		var h: float = (0.62 - float(i) * 0.08) * size
		_add(_cyl(0.0, r, h, 6), Vector3(0.0, (0.55 + float(i) * 0.3) * size, 0.0), _lp(g.lightened(float(i) * 0.05), 0.8), Vector3.ZERO, root)


func _round_tree(pos: Vector3, size: float, rng: RandomNumberGenerator, parent: Node) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rng.randf() * TAU
	parent.add_child(root)
	var g: Color = _jit(_pick(EMERALDS, rng), rng)
	_add(_cyl(0.07 * size, 0.1 * size, 0.55 * size, 5), Vector3(0.0, 0.27 * size, 0.0), _lp(_jit(TRUNK, rng, 0.03), 0.9), Vector3.ZERO, root)
	_add(_blob(0.46 * size, 6, 4), Vector3(0.0, 0.8 * size, 0.0), _lp(g, 0.8), Vector3(0.0, rng.randf() * TAU, 0.0), root)
	_add(_blob(0.3 * size, 6, 3), Vector3(0.28 * size, 1.05 * size, 0.1 * size), _lp(g.lightened(0.07), 0.8), Vector3(0.0, rng.randf() * TAU, 0.0), root)


func _palm(base: Vector3, size: float, rng: RandomNumberGenerator, parent: Node) -> void:
	var h: float = 2.4 * size
	var tilt: float = rng.randf_range(0.12, 0.28)
	_add(_cyl(0.07 * size, 0.13 * size, h, 5), base + Vector3(-sin(tilt) * h * 0.5, cos(tilt) * h * 0.5, 0.0), _lp(_jit(TRUNK, rng, 0.03), 0.9), Vector3(0.0, 0.0, tilt), parent)
	var top: Vector3 = base + Vector3(-sin(tilt) * h, cos(tilt) * h, 0.0)
	var leaf: Color = _jit(_pick(EMERALDS, rng), rng, 0.05)
	for i in 7:
		var a: float = float(i) * TAU / 7.0
		var dir := Vector3(cos(a), 0.0, sin(a))
		var lm: MeshInstance3D = _add(_blob(0.5 * size, 5, 3), top + dir * 0.85 * size + Vector3(0.0, -0.12 * size, 0.0), _lp(leaf.lightened(0.06 * float(i % 2)), 0.8), Vector3(0.0, -a, -0.35), parent)
		lm.scale = Vector3(2.2, 0.16, 0.9)


func _shrub(pos: Vector3, size: float, rng: RandomNumberGenerator, parent: Node) -> void:
	var g: Color = _jit(_pick(EMERALDS, rng), rng)
	_add(_blob(0.22 * size, 5, 3), pos + Vector3(0.0, 0.14 * size, 0.0), _lp(g, 0.85), Vector3(0.0, rng.randf() * TAU, 0.0), parent)
	_add(_blob(0.16 * size, 5, 3), pos + Vector3(0.18 * size, 0.1 * size, 0.06 * size), _lp(g.lightened(0.06), 0.85), Vector3.ZERO, parent)


## A small cluster of faceted boulders. `coral` = true gives the soft coral accent colour.
func _rock(pos: Vector3, size: float, rng: RandomNumberGenerator, parent: Node = null, coral: bool = false) -> void:
	var base: Color = CORALS[rng.randi() % CORALS.size()] if coral else [ROCK, ROCK_LIGHT, ROCK_DARK][rng.randi() % 3]
	for i in rng.randi_range(2, 3):
		var sc := Vector3(rng.randf_range(0.7, 1.1), rng.randf_range(0.6, 1.0), rng.randf_range(0.7, 1.1)) * size
		var off := Vector3(rng.randf_range(-0.35, 0.35), 0.0, rng.randf_range(-0.35, 0.35)) * size
		var b: MeshInstance3D = _add(_blob(0.5, 5, 3), pos + off + Vector3(0.0, sc.y * 0.25, 0.0), _lp(_jit(base, rng, 0.04), 0.9), Vector3(rng.randf() * 0.6, rng.randf() * TAU, rng.randf() * 0.6), parent)
		b.scale = sc
		size *= 0.78


## Tall warm-stone sea stack with a little emerald cap.
func _stack(pos: Vector3, h: float, rng: RandomNumberGenerator) -> void:
	_add(_cyl(0.2 * h * 0.35, 0.5 * h * 0.4, h, 6), pos + Vector3(0.0, h * 0.4 - 0.4, 0.0), _lp(_jit(ROCK, rng, 0.04), 0.9), Vector3(0.0, rng.randf() * TAU, 0.0))
	_add(_blob(0.2 * h * 0.5, 5, 3), pos + Vector3(0.05, h * 0.88 - 0.3, 0.0), _lp(_jit(EMERALDS[1], rng, 0.04), 0.85))
	_rock(pos + Vector3(0.7, -0.3, 0.3), 0.5, rng)


# ======================================================================
#  The floating island the cart stands on (top surface at y = 0)
# ======================================================================

func _build_island() -> void:
	_platform = Node3D.new()
	_platform.name = "Island"
	add_child(_platform)
	var rng: RandomNumberGenerator = _seeded(5)

	# Terrain on top, then layers of earth and stone tapering to a hanging tip.
	_add(_cyl(1.9, 1.95, 0.18, 10), Vector3(0.0, -0.09, 0.0), _lp(SAND, 0.95), Vector3.ZERO, _platform)
	_add(_cyl(1.55, 1.72, 0.04, 10), Vector3(0.0, -0.005, 0.0), _lp(SAND_LIGHT, 0.95), Vector3(0.0, 0.3, 0.0), _platform)
	_add(_cyl(1.95, 1.55, 0.7, 10), Vector3(0.0, -0.53, 0.0), _lp(SAND_DARK, 0.95), Vector3(0.0, 0.2, 0.0), _platform)
	_add(_cyl(1.55, 0.85, 1.0, 9), Vector3(0.0, -1.38, 0.0), _lp(ROCK, 0.9), Vector3(0.0, 0.5, 0.0), _platform)
	_add(_cyl(0.85, 0.05, 1.0, 7), Vector3(0.0, -2.38, 0.0), _lp(ROCK_DARK, 0.9), Vector3(0.0, 0.9, 0.0), _platform)

	# Outcrops and moss on the underside break up the silhouette.
	for i in 7:
		var a: float = float(i) * TAU / 7.0 + rng.randf_range(-0.2, 0.2)
		var y: float = rng.randf_range(-2.0, -0.9)
		var rad: float = lerpf(1.65, 0.5, clampf((-y - 0.8) / 1.4, 0.0, 1.0)) * 0.85
		var chunk: MeshInstance3D = _add(_blob(0.5, 5, 3), Vector3(cos(a) * rad, y, sin(a) * rad), _lp(_jit([ROCK_LIGHT, ROCK, ROCK_DARK][i % 3], rng, 0.04), 0.9), Vector3(rng.randf(), rng.randf() * TAU, rng.randf()), _platform)
		chunk.scale = Vector3(rng.randf_range(0.35, 0.6), rng.randf_range(0.3, 0.5), rng.randf_range(0.35, 0.6))
	for i in 6:
		var a2: float = rng.randf() * TAU
		var moss: MeshInstance3D = _add(_blob(0.3, 5, 3), Vector3(cos(a2) * 1.55, -0.78, sin(a2) * 1.55), _lp(_jit(EMERALDS[1], rng, 0.04), 0.85), Vector3(0.0, a2, 0.0), _platform)
		moss.scale = Vector3(1.0, 0.35, 1.0)

	# Sparse tufts and tiny coral flowers around the back edge.
	for i in 12:
		var ang: float = rng.randf() * TAU
		var rr: float = rng.randf_range(1.35, 1.72)
		var p := Vector3(cos(ang) * rr, 0.0, sin(ang) * rr)
		if p.dot(FWD) < -0.9:
			continue
		if i % 4 == 0:
			_add(_blob(0.04, 4, 2), p + Vector3(0.0, 0.1, 0.0), _lp(CORALS[1], 0.6), Vector3.ZERO, _platform)
			_add(_cyl(0.005, 0.012, 0.1, 4), p + Vector3(0.0, 0.05, 0.0), _lp(EMERALDS[0]), Vector3.ZERO, _platform)
		else:
			_add(_cyl(0.0, 0.08, 0.2, 4), p + Vector3(0.0, 0.09, 0.0), _lp(_jit(_pick(EMERALDS, rng), rng)), Vector3(0.0, rng.randf() * TAU, 0.0), _platform)

	# Emerald trees frame the cart from behind; warm stone and one coral accent.
	_pine(_at(1.4, -1.05), 1.5, rng, _platform)
	_round_tree(_at(1.6, 0.4), 1.3, rng, _platform)
	_palm(_at(1.1, 1.35), 1.1, rng, _platform)
	_shrub(_at(0.8, -1.55), 1.0, rng, _platform)
	_shrub(_at(1.75, 1.45), 0.9, rng, _platform)
	_rock(_at(-1.45, -0.7), 0.5, rng, _platform)
	_rock(_at(0.2, 1.7), 0.45, rng, _platform, true)


## Re-uses the real cart scene (same pusher, same ghost rider, same animations),
## but strips everything that makes it playable (script, networking, HUD, camera).
func _build_cart() -> void:
	var packed: PackedScene = load(CART_SCENE) as PackedScene
	if packed == null:
		push_warning("MainMenu: cart scene not found: %s" % CART_SCENE)
		return
	var cart: Node3D = packed.instantiate() as Node3D
	if cart == null:
		return
	cart.set_script(null)
	for node_name: String in ["CartSync", "MobileControls", "HUD", "CameraRig"]:
		var n: Node = cart.get_node_or_null(node_name)
		if n != null:
			cart.remove_child(n)
			n.free()
	var brain: Node = cart.get_node_or_null("CrewBrain")
	if brain != null:
		brain.set("legs_out_delay", 0.6)
	cart.name = "MenuCart"
	_platform.add_child(cart)
	_cart = cart
	_cart_rot_y = cart.rotation.y
	_cart_visual = cart.get_node_or_null("Visual") as Node3D


# ======================================================================
#  Jetty with a glowing lantern (the one warm light accent)
# ======================================================================

func _build_jetty() -> void:
	var yaw: float = atan2(-RGT.z, RGT.x)
	var plank_a: Material = _lp(WOOD, 0.8)
	var plank_b: Material = _lp(WOOD.lightened(0.08), 0.8)
	for i in 5:
		var p: Vector3 = _at(0.4, 1.75 + float(i) * 0.24, 0.015)
		_add(_box(0.2, 0.05, 0.7), p, plank_a if i % 2 == 0 else plank_b, Vector3(0.0, yaw, 0.0), _platform)
	# Two beams under the planks keep it from looking glued to the void.
	for s: float in [-1.0, 1.0]:
		_add(_box(1.25, 0.06, 0.06), _at(0.4, 2.3, -0.06) + FWD * 0.28 * s, _lp(WOOD_DARK, 0.85), Vector3(0.0, yaw, 0.0), _platform)

	# Lantern post at the tip.
	var tip: Vector3 = _at(0.4, 2.85)
	_add(_cyl(0.025, 0.03, 0.85, 5), tip + Vector3(0.0, 0.43, 0.0), _lp(WOOD_DARK, 0.8), Vector3.ZERO, _platform)
	_add(_box(0.14, 0.02, 0.14), tip + Vector3(0.0, 0.88, 0.0), _lp(WOOD_DARK, 0.8), Vector3(0.0, yaw, 0.0), _platform)
	_add(_blob(0.07, 6, 4), tip + Vector3(0.0, 0.8, 0.0), _lp(LAMP, 0.3, 1.0), Vector3.ZERO, _platform)
	var light := OmniLight3D.new()
	light.position = tip + Vector3(0.0, 0.8, 0.0)
	light.light_color = Color("ffbf6b")
	light.light_energy = 0.9
	light.omni_range = 3.5
	_platform.add_child(light)

	# A couple of barrels near the tip.
	var barrel: Material = _lp(WOOD, 0.8)
	var band: Material = _lp(WOOD_DARK, 0.7)
	for k in 2:
		var bp: Vector3 = _at(0.4, 2.45, 0.0) - FWD * (0.12 + 0.34 * float(k))
		_add(_cyl(0.19, 0.19, 0.4, 8), bp + Vector3(0.0, 0.24, 0.0), barrel, Vector3.ZERO, _platform)
		_add(_cyl(0.195, 0.195, 0.05, 8), bp + Vector3(0.0, 0.34, 0.0), band, Vector3.ZERO, _platform)
		_add(_cyl(0.195, 0.195, 0.05, 8), bp + Vector3(0.0, 0.14, 0.0), band, Vector3.ZERO, _platform)


## A handful of rock fragments drifting around the island: [depth, side, height, size].
func _build_debris() -> void:
	var rng: RandomNumberGenerator = _seeded(33)
	var spots: Array = [[2.4, 2.9, 0.9, 0.3], [-1.0, 3.2, -1.2, 0.25], [1.5, -3.0, -0.8, 0.35], [-1.8, -2.2, -1.8, 0.22]]
	for sp: Array in spots:
		var size: float = float(sp[3])
		var root := Node3D.new()
		root.position = _at(float(sp[0]), float(sp[1]), float(sp[2]))
		add_child(root)
		var rock: MeshInstance3D = _add(_blob(0.5, 5, 3), Vector3.ZERO, _lp(_jit(ROCK_LIGHT, rng, 0.04), 0.9), Vector3(rng.randf(), rng.randf() * TAU, rng.randf()), root)
		rock.scale = Vector3(1.0, 0.7, 0.9) * size * 2.0
		_add(_cyl(0.0, size * 0.9, size * 0.9, 5), Vector3(0.0, -size * 0.85, 0.0), _lp(ROCK_DARK, 0.9), Vector3(PI, 0.0, 0.0), root)
		if size > 0.3:
			_add(_blob(size * 0.55, 5, 3), Vector3(0.0, size * 0.5, 0.0), _lp(_jit(EMERALDS[1], rng, 0.04), 0.85), Vector3.ZERO, root)
		_bobbers.append({"node": root, "y": root.position.y, "phase": rng.randf() * TAU, "amp": 0.09})


# ======================================================================
#  Distant world: palm island, stacks, far islands, sailboat, clouds
# ======================================================================

## A sandy island with a green cap; trees are placed on top.
func _island(depth: float, side: float, radius: float, rng: RandomNumberGenerator) -> Vector3:
	var c: Vector3 = _at(depth, side, SEA_Y)
	_add(_cyl(radius * 0.8, radius * 1.15, 1.4, 9), c + Vector3(0.0, 0.15, 0.0), _lp(SAND, 0.95))
	_add(_cyl(radius * 0.66, radius * 0.72, 0.3, 9), c + Vector3(0.0, 0.95, 0.0), _lp(_jit(EMERALDS[0], rng, 0.04), 0.9), Vector3(0.0, rng.randf(), 0.0))
	return c + Vector3(0.0, 1.1, 0.0)


func _build_scenery() -> void:
	var rng: RandomNumberGenerator = _seeded(7)

	# Small palm island low on the right: sets the scale of the world under the floating one.
	var top: Vector3 = _island(3.0, 3.8, 1.5, rng)
	_palm(top + Vector3(0.4, 0.0, 0.25), 1.0, rng, self)
	_round_tree(top + Vector3(-0.5, 0.0, -0.4), 0.8, rng, self)
	_rock(top + Vector3(-0.6, -0.1, 0.7), 0.45, rng)

	# Warm-stone sea stacks.
	_stack(_at(7.0, 5.0, SEA_Y), 2.4, rng)
	_stack(_at(10.5, 1.5, SEA_Y), 3.4, rng)
	_stack(_at(5.5, -6.5, SEA_Y), 2.0, rng)
	_rock(_at(4.5, 3.0, SEA_Y - 0.05), 1.0, rng, null, true)

	# Far islands fading into the haze: deep emerald hills and one sandstone.
	var far: Array = [[32.0, -14.0, 6.0, 0], [46.0, 10.0, 9.0, 0], [62.0, -34.0, 12.0, 1], [70.0, 22.0, 10.0, 0], [28.0, 9.0, 4.0, 1]]
	for f: Array in far:
		var rad: float = float(f[2])
		var ctop: Vector3 = _island(float(f[0]), float(f[1]), rad, rng)
		var hill_col: Color = _jit(SAND_DARK, rng, 0.04) if int(f[3]) == 1 else _jit(_pick(EMERALDS, rng), rng, 0.05)
		_add(_cyl(0.0, rad * 0.85, rad * 0.75, 7), ctop + Vector3(0.0, rad * 0.35, 0.0), _lp(hill_col, 0.9), Vector3(0.0, rng.randf() * TAU, 0.0))
		if rad >= 6.0:
			for k in 5:
				var a: float = rng.randf() * TAU
				_pine(ctop + Vector3(cos(a), 0.0, sin(a)) * rad * rng.randf_range(0.55, 0.68), rad * 0.16, rng, self)

	_build_sailboat()
	_build_clouds(rng)


func _build_sailboat() -> void:
	var boat := Node3D.new()
	boat.position = _at(20.0, 9.0, SEA_Y + 0.1)
	boat.rotation.y = 0.6
	add_child(boat)
	_add(_box(2.6, 0.5, 1.0), Vector3.ZERO, _lp(WOOD, 0.7), Vector3.ZERO, boat)
	_add(_box(2.62, 0.1, 1.02), Vector3(0.0, 0.2, 0.0), _lp(CORALS[0], 0.7), Vector3.ZERO, boat)
	_add(_cyl(0.04, 0.05, 3.4, 5), Vector3(0.0, 1.9, 0.0), _lp(WOOD_DARK, 0.85), Vector3.ZERO, boat)
	var sail := PrismMesh.new()
	sail.size = Vector3(1.9, 2.8, 0.05)
	_add(sail, Vector3(0.2, 2.1, 0.0), _lp(CREAM, 0.9), Vector3.ZERO, boat)
	var jib := PrismMesh.new()
	jib.size = Vector3(1.0, 1.9, 0.05)
	_add(jib, Vector3(-0.95, 1.7, 0.0), _lp(CREAM.darkened(0.08), 0.9), Vector3.ZERO, boat)
	_bobbers.append({"node": boat, "y": SEA_Y + 0.1, "phase": 1.3, "amp": 0.08})


func _build_clouds(rng: RandomNumberGenerator) -> void:
	# Warm cream, a little emissive so the faceted tops catch the golden light.
	var cloud_mat: ShaderMaterial = _lp(Color("f6e2c6"), 1.0, 0.4)
	for i in 6:
		var root := Node3D.new()
		root.position = _at(rng.randf_range(35.0, 55.0), -60.0 + float(i) * 22.0, rng.randf_range(8.0, 16.0))
		add_child(root)
		for k in 4:
			var r: float = rng.randf_range(2.0, 3.2)
			var b: MeshInstance3D = _add(_blob(r, 7, 4), Vector3(float(k) * 2.5 - 3.5, rng.randf_range(-0.4, 0.5), rng.randf_range(-0.8, 0.8)), cloud_mat, Vector3(0.0, rng.randf() * TAU, 0.0), root)
			b.scale = Vector3(1.0, 0.55, 0.9)
		_clouds.append(root)
