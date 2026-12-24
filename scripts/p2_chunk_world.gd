class_name P2ChunkWorld
extends RefCounted
## Pure-data chunk descriptor, sparse delta and entity-index helpers. Dimensions are explicit inputs.

const DELTA_SCHEMA_VERSION: int = 1
const INVALID_CHUNK_COORDINATE: int = 0x7FFFFFFFFFFFFFFF


static func chunk_key_for_position(x: float, z: float, width: float, depth: float) -> Dictionary:
	if not is_finite(x) or not is_finite(z) or not is_finite(width) or not is_finite(depth) or width <= 0.0 or depth <= 0.0:
		return _failure("INVALID_CHUNK_DIMENSIONS_OR_POSITION")
	var cx: int = P2SeedRng.chunk_coordinate(x, width)
	var cz: int = P2SeedRng.chunk_coordinate(z, depth)
	if cx == P2SeedRng.INVALID_COORDINATE or cz == P2SeedRng.INVALID_COORDINATE:
		return _failure("INVALID_CHUNK_COORDINATE")
	return {"ok": true, "key": {"x": cx, "z": cz}}


static func chunk_bounds(key: Dictionary, width: float, depth: float) -> Dictionary:
	if not _valid_key(key) or not is_finite(width) or not is_finite(depth) or width <= 0.0 or depth <= 0.0:
		return _failure("INVALID_CHUNK_BOUNDS")
	var min_x: float = float(key["x"]) * width
	var min_z: float = float(key["z"]) * depth
	return {"ok": true, "bounds": [min_x, min_z, min_x + width, min_z + depth]}


static func generate_chunk_descriptor(macro_model: Dictionary, key: Dictionary, width: float, depth: float) -> Dictionary:
	var macro_validation: Dictionary = P2MacroWorld.validate_model(macro_model)
	if not macro_validation.get("ok", false):
		return _failure("INVALID_MACRO_SOURCE", [str(macro_validation.get("error", ""))])
	var bounds_result: Dictionary = chunk_bounds(key, width, depth)
	if not bounds_result.get("ok", false):
		return bounds_result
	var bounds: Array = bounds_result["bounds"]
	var min_x: float = float(bounds[0])
	var min_z: float = float(bounds[1])
	var max_x: float = float(bounds[2])
	var max_z: float = float(bounds[3])
	var features: Array = []
	var seam_map: Dictionary = {}
	for road in macro_model.get("road_edges", []):
		var points: Array = road.get("points", [])
		for segment_index in range(points.size() - 1):
			var pieces: Array = _split_segment(points[segment_index], points[segment_index + 1], width, depth)
			for piece_index in range(pieces.size()):
				var piece: Dictionary = pieces[piece_index]
				if piece["chunk"] != [int(key["x"]), int(key["z"])]:
					continue
				var road_id: String = str(road["edge_id"])
				var feature_id: String = _stable_id("chunk_road_piece", [road_id, str(segment_index), str(piece_index), str(key["x"]), str(key["z"])])
				features.append({
					"feature_id": feature_id,
					"feature_type_id": "road_segment",
					"source_road_id": road_id,
					"road_class": str(road["road_class"]),
					"source_segment_index": segment_index,
					"piece_index": piece_index,
					"geometry": [piece["start"], piece["end"]]
				})
				_add_seam_connectors(seam_map, road_id, piece["start"], width, depth)
				_add_seam_connectors(seam_map, road_id, piece["end"], width, depth)
	var landmark_descriptors: Array = []
	for landmark in macro_model.get("landmark_anchors", []):
		var landmark_x: float = float(landmark["x"])
		var landmark_z: float = float(landmark["z"])
		if min_x <= landmark_x and landmark_x < max_x and min_z <= landmark_z and landmark_z < max_z:
			landmark_descriptors.append({
				"landmark_id": str(landmark["landmark_id"]),
				"district_id": str(landmark["district_id"]),
				"archetype_id": str(landmark["archetype_id"]),
				"position": [landmark_x, landmark_z]
			})
	landmark_descriptors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["landmark_id"]) < str(b["landmark_id"])
	)
	features.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["feature_id"]) < str(b["feature_id"])
	)
	var seams: Array = _dictionary_values_sorted(seam_map)
	var district_refs: Array = []
	for district in macro_model.get("districts", []):
		if min_x <= float(district["x"]) and float(district["x"]) < max_x and min_z <= float(district["z"]) and float(district["z"]) < max_z:
			district_refs.append(str(district["district_id"]))
	district_refs.sort()
	var base := {
		"chunk_key": key.duplicate(true),
		"chunk_width": width,
		"chunk_depth": depth,
		"generator_version": str(macro_model["generator_version"]),
		"content_catalog_version": str(macro_model["content_catalog_version"]),
		"macro_model_hash": str(macro_model["canonical_model_hash"]),
		"district_refs": district_refs,
		"landmark_descriptors": landmark_descriptors,
		"feature_descriptors": features,
		"seam_connectors": seams,
		"navigation_metadata": {
			"road_feature_ids": features.map(func(item: Dictionary) -> String: return str(item["feature_id"])),
			"boundary_connector_ids": seams.map(func(item: Dictionary) -> String: return str(item["connector_id"])),
			"geometry_only": true
		}
	}
	base["descriptor_hash"] = _sha256_hex(_canonical_json(base).to_utf8_buffer())
	var validation: Dictionary = validate_chunk_descriptor(base)
	return base if validation.get("ok", false) else validation




