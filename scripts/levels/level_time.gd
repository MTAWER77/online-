class_name LevelTime
extends RefCounted
## Shared clock for every moving thing in the level.
## Online it uses the host-synced network clock, so both players see the same cars/lasers/platforms.

static func now() -> float:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		var nm: Node = tree.root.get_node_or_null("NetworkManager")
		if nm != null and nm.has_method("get_clock"):
			var clk = nm.get_clock()
			if clk != null and clk.is_running() and (clk.is_synced() or nm.is_host()):
				return clk.get_network_time()
	return Time.get_ticks_msec() / 1000.0

## Hurt the cart (only the host actually respawns it; _hurt ignores clients).
static func hurt(body: Node, reason: String) -> void:
	if body.is_in_group("cart") and body.has_method("_hurt"):
		body._hurt(reason)
