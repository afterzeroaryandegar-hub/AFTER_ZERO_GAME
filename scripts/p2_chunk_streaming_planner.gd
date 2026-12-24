class_name P2ChunkStreamingPlanner
extends RefCounted
## Pure-data deterministic streaming planner. All radii and per-pass budgets are explicit.

const VECTOR_EPSILON: float = 0.000000001


static func plan(
	player_position: Vector2,
	movement_velocity: Vector2,
	chunk_width: float,
	chunk_depth: float,
	enter_radius: float,
	release_radius: float,
	candidate_keys: Array,
	active_states: Array,
	route_relevance_keys: Array,
	safety_priority_keys: Array,
	max_loads: int,
	max_unloads: int
) -> Dictionary:
	for value in [player_position.x, player_position.y, movement_velocity.x, movement_velocity.y, chunk_width, chunk_depth, enter_radius, release_radius]:
		if not is_finite(value):
			return _failure("NONFINITE_STREAMING_INPUT")
	if chunk_width <= 0.0 or chunk_depth <= 0.0 or enter_radius < 0.0 or release_radius <= enter_radius or max_loads < 0 or max_unloads < 0:
		return _failure("INVALID_STREAMING_POLICY")
	var player_chunk_x: int = P2SeedRng.chunk_coordinate(player_position.x, chunk_width)
	var player_chunk_z: int = P2SeedRng.chunk_coordinate(player_position.y, chunk_depth)
	if player_chunk_x == P2SeedRng.INVALID_CHUNK_COORDINATE or player_chunk_z == P2SeedRng.INVALID_CHUNK_COORDINATE:
		return _failure("INVALID_PLAYER_CHUNK_COORDINATE")
	var active_by_id: Dictionary = {}
	for state in active_states:
		if not (state is Dictionary):
			return _failure("INVALID_ACTIVE_CHUNK_STATE")
		var key: Variant = state.get("chunk_key", null)
		if not _valid_key(key):
			return _failure("INVALID_ACTIVE_CHUNK_KEY")
		var identity: String = _identity(key)
		if active_by_id.has(identity):
			return _failure("DUPLICATE_ACTIVE_CHUNK_KEY", [identity])
		active_by_id[identity] = state
	var route_ids: Dictionary = {}
	for key in route_relevance_keys:
		if not _valid_key(key):
			return _failure("INVALID_ROUTE_RELEVANCE_CHUNK_KEY")
		route_ids[_identity(key)] = true
	var safety_ids: Dictionary = {}
	for key in safety_priority_keys:
		if not _valid_key(key):
			return _failure("INVALID_SAFETY_PRIORITY_CHUNK_KEY")
		safety_ids[_identity(key)] = true
	var candidates: Dictionary = {}
	for key in candidate_keys:
		if not _valid_key(key):
			return _failure("INVALID_CANDIDATE_CHUNK_KEY")
		var identity: String = _identity(key)
		if candidates.has(identity):
			return _failure("DUPLICATE_CANDIDATE_CHUNK_KEY", [identity])
		candidates[identity] = key
	var velocity_length: float = movement_velocity.length()
	var direction: Vector2 = movement_velocity / velocity_length if velocity_length > VECTOR_EPSILON else Vector2.ZERO
	var load_candidates: Array = []
	var retained: Array = []
	for identity in candidates:
		if active_by_id.has(identity):
			continue
		var key: Dictionary = candidates[identity]
		var center := Vector2((float(key["x"]) + 0.5) * chunk_width, (float(key["z"]) + 0.5) * chunk_depth)
		var offset: Vector2 = center - player_position
		var nearest := Vector2(clampf(player_position.x, float(key["x"]) * chunk_width, (float(key["x"]) + 1.0) * chunk_width), clampf(player_position.y, float(key["z"]) * chunk_depth, (float(key["z"]) + 1.0) * chunk_depth))
		var distance_sq: float = nearest.distance_squared_to(player_position)
		if distance_sq > enter_radius * enter_radius and not (int(key["x"]) == player_chunk_x and int(key["z"]) == player_chunk_z):
			continue
		var safety_rank: int = 0 if int(key["x"]) == player_chunk_x and int(key["z"]) == player_chunk_z else (1 if safety_ids.has(identity) else 2)
		var direction_score: float = offset.normalized().dot(direction) if velocity_length > VECTOR_EPSILON and distance_sq > VECTOR_EPSILON else 0.0
		load_candidates.append({
			"identity": identity, "chunk_key": key,
			"safety_rank": safety_rank, "direction_score": direction_score,
			"route_rank": 0 if route_ids.has(identity) else 1,
			"distance_sq": distance_sq
		})
	load_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["safety_rank"]) != int(b["safety_rank"]):
			return int(a["safety_rank"]) < int(b["safety_rank"])
		if not is_equal_approx(float(a["direction_score"]), float(b["direction_score"])):
			return float(a["direction_score"]) > float(b["direction_score"])
		if int(a["route_rank"]) != int(b["route_rank"]):
			return int(a["route_rank"]) < int(b["route_rank"])
		if not is_equal_approx(float(a["distance_sq"]), float(b["distance_sq"])):
			return float(a["distance_sq"]) < float(b["distance_sq"])
		return int(a["chunk_key"]["x"]) < int(b["chunk_key"]["x"]) or (int(a["chunk_key"]["x"]) == int(b["chunk_key"]["x"]) and int(a["chunk_key"]["z"]) < int(b["chunk_key"]["z"]))
	)
	var unload_candidates: Array = []
	var blocked_unloads: Array = []
	for identity in active_by_id:
		var state: Dictionary = active_by_id[identity]
		var key: Dictionary = state["chunk_key"]
		var center := Vector2((float(key["x"]) + 0.5) * chunk_width, (float(key["z"]) + 0.5) * chunk_depth)
		var nearest := Vector2(clampf(player_position.x, float(key["x"]) * chunk_width, (float(key["x"]) + 1.0) * chunk_width), clampf(player_position.y, float(key["z"]) * chunk_depth, (float(key["z"]) + 1.0) * chunk_depth))
		var distance_sq: float = nearest.distance_squared_to(player_position)
		if (int(key["x"]) == player_chunk_x and int(key["z"]) == player_chunk_z) or distance_sq <= release_radius * release_radius:
			retained.append(key)
			continue
		var blocked: bool = bool(state.get("dirty", false)) or bool(state.get("authoritative_ownership", false)) or bool(state.get("save_in_flight", false)) or bool(state.get("capture_in_flight", false)) or not bool(state.get("lifecycle_token_valid", true))
		if blocked:
			blocked_unloads.append({"chunk_key": key, "reason": "UNLOAD_SAFETY_GATE"})
		else:
			unload_candidates.append({"chunk_key": key, "distance_sq": distance_sq})
	unload_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(float(a["distance_sq"]), float(b["distance_sq"])):
			return float(a["distance_sq"]) > float(b["distance_sq"])
		var left: Dictionary = a["chunk_key"]
		var right: Dictionary = b["chunk_key"]
		return int(left["x"]) < int(right["x"]) or (int(left["x"]) == int(right["x"]) and int(left["z"]) < int(right["z"]))
	)
	blocked_unloads.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var left: Dictionary = a["chunk_key"]
		var right: Dictionary = b["chunk_key"]
		return int(left["x"]) < int(right["x"]) or (int(left["x"]) == int(right["x"]) and int(left["z"]) < int(right["z"]))
	)
	var load_now: Array = []
	var load_deferred: Array = []
	for index in range(load_candidates.size()):
		var item: Dictionary = load_candidates[index]
		if index < max_loads:
			load_now.append(item["chunk_key"])
		else:
			load_deferred.append(item["chunk_key"])
	var unload_now: Array = []
	var unload_deferred: Array = []
	for index in range(unload_candidates.size()):
		if index < max_unloads:
			unload_now.append(unload_candidates[index]["chunk_key"])
		else:
			unload_deferred.append(unload_candidates[index]["chunk_key"])
	retained.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["x"]) < int(b["x"]) or (int(a["x"]) == int(b["x"]) and int(a["z"]) < int(b["z"]))
	)
	return {
		"ok": true, "load_now": load_now, "load_deferred": load_deferred,
		"unload_now": unload_now, "unload_deferred": unload_deferred,
		"unload_blocked": blocked_unloads, "retained": retained
	}


static func _valid_key(value: Variant) -> bool:
	return value is Dictionary and value.size() == 2 and typeof(value.get("x", null)) == TYPE_INT and typeof(value.get("z", null)) == TYPE_INT


static func _identity(key: Dictionary) -> String:
	return "%d,%d" % [int(key["x"]), int(key["z"])]


static func _failure(code: String, refs: Array = []) -> Dictionary:
	return {"ok": false, "error": code, "refs": refs}


