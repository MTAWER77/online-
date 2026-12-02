class_name NetManager
extends Node
## ENet multiplayer for up to 20 players.
## - Listen server: one player hosts and plays.
## - Dedicated: `godot --headless -- --server --port=7777`
## The city itself is never sent over the network: it is generated from CityConfig.WORLD_SEED.
## Only player transforms are replicated (20 Hz, interpolated).

signal started
signal failed(reason: String)

var players_root: Node3D
var spawner: MultiplayerSpawner
var world: ChunkManager = null
var _pending_name := "Player"


func setup(chunk_manager: ChunkManager) -> void:
	world = chunk_manager
	players_root = Node3D.new()
	players_root.name = "Players"
	add_child(players_root)
	spawner = MultiplayerSpawner.new()
	spawner.name = "Spawner"
	add_child(spawner)
	spawner.spawn_path = NodePath("../Players")
	spawner.spawn_function = _spawn_player


func local_player() -> CityPlayer:
	if players_root == null:
		return null
	return players_root.get_node_or_null(str(multiplayer.get_unique_id())) as CityPlayer


func host(port: int, dedicated := false, pname := "Host") -> Error:
	var peer := ENetMultiplayerPeer.new()
	var slots := CityConfig.MAX_PLAYERS if dedicated else CityConfig.MAX_PLAYERS - 1
	var err := peer.create_server(port, slots)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_disconnected.connect(_on_peer_left)
	if not dedicated:
		_spawn_for(1, pname)
	started.emit()
	return OK


func join(address: String, port: int, pname: String) -> Error:
	_pending_name = pname
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_lost)
	return OK


func _on_connected() -> void:
	_register_player.rpc_id(1, _pending_name)
	started.emit()


func _on_failed() -> void:
	multiplayer.multiplayer_peer = null
	failed.emit("Connection failed")


func _on_server_lost() -> void:
	multiplayer.multiplayer_peer = null
	for c in players_root.get_children():
		c.queue_free()
	failed.emit("Server disconnected")


@rpc("any_peer", "call_remote", "reliable")
func _register_player(pname: String) -> void:
	if not multiplayer.is_server():
		return
	_spawn_for(multiplayer.get_remote_sender_id(), pname)


func _spawn_for(id: int, pname: String) -> void:
	if players_root.has_node(str(id)):
		return
	if players_root.get_child_count() >= CityConfig.MAX_PLAYERS:
		if id != 1:
			multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	var clean := pname.strip_edges().substr(0, 16)
	if clean.is_empty():
		clean = "Player"
	# spawn inside the central plaza (cell 0,0 is always a plaza)
	var pos := Vector3(33.0 + randf_range(-8.0, 8.0), 1.5, 33.0 + randf_range(-8.0, 8.0))
	spawner.spawn({"id": id, "name": clean, "pos": pos})


## Runs on EVERY peer when the server spawns a player.
func _spawn_player(data: Variant) -> Node:
	var d: Dictionary = data
	var p := CityPlayer.new()
	p.name = str(d["id"])
	p.peer_id = int(d["id"])
	p.display_name = str(d["name"])
	p.position = d["pos"]
	p.world = world
	p.set_multiplayer_authority(int(d["id"]))
	return p


func _on_peer_left(id: int) -> void:
	var n := players_root.get_node_or_null(str(id))
	if n != null:
		n.queue_free()