static func project_district_placements(
	compositions: Array,
	key: Dictionary,
	width: float,
	depth: float
) -> Dictionary:
	var bounds_result: Dictionary = chunk_bounds(key, width, depth)
	if not bounds_result.get("ok", false):
		return bounds_result
	var bounds: Array = bounds_result["bounds"]
	var placements: Array = []
	var district_ids: Dictionary = {}
	var world_seed: String = ""
	var generator_version: String = ""
	var catalog_version: String = ""
	for composition in compositions:
		if not (composition is Dictionary):
			return _failure("INVALID_DISTRICT_COMPOSITION")
		var validation: Dictionary = P2DistrictComposer.validate_composition(composition)
		if not validation.get("ok", false):
			return _failure("INVALID_DISTRICT_COMPOSITION", [str(validation.get("error", ""))])
		if world_seed.is_empty():
			world_seed = str(composition["world_seed"])
			generator_version = str(composition["generator_version"])
			catalog_version = str(composition["content_catalog_version"])
		elif world_seed != str(composition["world_seed"]) or generator_version != str(composition["generator_version"]) or catalog_version != str(composition["content_catalog_version"]):
			return _failure("MIXED_DISTRICT_COMPOSITION_PROVENANCE")
		var district_id: String = str(composition["district_id"])
		if district_ids.has(district_id):
			return _failure("DUPLICATE_DISTRICT_COMPOSITION", [district_id])
		district_ids[district_id] = true
		for placement in composition["placements"]:
			var position: Array = placement["position"]
			var x: float = float(position[0])
			var z: float = float(position[1])
			if float(bounds[0]) <= x and x < float(bounds[2]) and float(bounds[1]) <= z and z < float(bounds[3]):
				placements.append(placement.duplicate(true))
	placements.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["placement_id"]) < str(b["placement_id"])
	)
	var ids: Array = []
	for placement in placements:
		ids.append(str(placement["placement_id"]))
	if ids.size() != _sorted_unique_strings(ids).size():
		return _failure("DUPLICATE_CHUNK_DISTRICT_PLACEMENT")
	return {"ok": true, "chunk_key": key.duplicate(true), "placements": placements}




static func project_local_streets(
	generation: Dictionary,
	key: Dictionary,
	width: float,
	depth: float,
	expected_macro_hash: String
) -> Dictionary:
	var bounds_result: Dictionary = chunk_bounds(key, width, depth)
	if not bounds_result.get("ok", false):
		return bounds_result
	if generation.is_empty():
		return {"ok": true, "chunk_key": key.duplicate(true), "streets": []}
	var base: Dictionary = generation.duplicate(true)
	var digest: String = str(base.get("local_street_generation_hash", ""))
	base.erase("local_street_generation_hash")
	if digest.length() != 64 or _sha256_hex(_canonical_json(base).to_utf8_buffer()) != digest:
		return _failure("LOCAL_STREET_GENERATION_HASH_MISMATCH")
	if int(generation.get("local_street_generation_version", -1)) != P2DistrictLocalStreetGenerator.GENERATION_VERSION or str(generation.get("macro_model_hash", "")) != expected_macro_hash:
		return _failure("LOCAL_STREET_GENERATION_PROVENANCE_MISMATCH")
	var bounds: Array = bounds_result["bounds"]
	var projected: Array = []
	for street in generation.get("local_streets", []):
		if not (street is Dictionary):
			return _failure("INVALID_LOCAL_STREET_RECORD")
		var points: Array = street.get("points", [])
		var road_width: float = float(street.get("road_width", 0.0))
		if str(street.get("street_id", "")).is_empty() or str(street.get("district_id", "")).is_empty() or points.size() != 2 or not is_finite(road_width) or road_width <= 0.0:
			return _failure("INVALID_LOCAL_STREET_RECORD")
		for point in points:
			if not (point is Array) or point.size() != 2:
				return _failure("INVALID_LOCAL_STREET_RECORD")
			for coordinate in point:
				if (typeof(coordinate) != TYPE_INT and typeof(coordinate) != TYPE_FLOAT) or not is_finite(float(coordinate)):
					return _failure("INVALID_LOCAL_STREET_RECORD")
		var clipped: Variant = _clip_segment_to_bounds(points[0], points[1], bounds)
		if clipped == null:
			continue
		var start: Array = clipped["start"]
		var finish: Array = clipped["end"]
		var delta := Vector2(float(finish[0]) - float(start[0]), float(finish[1]) - float(start[1]))
		if delta.length() <= 0.000000001:
			continue
		var record: Dictionary = street.duplicate(true)
		record["points"] = [start, finish]
		record["chunk_segment_length"] = delta.length()
		projected.append(record)
	projected.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if str(a["street_id"]) == str(b["street_id"]):
			return _canonical_json(a["points"]) < _canonical_json(b["points"])
		return str(a["street_id"]) < str(b["street_id"])
	)
	return {"ok": true, "chunk_key": key.duplicate(true), "streets": projected}


