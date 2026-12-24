class_name P2ChunkScalePolicy
extends RefCounted
## Initial geometry-screened streaming policy; budgets remain unbenchmarked.

const CHUNK_WIDTH: float = 40.0
const CHUNK_DEPTH: float = 40.0
const ENTER_RADIUS: float = 60.0
const RELEASE_RADIUS: float = 80.0
const MAX_ACTIVE_CHUNKS: int = 24
const MAX_MATERIALIZED_NODES_PER_CHUNK: int = 128
const MAX_LOADS_PER_PASS: int = 2
const MAX_UNLOADS_PER_PASS: int = 2
const CANDIDATE_PADDING_CHUNKS: int = 2


static func candidate_keys(player_position: Vector2) -> Array:
	var center: Dictionary = P2ChunkWorld.chunk_key_for_position(
		player_position.x, player_position.y, CHUNK_WIDTH, CHUNK_DEPTH
	)
	if not center.get("ok", false):
		return []
	var center_key: Dictionary = center["key"]
	var candidates: Array = []
	for x_offset in range(-CANDIDATE_PADDING_CHUNKS, CANDIDATE_PADDING_CHUNKS + 1):
		for z_offset in range(-CANDIDATE_PADDING_CHUNKS, CANDIDATE_PADDING_CHUNKS + 1):
			candidates.append({"x": int(center_key["x"]) + x_offset, "z": int(center_key["z"]) + z_offset})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["x"]) == int(b["x"]):
			return int(a["z"]) < int(b["z"])
		return int(a["x"]) < int(b["x"])
	)
	return candidates
