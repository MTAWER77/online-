class_name CityAssets
extends RefCounted
## Loads the kit pieces once, keeps their Mesh + AABB. Read-only after load_all(),
## so worker threads can read it safely.

const ROAD := "Street_4Lane"
const INTERSECTION := "Street_4WayIntersection"
const BUILDINGS := ["Building_Small_1", "Building_Medium_2_001", "Building_Large_2"]
const PROPS := ["Prop_Bollard", "Prop_Planter_Single", "Prop_ManholeCover"]

static var meshes: Dictionary = {}   # name -> Mesh
static var aabbs: Dictionary = {}    # name -> AABB
static var loaded := false


static func load_all() -> void:
	if loaded:
		return
	var names: Array = [ROAD, INTERSECTION] + BUILDINGS + PROPS
	for n in names:
		_load_one(n)
	loaded = true


static func _load_one(n: String) -> void:
	var path := CityConfig.ASSET_DIR + n + ".gltf"
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("CityAssets: cannot load " + path)
		return
	var root := scene.instantiate()
	var mi := _find_mesh_instance(root)
	if mi != null:
		meshes[n] = mi.mesh
		aabbs[n] = mi.get_aabb()
	else:
		push_error("CityAssets: no mesh in " + path)
	root.free()


static func _find_mesh_instance(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		return n as MeshInstance3D
	for c in n.get_children():
		var r := _find_mesh_instance(c)
		if r != null:
			return r
	return null


## Buildings are authored with their origin on the facade plane (z = 0) and the
## facade facing +Z, the body extending toward -Z.
static func width(nm: String) -> float:
	var bb: AABB = aabbs[nm]
	return bb.size.x


static func depth(nm: String) -> float:
	var bb: AABB = aabbs[nm]
	return maxf(-bb.position.z, 0.1)