static func project_district_surfaces(
	regions: Array,
	key: Dictionary,
	width: float,
	depth: float
) -> Dictionary:
	var bounds_result: Dictionary = chunk_bounds(key, width, depth)
	if not bounds_result.get("ok", false):
		return bounds_result
	var bounds: Array = bounds_result["bounds"]
	var projected: Array = []
	var seen_ids: Dictionary = {}
	for region in regions:
		if not (region is Dictionary):
			return _failure("INVALID_DISTRICT_SURFACE_REGION")
		var district_id: String = str(region.get("district_id", ""))
		var family: String = str(region.get("family", ""))
		var raw_polygon: Array = region.get("polygon", [])
		if district_id.is_empty() or family.is_empty() or raw_polygon.size() < 3 or seen_ids.has(district_id):
			return _failure("INVALID_DISTRICT_SURFACE_REGION")
		seen_ids[district_id] = true
		var polygon: Array[Vector2] = []
		for point in raw_polygon:
			if not (point is Array) or point.size() != 2:
				return _failure("INVALID_DISTRICT_SURFACE_POLYGON")
			if (typeof(point[0]) != TYPE_INT and typeof(point[0]) != TYPE_FLOAT) or (typeof(point[1]) != TYPE_INT and typeof(point[1]) != TYPE_FLOAT):
				return _failure("INVALID_DISTRICT_SURFACE_POLYGON")
			var x: float = float(point[0])
			var z: float = float(point[1])
			if not is_finite(x) or not is_finite(z):
				return _failure("INVALID_DISTRICT_SURFACE_POLYGON")
			polygon.append(Vector2(x, z))
		var clipped: Array[Vector2] = _clip_polygon_to_bounds(polygon, bounds)
		clipped = _deduplicate_polygon_points(clipped)
		if clipped.size() < 3:
			continue
		var area: float = _polygon_area(clipped)
		if not is_finite(area) or area <= 0.000000001:
			continue
		var points: Array = []
		for point in clipped:
			points.append([point.x, point.y])
		projected.append({"district_id": district_id, "family": family, "points": points, "area": area})
	projected.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["district_id"]) < str(b["district_id"])
	)
	return {"ok": true, "chunk_key": key.duplicate(true), "surfaces": projected}


static func _clip_polygon_to_bounds(polygon: Array[Vector2], bounds: Array) -> Array[Vector2]:
	var clipped: Array[Vector2] = polygon.duplicate()
	clipped = _clip_polygon_axis(clipped, 0, float(bounds[0]), true)
	clipped = _clip_polygon_axis(clipped, 0, float(bounds[2]), false)
	clipped = _clip_polygon_axis(clipped, 1, float(bounds[1]), true)
	clipped = _clip_polygon_axis(clipped, 1, float(bounds[3]), false)
	return clipped


static func _clip_polygon_axis(
	polygon: Array[Vector2], axis: int, limit: float, keep_greater: bool
) -> Array[Vector2]:
	var output: Array[Vector2] = []
	if polygon.size() < 3:
		return output
	for index in range(polygon.size()):
		var current: Vector2 = polygon[index]
		var previous: Vector2 = polygon[(index - 1 + polygon.size()) % polygon.size()]
		var previous_value: float = previous.x if axis == 0 else previous.y
		var current_value: float = current.x if axis == 0 else current.y
		var previous_inside: bool = previous_value >= limit - 0.000000001 if keep_greater else previous_value <= limit + 0.000000001
		var current_inside: bool = current_value >= limit - 0.000000001 if keep_greater else current_value <= limit + 0.000000001
		if previous_inside and current_inside:
			output.append(current)
		elif previous_inside and not current_inside:
			output.append(_polygon_boundary_intersection(previous, current, axis, limit))
		elif not previous_inside and current_inside:
			output.append(_polygon_boundary_intersection(previous, current, axis, limit))
			output.append(current)
	return output


