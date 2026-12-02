class_name CityLayout
extends RefCounted
## Pure-data, deterministic generator for one chunk ("cell"). Safe to run on a worker thread.
##
## A cell contains: 1 four-way intersection (at its min corner), 8 road tiles along +X,
## 8 road tiles along +Z and one 48x48 m block that is either a plaza or a ring of buildings
## whose facades face the surrounding streets. Downtown (near 0,0) favours large buildings.

const ASPHALT_TOP := -0.15


static func cell_seed(ix: int, iz: int) -> int:
	var h: int = CityConfig.WORLD_SEED * 73856093 + ix * 19349663 + iz * 83492791
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return h & 0x7fffffff


static func generate(cell: Vector2i) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = cell_seed(cell.x, cell.y)

	var P: float = CityConfig.CELL_SIZE
	var S: float = CityConfig.BLOCK_SIZE
	var half: float = CityConfig.HALF_ROAD
	var tile: float = CityConfig.ROAD_TILE_LEN
	var x0: float = cell.x * P
	var z0: float = cell.y * P

	var road_x: Array = []
	var road_z: Array = []
	var inter: Array = [Transform3D(Basis.IDENTITY, Vector3(x0, 0.0, z0))]
	var buildings: Array = []
	var proxies: Array = []
	var props: Dictionary = {}
	var colliders: Array = []

	# --- roads + street furniture -------------------------------------------
	var rot_z := Basis(Vector3.UP, PI * 0.5)
	for i in CityConfig.ROAD_TILES_PER_BLOCK:
		var off: float = half + tile * 0.5 + tile * i
		road_x.append(Transform3D(Basis.IDENTITY, Vector3(x0 + off, 0.0, z0)))
		road_z.append(Transform3D(rot_z, Vector3(x0, 0.0, z0 + off)))
		for side in [-1.0, 1.0]:
			var sd: float = side
			if rng.randf() < 0.30:
				_add_prop(props, "Prop_Bollard", Vector3(x0 + off + rng.randf_range(-2.0, 2.0), 0.0, z0 + sd * 6.4), 0.0)
			if rng.randf() < 0.30:
				_add_prop(props, "Prop_Bollard", Vector3(x0 + sd * 6.4, 0.0, z0 + off + rng.randf_range(-2.0, 2.0)), 0.0)
		if rng.randf() < 0.12:
			_add_prop(props, "Prop_ManholeCover", Vector3(x0 + off, -0.14, z0 + rng.randf_range(-5.0, 5.0)), 0.0)

	# --- ground colliders (asphalt is 15 cm below the sidewalk) ------------
	var mid: float = half + S * 0.5
	_box(colliders, x0, z0, ASPHALT_TOP, 18.0, 18.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var fx: float = sx
			var fz: float = sz
			_box(colliders, x0 + fx * 7.5, z0 + fz * 7.5, 0.0, 3.0, 3.0)
	_box(colliders, x0 + mid, z0, ASPHALT_TOP, S, 12.0)
	_box(colliders, x0 + mid, z0 - 7.5, 0.0, S, 3.0)
	_box(colliders, x0 + mid, z0 + 7.5, 0.0, S, 3.0)
	_box(colliders, x0, z0 + mid, ASPHALT_TOP, 12.0, S)
	_box(colliders, x0 - 7.5, z0 + mid, 0.0, 3.0, S)
	_box(colliders, x0 + 7.5, z0 + mid, 0.0, 3.0, S)
	_box(colliders, x0 + mid, z0 + mid, 0.0, S, S)

	# --- the block ------------------------------------------------------------
	var bx0: float = x0 + half
	var bz0: float = z0 + half
	var is_plaza := (cell == Vector2i.ZERO) or rng.randf() < 0.10
	if is_plaza:
		_build_plaza(rng, props, bx0, bz0, S)
	else:
		_build_buildings(rng, buildings, proxies, colliders, bx0, bz0, S, Vector2(cell).length())

	return {
		"cell": cell,
		"road_x": road_x,
		"road_z": road_z,
		"inter": inter,
		"buildings": buildings,
		"proxies": proxies,
		"props": props,
		"colliders": colliders,
	}


# ---------------------------------------------------------------------------

static func _box(list: Array, cx: float, cz: float, top: float, sx: float, sz: float) -> void:
	list.append({
		"xf": Transform3D(Basis.IDENTITY, Vector3(cx, top - 0.25, cz)),
		"size": Vector3(sx, 0.5, sz),
	})


static func _add_prop(props: Dictionary, nm: String, pos: Vector3, yaw: float) -> void:
	if not CityAssets.aabbs.has(nm):
		return
	var bb: AABB = CityAssets.aabbs[nm]
	pos.y -= bb.position.y   # put the bottom of the prop on the given height
	if not props.has(nm):
		props[nm] = []
	props[nm].append(Transform3D(Basis(Vector3.UP, yaw), pos))


static func _build_plaza(rng: RandomNumberGenerator, props: Dictionary, bx0: float, bz0: float, S: float) -> void:
	var t := 0.0
	while t <= S:
		var edge_pts := [
			Vector3(bx0 + t, 0.0, bz0 + 1.2), Vector3(bx0 + t, 0.0, bz0 + S - 1.2),
			Vector3(bx0 + 1.2, 0.0, bz0 + t), Vector3(bx0 + S - 1.2, 0.0, bz0 + t)]
		for p in edge_pts:
			if rng.randf() < 0.8:
				_add_prop(props, "Prop_Bollard", p, 0.0)
		t += 3.0
	t = 6.0
	while t < S - 5.0:
		var planter_pts := [
			Vector3(bx0 + t, 0.0, bz0 + 4.0), Vector3(bx0 + t, 0.0, bz0 + S - 4.0),
			Vector3(bx0 + 4.0, 0.0, bz0 + t), Vector3(bx0 + S - 4.0, 0.0, bz0 + t)]
		for p in planter_pts:
			if rng.randf() < 0.7:
				_add_prop(props, "Prop_Planter_Single", p, 0.0)
		t += 6.0


static func _district_weights(dist: float) -> Array:
	# index order == CityAssets.BUILDINGS: small, medium, large
	var downtown: float = clampf(1.0 - dist / 8.0, 0.0, 1.0)
	return [1.0 + (1.0 - downtown) * 3.0, 1.0 + downtown * 1.5, 0.15 + downtown * 3.0]


static func _pick(rng: RandomNumberGenerator, idx: Array, w: Array) -> int:
	var total := 0.0
	for x in w:
		total += float(x)
	var r := rng.randf() * total
	for k in idx.size():
		r -= float(w[k])
		if r <= 0.0:
			return int(idx[k])
	return int(idx[idx.size() - 1])


static func _build_buildings(rng: RandomNumberGenerator, buildings: Array, proxies: Array, colliders: Array, bx0: float, bz0: float, S: float, dist: float) -> void:
	var usable: Array = []
	for i in CityAssets.BUILDINGS.size():
		var nm: String = CityAssets.BUILDINGS[i]
		if CityAssets.aabbs.has(nm) and CityAssets.depth(nm) <= S * 0.5 and CityAssets.width(nm) <= S:
			usable.append(i)
	if usable.is_empty():
		return
	var weights := _district_weights(dist)
	var ring := 0.0
	for i in usable:
		ring = maxf(ring, CityAssets.depth(CityAssets.BUILDINGS[i]))

	# facing = direction the facade looks at (toward the street)
	var edges := [
		{"facing": Vector2(0, -1), "anchor": Vector2(bx0, bz0), "along": Vector2(1, 0), "trim": false},
		{"facing": Vector2(0, 1), "anchor": Vector2(bx0, bz0 + S), "along": Vector2(1, 0), "trim": false},
		{"facing": Vector2(-1, 0), "anchor": Vector2(bx0, bz0), "along": Vector2(0, 1), "trim": true},
		{"facing": Vector2(1, 0), "anchor": Vector2(bx0 + S, bz0), "along": Vector2(0, 1), "trim": true},
	]
	for e in edges:
		var a := 0.0
		var b := S
		if e["trim"]:
			a = ring
			b = S - ring
		_fill_edge(rng, buildings, proxies, colliders, e, a, b, usable, weights)


static func _fill_edge(rng: RandomNumberGenerator, buildings: Array, proxies: Array, colliders: Array, e: Dictionary, a: float, b: float, usable: Array, weights: Array) -> void:
	var facing: Vector2 = e["facing"]
	var anchor: Vector2 = e["anchor"]
	var along: Vector2 = e["along"]
	var rot := Basis(Vector3.UP, atan2(facing.x, facing.y))
	var s := a + rng.randf_range(0.0, 1.5)
	while true:
		var cand: Array = []
		var w: Array = []
		for i in usable:
			var nm0: String = CityAssets.BUILDINGS[i]
			if CityAssets.width(nm0) <= b - s:
				cand.append(i)
				w.append(weights[i])
		if cand.is_empty():
			break
		var pick := _pick(rng, cand, w)
		var nm: String = CityAssets.BUILDINGS[pick]
		var bb: AABB = CityAssets.aabbs[nm]
		var width: float = bb.size.x
		var depth: float = CityAssets.depth(nm)
		var cx: float = bb.get_center().x
		var front: Vector2 = anchor + along * (s + width * 0.5)
		var origin := Vector3(front.x, 0.0, front.y) - rot * Vector3(cx, 0.0, 0.0)
		var xf := Transform3D(rot, origin)
		buildings.append({"name": nm, "xf": xf})
		var center_local := Vector3(cx, bb.size.y * 0.5, -depth * 0.5)
		var box_size := Vector3(width, bb.size.y, depth)
		colliders.append({"xf": Transform3D(rot, xf * center_local), "size": box_size})
		proxies.append(Transform3D(rot * Basis.from_scale(box_size * 0.97), xf * center_local))
		s += width + rng.randf_range(0.0, 1.2)
