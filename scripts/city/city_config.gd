class_name CityConfig
extends RefCounted
## Central tuning values for the procedural city.
## Dimensions were measured from the glTF accessor bounds in "Exports/glTF (Godot)".

## Same seed on every peer => every peer generates the exact same city (nothing to sync).
const WORLD_SEED := 20260402
const ASSET_DIR := "res://Exports/glTF (Godot)/"

# Street_4Lane: 6 m long (X) x 18 m wide (Z) = 12 m asphalt + 2 x 3 m sidewalk.
const ROAD_TILE_LEN := 6.0
const ROAD_WIDTH := 18.0
const HALF_ROAD := 9.0
const ROAD_TILES_PER_BLOCK := 8
const BLOCK_SIZE := ROAD_TILE_LEN * ROAD_TILES_PER_BLOCK   # 48 m of buildable block
const CELL_SIZE := BLOCK_SIZE + ROAD_WIDTH                  # 66 m = one streaming chunk

# Streaming (chunk system)
const VIEW_RADIUS_CELLS := 3        # chunks kept loaded around the player
const UNLOAD_MARGIN := 1            # hysteresis so chunks don't flicker at the border
const BUILDING_FULL_DETAIL_DIST := 140.0   # real building mesh visible up to here
const BUILDING_PROXY_DIST := 320.0         # cheap box proxy beyond that

# Networking
const MAX_PLAYERS := 20
const DEFAULT_PORT := 7777