static func _polygon_boundary_intersection(start: Vector2, finish: Vector2, axis: int, limit: float) -> Vector2:
	var start_value: float = start.x if axis == 0 else start.y
	var finish_value: float = finish.x if axis == 0 else finish.y
	var denominator: float = finish_value - start_value
	if absf(denominator) <= 0.000000001:
		return start
	var t: float = (limit - start_value) / denominator
	return start.lerp(finish, clampf(t, 0.0, 1.0))


static func _deduplicate_polygon_points(points: Array[Vector2]) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for point in points:
		if result.is_empty() or result[result.size() - 1].distance_to(point) > 0.000000001:
			result.append(point)
	if result.size() > 1 and result[0].distance_to(result[result.size() - 1]) <= 0.000000001:
		result.pop_back()
	return result


static func _polygon_area(points: Array[Vector2]) -> float:
	var signed_area: float = 0.0
	for index in range(points.size()):
		var current: Vector2 = points[index]
		var next: Vector2 = points[(index + 1) % points.size()]
		signed_area += current.x * next.y - next.x * current.y
	return absf(signed_area) * 0.5


static func _clip_segment_to_bounds(start: Array, finish: Array, bounds: Array) -> Variant:
	var x0: float = float(start[0])
	var z0: float = float(start[1])
	var dx: float = float(finish[0]) - x0
	var dz: float = float(finish[1]) - z0
	var t_min: float = 0.0
	var t_max: float = 1.0
	var p_values: Array[float] = [-dx, dx, -dz, dz]
	var q_values: Array[float] = [x0 - float(bounds[0]), float(bounds[2]) - x0, z0 - float(bounds[1]), float(bounds[3]) - z0]
	for index in range(4):
		var p_value: float = p_values[index]
		var q_value: float = q_values[index]
		if absf(p_value) <= 0.000000001:
			if q_value < -0.000000001:
				return null
			continue
		var ratio: float = q_value / p_value
		if p_value < 0.0:
			if ratio > t_max:
				return null
			t_min = maxf(t_min, ratio)
		else:
			if ratio < t_min:
				return null
			t_max = minf(t_max, ratio)
		if t_min > t_max:
			return null
	return {
		"start": [x0 + dx * t_min, z0 + dz * t_min],
		"end": [x0 + dx * t_max, z0 + dz * t_max]
	}


