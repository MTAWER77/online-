class_name ChunkManager
extends Node3D
## Chunk streaming: generates chunk data on WorkerThreadPool threads, then builds the nodes
## on the main thread (max 1 chunk per frame) and unloads far chunks with hysteresis.

signal chunk_built(cell: Vector2i)

const MAX_JOBS := 3

var focus_provider: Callable = Callable()
var chunks: Dictionary = {}   # Vector2i -> CityChunk
var jobs: Dictionary = {}     # Vector2i -> {tid, out}
var _refresh_t := 0.0


static func world_to_cell(p: Vector3) -> Vector2i:
	var P: float = CityConfig.CELL_SIZE
	var h: float = CityConfig.HALF_ROAD
	return Vector2i(floori((p.x + h) / P), floori((p.z + h) / P))


func is_ready_at(p: Vector3) -> bool:
	return chunks.has(world_to_cell(p))


func _focus() -> Vector3:
	if focus_provider.is_valid():
		return focus_provider.call()
	return Vector3.ZERO


func _process(delta: float) -> void:
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = 0.2
		_refresh()
	_collect()


func _refresh() -> void:
	var cell := world_to_cell(_focus())
	var r: int = CityConfig.VIEW_RADIUS_CELLS

	var wanted: Array = []
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dz * dz <= r * r + 1:
				wanted.append(cell + Vector2i(dx, dz))
	wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - cell).length_squared() < (b - cell).length_squared())
	for c in wanted:
		if jobs.size() >= MAX_JOBS:
			break
		var cv: Vector2i = c
		if chunks.has(cv) or jobs.has(cv):
			continue
		var out: Dictionary = {}
		var tid := WorkerThreadPool.add_task(_gen_task.bind(cv, out))
		jobs[cv] = {"tid": tid, "out": out}

	var ur: int = r + CityConfig.UNLOAD_MARGIN
	for key in chunks.keys():
		var kv: Vector2i = key
		if (kv - cell).length_squared() > ur * ur + 1:
			(chunks[key] as Node).queue_free()
			chunks.erase(key)


func _gen_task(cell: Vector2i, out: Dictionary) -> void:
	out["data"] = CityLayout.generate(cell)


func _collect() -> void:
	var built := 0
	for key in jobs.keys():
		if built >= 1:
			break
		var job: Dictionary = jobs[key]
		var tid: int = job["tid"]
		if not WorkerThreadPool.is_task_completed(tid):
			continue
		WorkerThreadPool.wait_for_task_completion(tid)
		jobs.erase(key)
		var out: Dictionary = job["out"]
		if not out.has("data"):
			continue
		var cell: Vector2i = key
		var lim: int = CityConfig.VIEW_RADIUS_CELLS + CityConfig.UNLOAD_MARGIN
		if (cell - world_to_cell(_focus())).length_squared() > lim * lim + 1:
			continue   # player already moved away, drop it
		var chunk := CityChunk.new()
		add_child(chunk)
		chunk.build(out["data"])
		chunks[cell] = chunk
		built += 1
		chunk_built.emit(cell)


func _exit_tree() -> void:
	for key in jobs.keys():
		WorkerThreadPool.wait_for_task_completion(int(jobs[key]["tid"]))
	jobs.clear()
