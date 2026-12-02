class_name CityChunk
extends Node3D
## One streamed cell. Roads/props use MultiMesh (1 draw call per piece type),
## buildings are real MeshInstance3D (so Godot's mesh LOD works) and are replaced
## by a cheap box proxy beyond BUILDING_FULL_DETAIL_DIST.

static var _proxy_mesh: BoxMesh

var cell := Vector2i.ZERO


func build(data: Dictionary) -> void:
	cell = data["cell"]
	name = "Chunk_%d_%d" % [cell.x, cell.y]
	var near_d: float = CityConfig.BUILDING_FULL_DETAIL_DIST

	_add_multimesh(CityAssets.meshes.get(CityAssets.ROAD), data["road_x"] + data["road_z"], false, 0.0, 0.0)
	_add_multimesh(CityAssets.meshes.get(CityAssets.INTERSECTION), data["inter"], false, 0.0, 0.0)

	var props: Dictionary = data["props"]
	for nm in props:
		_add_multimesh(CityAssets.meshes.get(nm), props[nm], true, 0.0, 200.0)

	for b in data["buildings"]:
		var mesh: Mesh = CityAssets.meshes.get(b["name"])
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.transform = b["xf"]
		mi.visibility_range_end = near_d
		add_child(mi)

	_add_multimesh(_get_proxy_mesh(), data["proxies"], false, near_d - 10.0, CityConfig.BUILDING_PROXY_DIST)
	_add_collision(data["colliders"])


func _add_multimesh(mesh: Mesh, xforms: Array, shadows: bool, vis_begin: float, vis_end: float) -> void:
	if mesh == null or xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_begin = vis_begin
	mmi.visibility_range_end = vis_end
	add_child(mmi)


func _add_collision(list: Array) -> void:
	var body := StaticBody3D.new()
	body.name = "Collision"
	var shapes: Dictionary = {}
	for c in list:
		var size: Vector3 = c["size"]
		var shape: BoxShape3D = shapes.get(size)
		if shape == null:
			shape = BoxShape3D.new()
			shape.size = size
			shapes[size] = shape
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.transform = c["xf"]
		body.add_child(cs)
	add_child(body)


static func _get_proxy_mesh() -> BoxMesh:
	if _proxy_mesh == null:
		_proxy_mesh = BoxMesh.new()
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.42, 0.24, 0.2)
		m.roughness = 1.0
		_proxy_mesh.material = m
	return _proxy_mesh