static func validate_chunk_descriptor(descriptor: Dictionary) -> Dictionary:
	var base: Dictionary = descriptor.duplicate(true)
	var digest: String = str(base.get("descriptor_hash", ""))
	base.erase("descriptor_hash")
	var canonical_base: String = _canonical_json(base)
	if digest.is_empty() or canonical_base.is_empty() or _sha256_hex(canonical_base.to_utf8_buffer()) != digest:
		return _failure("CHUNK_DESCRIPTOR_HASH_MISMATCH")
	if not _valid_key(descriptor.get("chunk_key", {})):
		return _failure("INVALID_CHUNK_KEY")
	for field in ["generator_version", "content_catalog_version", "macro_model_hash"]:
		if str(descriptor.get(field, "")).is_empty():
			return _failure("MISSING_CHUNK_PROVENANCE", [field])
	if not is_finite(float(descriptor.get("chunk_width", 0.0))) or not is_finite(float(descriptor.get("chunk_depth", 0.0))) or float(descriptor["chunk_width"]) <= 0.0 or float(descriptor["chunk_depth"]) <= 0.0:
		return _failure("INVALID_CHUNK_DIMENSIONS")
	var bounds_result: Dictionary = chunk_bounds(descriptor["chunk_key"], float(descriptor["chunk_width"]), float(descriptor["chunk_depth"]))
	if not bounds_result.get("ok", false):
		return bounds_result
	var bounds: Array = bounds_result["bounds"]
	var landmark_ids: Array = []
	for landmark in descriptor.get("landmark_descriptors", []):
		var landmark_id: String = str(landmark.get("landmark_id", ""))
		var position: Array = landmark.get("position", [])
		landmark_ids.append(landmark_id)
		if landmark_id.is_empty() or str(landmark.get("district_id", "")).is_empty() or str(landmark.get("archetype_id", "")).is_empty() or position.size() != 2:
			return _failure("INVALID_CHUNK_LANDMARK", [landmark_id])
		for coordinate in position:
			if (typeof(coordinate) != TYPE_INT and typeof(coordinate) != TYPE_FLOAT) or not is_finite(float(coordinate)):
				return _failure("INVALID_CHUNK_LANDMARK", [landmark_id])
		if not (float(bounds[0]) <= float(position[0]) and float(position[0]) < float(bounds[2]) and float(bounds[1]) <= float(position[1]) and float(position[1]) < float(bounds[3])):
			return _failure("CHUNK_LANDMARK_OUT_OF_BOUNDS", [landmark_id])
	if landmark_ids != _sorted_unique_strings(landmark_ids):
		return _failure("NONCANONICAL_CHUNK_LANDMARK_ORDER")
	var feature_ids: Array = []
	for feature in descriptor.get("feature_descriptors", []):
		var feature_id: String = str(feature.get("feature_id", ""))
		feature_ids.append(feature_id)
		var source_road_id: String = str(feature.get("source_road_id", ""))
		var segment_index: int = int(feature.get("source_segment_index", -1))
		var piece_index: int = int(feature.get("piece_index", -1))
		var expected_id: String = _stable_id("chunk_road_piece", [source_road_id, str(segment_index), str(piece_index), str(descriptor["chunk_key"]["x"]), str(descriptor["chunk_key"]["z"])])
		var geometry: Array = feature.get("geometry", [])
		if feature_id != expected_id or source_road_id.is_empty() or str(feature.get("road_class", "")).is_empty() or geometry.size() != 2 or geometry[0] == geometry[1]:
			return _failure("INVALID_CHUNK_FEATURE", [feature_id])
		for point in geometry:
			if not (point is Array) or point.size() != 2:
				return _failure("INVALID_CHUNK_FEATURE_GEOMETRY", [feature_id])
			for coordinate in point:
				if (typeof(coordinate) != TYPE_INT and typeof(coordinate) != TYPE_FLOAT) or not is_finite(float(coordinate)):
					return _failure("INVALID_CHUNK_FEATURE_GEOMETRY", [feature_id])
			if not (float(bounds[0]) <= float(point[0]) and float(point[0]) <= float(bounds[2]) and float(bounds[1]) <= float(point[1]) and float(point[1]) <= float(bounds[3])):
				return _failure("CHUNK_FEATURE_OUT_OF_BOUNDS", [feature_id])
	if feature_ids != _sorted_unique_strings(feature_ids):
		return _failure("NONCANONICAL_CHUNK_FEATURE_ORDER")
	var connector_ids: Array = []
	for seam in descriptor.get("seam_connectors", []):
		connector_ids.append(str(seam.get("connector_id", "")))
		var seam_id: String = str(seam.get("connector_id", ""))
		var seam_position: Array = seam.get("position", [])
		if seam_id.is_empty() or str(seam.get("source_road_id", "")).is_empty() or seam_position.size() != 2:
			return _failure("INVALID_SEAM_CONNECTOR", [seam_id])
		for coordinate in seam_position:
			if (typeof(coordinate) != TYPE_INT and typeof(coordinate) != TYPE_FLOAT) or not is_finite(float(coordinate)):
				return _failure("INVALID_SEAM_CONNECTOR", [seam_id])
		var seam_x: float = float(seam_position[0])
		var seam_z: float = float(seam_position[1])
		var on_chunk_boundary: bool = absf(seam_x - float(bounds[0])) <= 0.000000001 or absf(seam_x - float(bounds[2])) <= 0.000000001 or absf(seam_z - float(bounds[1])) <= 0.000000001 or absf(seam_z - float(bounds[3])) <= 0.000000001
		if not on_chunk_boundary or seam_x < float(bounds[0]) or seam_x > float(bounds[2]) or seam_z < float(bounds[1]) or seam_z > float(bounds[3]):
			return _failure("SEAM_CONNECTOR_OUT_OF_BOUNDS", [seam_id])
	if connector_ids != _sorted_unique_strings(connector_ids):
		return _failure("NONCANONICAL_SEAM_ORDER")
	return {"ok": true, "error": "", "refs": []}


static func empty_chunk_delta(key: Dictionary) -> Dictionary:
	if not _valid_key(key):
		return _failure("INVALID_CHUNK_KEY")
	return seal_chunk_delta({
		"chunk_key": key.duplicate(true),
		"delta_schema_version": DELTA_SCHEMA_VERSION,
		"revision": 0,
		"mutations": [],
		"entity_records": [],
		"tombstones": [],
		"last_simulation_time_usec": 0
	})


static func seal_chunk_delta(delta: Dictionary) -> Dictionary:
	var candidate: Dictionary = delta.duplicate(true)
	candidate.erase("integrity_hash")
	candidate["mutations"] = candidate.get("mutations", [])
	candidate["entity_records"] = candidate.get("entity_records", [])
	candidate["tombstones"] = candidate.get("tombstones", [])
	if not (candidate["mutations"] is Array) or not (candidate["entity_records"] is Array) or not (candidate["tombstones"] is Array):
		return _failure("INVALID_CHUNK_DELTA_COLLECTIONS")
	candidate["mutations"].sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("mutation_id", "")) < str(b.get("mutation_id", ""))
	)
	candidate["entity_records"].sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("entity_id", "")) < str(b.get("entity_id", ""))
	)
	candidate["tombstones"] = _sorted_unique_strings(candidate.get("tombstones", []))
	var canonical_candidate: String = _canonical_json(candidate)
	if canonical_candidate.is_empty():
		return _failure("NONCANONICAL_CHUNK_DELTA")
	candidate["integrity_hash"] = _sha256_hex(canonical_candidate.to_utf8_buffer())
	var validation: Dictionary = validate_chunk_delta(candidate)
	return candidate if validation.get("ok", false) else validation


static func validate_chunk_delta(delta: Dictionary) -> Dictionary:
	var base: Dictionary = delta.duplicate(true)
	var digest: String = str(base.get("integrity_hash", ""))
	base.erase("integrity_hash")
	var canonical_base: String = _canonical_json(base)
	if digest.is_empty() or canonical_base.is_empty() or _sha256_hex(canonical_base.to_utf8_buffer()) != digest:
		return _failure("CHUNK_DELTA_INTEGRITY_MISMATCH")
	if not _valid_key(delta.get("chunk_key", {})):
		return _failure("INVALID_CHUNK_KEY")
	if typeof(delta.get("delta_schema_version", null)) != TYPE_INT or int(delta["delta_schema_version"]) != DELTA_SCHEMA_VERSION:
		return _failure("UNSUPPORTED_CHUNK_DELTA_SCHEMA")
	if typeof(delta.get("revision", null)) != TYPE_INT or int(delta["revision"]) < 0:
		return _failure("INVALID_CHUNK_DELTA_REVISION")
	if typeof(delta.get("last_simulation_time_usec", null)) != TYPE_INT or int(delta["last_simulation_time_usec"]) < 0:
		return _failure("INVALID_CHUNK_DELTA_TIME")
	if not (delta.get("mutations", null) is Array) or not (delta.get("entity_records", null) is Array) or not (delta.get("tombstones", null) is Array):
		return _failure("INVALID_CHUNK_DELTA_COLLECTIONS")
	var mutation_ids: Array = []
	for mutation in delta.get("mutations", []):
		var mutation_id: String = str(mutation.get("mutation_id", ""))
		mutation_ids.append(mutation_id)
		if mutation_id.is_empty() or str(mutation.get("mutation_type_id", "")).is_empty() or typeof(mutation.get("state_schema_version", null)) != TYPE_INT or int(mutation["state_schema_version"]) < 1 or not (mutation.get("payload", null) is Dictionary):
			return _failure("INVALID_CHUNK_MUTATION", [mutation_id])
		if _canonical_json(mutation["payload"]).is_empty():
			return _failure("INVALID_CHUNK_MUTATION_PAYLOAD", [mutation_id])
	if mutation_ids != _sorted_unique_strings(mutation_ids):
		return _failure("DUPLICATE_OR_NONCANONICAL_MUTATION_ID")
	var entity_ids: Array = []
	for record in delta.get("entity_records", []):
		var entity_id: String = str(record.get("entity_id", ""))
		entity_ids.append(entity_id)
		if entity_id.is_empty() or str(record.get("entity_type_id", "")).is_empty() or typeof(record.get("entity_schema_version", null)) != TYPE_INT or int(record["entity_schema_version"]) < 1 or typeof(record.get("state_revision", null)) != TYPE_INT or int(record["state_revision"]) < 0:
			return _failure("INVALID_CHUNK_ENTITY_RECORD", [entity_id])
	if entity_ids != _sorted_unique_strings(entity_ids):
		return _failure("DUPLICATE_OR_NONCANONICAL_CHUNK_ENTITY_ID")
	var tombstones: Array = delta.get("tombstones", [])
	for tombstone in tombstones:
		if typeof(tombstone) != TYPE_STRING or str(tombstone).is_empty():
			return _failure("INVALID_CHUNK_TOMBSTONES")
	if tombstones != _sorted_unique_strings(tombstones):
		return _failure("INVALID_CHUNK_TOMBSTONES")
	return {"ok": true, "error": "", "refs": []}


static func commit_chunk_delta(current: Dictionary, candidate: Dictionary, expected_revision: int) -> Dictionary:
	var current_validation: Dictionary = validate_chunk_delta(current)
	var candidate_validation: Dictionary = validate_chunk_delta(candidate)
	if not current_validation.get("ok", false) or not candidate_validation.get("ok", false):
		return _failure("INVALID_CHUNK_DELTA")
	if current["chunk_key"] != candidate["chunk_key"]:
		return _failure("CHUNK_DELTA_KEY_MISMATCH")
	if int(current["revision"]) != expected_revision or int(candidate["revision"]) != expected_revision + 1:
		return _failure("CHUNK_DELTA_REVISION_CONFLICT")
	if int(candidate["last_simulation_time_usec"]) < int(current["last_simulation_time_usec"]):
		return _failure("CHUNK_DELTA_TIME_REGRESSION")
	return candidate.duplicate(true)


static func apply_chunk_delta(descriptor: Dictionary, delta: Dictionary) -> Dictionary:
	if not validate_chunk_descriptor(descriptor).get("ok", false) or not validate_chunk_delta(delta).get("ok", false):
		return _failure("INVALID_CHUNK_DESCRIPTOR_OR_DELTA")
	if descriptor["chunk_key"] != delta["chunk_key"]:
		return _failure("CHUNK_DELTA_KEY_MISMATCH")
	var mutations: Dictionary = {}
	for item in delta["mutations"]:
		mutations[str(item["mutation_id"])] = item.duplicate(true)
	var entities: Dictionary = {}
	for item in delta["entity_records"]:
		entities[str(item["entity_id"])] = item.duplicate(true)
	return {
		"descriptor_hash": descriptor["descriptor_hash"],
		"generated_features": descriptor["feature_descriptors"].duplicate(true),
		"mutations_by_id": mutations,
		"chunk_entities_by_id": entities,
		"tombstones": delta["tombstones"].duplicate(),
		"revision": delta["revision"],
		"last_simulation_time_usec": delta["last_simulation_time_usec"]
	}


static func validate_entity_registry(records: Dictionary, world_id: String) -> Dictionary:
	if world_id.is_empty():
		return _failure("INVALID_WORLD_ID")
	for entity_id in records:
		var record: Dictionary = records[entity_id]
		if str(record.get("entity_id", "")) != str(entity_id) or str(record.get("world_id", "")) != world_id:
			return _failure("ENTITY_REGISTRY_IDENTITY_MISMATCH", [str(entity_id)])
		if str(record.get("entity_type_id", "")).is_empty() or typeof(record.get("entity_schema_version", null)) != TYPE_INT or int(record["entity_schema_version"]) < 1 or typeof(record.get("state_revision", null)) != TYPE_INT or int(record["state_revision"]) < 0:
			return _failure("INVALID_ENTITY_RECORD", [str(entity_id)])
		var position: Array = record.get("position", [])
		if position.size() != 3:
			return _failure("INVALID_ENTITY_POSITION", [str(entity_id)])
		for coordinate in position:
			if (typeof(coordinate) != TYPE_INT and typeof(coordinate) != TYPE_FLOAT) or not is_finite(float(coordinate)):
				return _failure("INVALID_ENTITY_POSITION", [str(entity_id)])
	return {"ok": true, "error": "", "refs": []}


static func build_entity_spatial_index(records: Dictionary, world_id: String, width: float, depth: float) -> Dictionary:
	var registry_validation: Dictionary = validate_entity_registry(records, world_id)
	if not registry_validation.get("ok", false):
		return registry_validation
	var index: Dictionary = {}
	for entity_id in records:
		var record: Dictionary = records[entity_id]
		var position: Array = record.get("position", [])
		var key_result: Dictionary = chunk_key_for_position(float(position[0]), float(position[2]), width, depth)
		if not key_result.get("ok", false):
			return key_result
		var key: Dictionary = key_result["key"]
		var index_key: String = "%d,%d" % [int(key["x"]), int(key["z"])]
		if not index.has(index_key):
			index[index_key] = []
		index[index_key].append({"entity_id": str(entity_id), "state_revision": int(record["state_revision"])})
	for index_key in index:
		index[index_key].sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return str(a["entity_id"]) < str(b["entity_id"])
		)
	return index


static func prepare_entity_move(records: Dictionary, world_id: String, entity_id: String, expected_revision: int, new_position: Array, width: float, depth: float) -> Dictionary:
	var current_index: Dictionary = build_entity_spatial_index(records, world_id, width, depth)
	if current_index.has("ok") and not current_index["ok"]:
		return current_index
	if not records.has(entity_id):
		return _failure("ENTITY_NOT_FOUND", [entity_id])
	if int(records[entity_id].get("state_revision", -1)) != expected_revision:
		return _failure("ENTITY_REVISION_CONFLICT", [entity_id])
	if new_position.size() != 3:
		return _failure("INVALID_ENTITY_POSITION", [entity_id])
	for coordinate in new_position:
		if (typeof(coordinate) != TYPE_INT and typeof(coordinate) != TYPE_FLOAT) or not is_finite(float(coordinate)):
			return _failure("INVALID_ENTITY_POSITION", [entity_id])
	var candidate: Dictionary = records.duplicate(true)
	candidate[entity_id]["position"] = new_position.duplicate()
	candidate[entity_id]["state_revision"] = expected_revision + 1
	var owner_result: Dictionary = chunk_key_for_position(float(new_position[0]), float(new_position[2]), width, depth)
	if not owner_result.get("ok", false):
		return owner_result
	candidate[entity_id]["owner_chunk"] = owner_result["key"]
	var new_index: Dictionary = build_entity_spatial_index(candidate, world_id, width, depth)
	if new_index.has("ok") and not new_index["ok"]:
		return new_index
	return {"ok": true, "records": candidate, "spatial_index": new_index}


static func _split_segment(start: Array, finish: Array, width: float, depth: float) -> Array:
	var ax: float = float(start[0])
	var az: float = float(start[1])
	var bx: float = float(finish[0])
	var bz: float = float(finish[1])
	var dx: float = bx - ax
	var dz: float = bz - az
	if dx == 0.0 and dz == 0.0:
		return []
	var cuts: Array[float] = [0.0, 1.0]
	if dx != 0.0:
		var low_x: float = minf(ax, bx)
		var high_x: float = maxf(ax, bx)
		for grid_x in range(floori(low_x / width) + 1, floori(high_x / width) + 1):
			var t_x: float = (float(grid_x) * width - ax) / dx
			if t_x > 0.0 and t_x < 1.0:
				cuts.append(t_x)
	if dz != 0.0:
		var low_z: float = minf(az, bz)
		var high_z: float = maxf(az, bz)
		for grid_z in range(floori(low_z / depth) + 1, floori(high_z / depth) + 1):
			var t_z: float = (float(grid_z) * depth - az) / dz
			if t_z > 0.0 and t_z < 1.0:
				cuts.append(t_z)
	cuts.sort()
	var pieces: Array = []
	for index in range(cuts.size() - 1):
		var t0: float = cuts[index]
		var t1: float = cuts[index + 1]
		if t1 <= t0:
			continue
		var middle: float = (t0 + t1) * 0.5
		var owner: Dictionary = chunk_key_for_position(ax + dx * middle, az + dz * middle, width, depth)
		if not owner.get("ok", false):
			continue
		pieces.append({
			"chunk": [int(owner["key"]["x"]), int(owner["key"]["z"])],
			"t0": t0,
			"t1": t1,
			"start": [ax + dx * t0, az + dz * t0],
			"end": [ax + dx * t1, az + dz * t1]
		})
	return pieces


static func _add_seam_connectors(target: Dictionary, road_id: String, point: Array, width: float, depth: float) -> void:
	var x: float = float(point[0])
	var z: float = float(point[1])
	var grid_x: int = roundi(x / width)
	var grid_z: int = roundi(z / depth)
	if absf(x - float(grid_x) * width) <= 0.000000001:
		var id_x: String = "%s:seam:x:%d:%0.9f" % [road_id, grid_x, z]
		target[id_x] = {"connector_id": id_x, "source_road_id": road_id, "position": [x, z]}
	if absf(z - float(grid_z) * depth) <= 0.000000001:
		var id_z: String = "%s:seam:z:%d:%0.9f" % [road_id, grid_z, x]
		target[id_z] = {"connector_id": id_z, "source_road_id": road_id, "position": [x, z]}


static func _valid_key(key: Dictionary) -> bool:
	return key.size() == 2 and typeof(key.get("x", null)) == TYPE_INT and typeof(key.get("z", null)) == TYPE_INT


static func _stable_id(namespace_key: String, parts: Array) -> String:
	var values: Array = [namespace_key]
	values.append_array(parts)
	return namespace_key + "_" + _sha256_hex(_canonical_json(values).to_utf8_buffer()).substr(0, 20)


static func _dictionary_values_sorted(source: Dictionary) -> Array:
	var keys: Array = source.keys()
	keys.sort()
	var values: Array = []
	for key in keys:
		values.append(source[key])
	return values


static func _sorted_unique_strings(values: Array) -> Array:
	var sorted_values: Array = values.duplicate()
	sorted_values.sort()
	var result: Array = []
	for value in sorted_values:
		if result.is_empty() or result[-1] != value:
			result.append(value)
	return result


static func _canonical_json(value: Variant) -> String:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return JSON.stringify(value)
		TYPE_FLOAT:
			return JSON.stringify(value) if is_finite(float(value)) else ""
		TYPE_ARRAY:
			var parts: PackedStringArray = PackedStringArray()
			for item in value:
				var encoded: String = _canonical_json(item)
				if encoded.is_empty():
					return ""
				parts.append(encoded)
			return "[" + ",".join(parts) + "]"
		TYPE_DICTIONARY:
			var keys: Array = value.keys()
			for key in keys:
				if typeof(key) != TYPE_STRING:
					return ""
			keys.sort()
			var members: PackedStringArray = PackedStringArray()
			for key in keys:
				var encoded: String = _canonical_json(value[key])
				if encoded.is_empty():
					return ""
				members.append(JSON.stringify(str(key)) + ":" + encoded)
			return "{" + ",".join(members) + "}"
		_:
			return ""


static func _sha256_hex(bytes: PackedByteArray) -> String:
	var hasher := HashingContext.new()
	if hasher.start(HashingContext.HASH_SHA256) != OK or hasher.update(bytes) != OK:
		return ""
	var digest: PackedByteArray = hasher.finish()
	return digest.hex_encode() if digest.size() == 32 else ""


static func _failure(code: String, refs: Array = []) -> Dictionary:
	return {"ok": false, "error": code, "refs": refs}
