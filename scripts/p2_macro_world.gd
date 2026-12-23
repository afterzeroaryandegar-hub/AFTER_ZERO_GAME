class_name P2MacroWorld
extends RefCounted
## Pure-data macro graph reference. Fixture coordinates are abstract units, not production scale.

const MACRO_SCHEMA_VERSION: int = 1
const COORDINATE_FRAME_ID: String = "world_xz_origin_v1"
const GENERATION_ALGORITHM_VERSION: int = 1


static func sample_fixture_catalog() -> Dictionary:
	var anchors: Array[Dictionary] = [
		{"anchor_id": "anchor_residential_west", "district_id": "district_residential", "family": "residential", "x": -8, "z": 0, "side": "west", "required_road_access": true},
		{"anchor_id": "anchor_commercial_east", "district_id": "district_commercial", "family": "commercial", "x": 8, "z": 0, "side": "east", "required_road_access": true},
		{"anchor_id": "anchor_industrial_north", "district_id": "district_industrial", "family": "industrial", "x": 0, "z": 8, "side": "north", "required_road_access": true},
		{"anchor_id": "anchor_expansion_south", "district_id": "expansion_south", "family": "expansion", "x": 0, "z": -8, "side": "south", "required_road_access": false}
	]
	var constraints: Array[Dictionary] = [
		{"constraint_id": "route_residential_commercial", "start_anchor_id": "anchor_residential_west", "end_anchor_id": "anchor_commercial_east", "hard": true, "allowed": true, "priority": 0},
		{"constraint_id": "route_residential_industrial", "start_anchor_id": "anchor_residential_west", "end_anchor_id": "anchor_industrial_north", "hard": true, "allowed": true, "priority": 0}
	]
	return {"anchors": anchors, "constraints": constraints, "catalog_version": "macro_catalog_fixture_v1"}


static func generate_fixture_world(world_id: String, seed_hex: String) -> Dictionary:
	var catalog: Dictionary = sample_fixture_catalog()
	return generate(world_id, seed_hex, "macro_ref_v1", "catalog_v1", str(catalog["catalog_version"]), catalog["anchors"], catalog["constraints"])


static func generate(
	world_id: String,
	seed_hex: String,
	generator_version: String,
	content_catalog_version: String,
	authored_catalog_version: String,
	authored_anchors: Array,
	authored_constraints: Array,
	expected_catalog_hash: String = ""
) -> Dictionary:
	if world_id.is_empty() or generator_version.is_empty() or content_catalog_version.is_empty() or authored_catalog_version.is_empty():
		return _failure("INVALID_WORLD_PROVENANCE")
	if P2SeedRng.parse_seed(seed_hex).size() != 16:
		return _failure("INVALID_WORLD_SEED")
	var anchors: Array = authored_anchors.duplicate(true)
	var constraints: Array = authored_constraints.duplicate(true)
	anchors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("anchor_id", "")) < str(b.get("anchor_id", ""))
	)
	constraints.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("constraint_id", "")) < str(b.get("constraint_id", ""))
	)
	var catalog_payload := {"anchors": anchors, "constraints": constraints}
	var catalog_hash: String = _sha256_hex(_canonical_json(catalog_payload).to_utf8_buffer())
	if catalog_hash.is_empty() or (not expected_catalog_hash.is_empty() and expected_catalog_hash != catalog_hash):
		return _failure("AUTHORED_CATALOG_HASH_MISMATCH")
	var district_stream: Dictionary = P2SeedRng.derive_stream(seed_hex, generator_version, content_catalog_version, "district_macro", "region_root")
	if district_stream.is_empty():
		return _failure("RNG_STREAM_INVALID")
	var stream: Dictionary = P2SeedRng.derive_stream(seed_hex, generator_version, content_catalog_version, "road_topology", "region_root")
	if stream.is_empty():
		return _failure("RNG_STREAM_INVALID")
	var tie: int = P2SeedRng.next_u32(stream)
	if tie < 0:
		return _failure("RNG_STREAM_INVALID")

	var by_id: Dictionary = {}
	var district_ids: Dictionary = {}
	var required: Array = []
	var expansion: Dictionary = {}
	var family_sides := {"residential": "west", "commercial": "east", "industrial": "north"}
	for anchor in anchors:
		if not (anchor is Dictionary):
			return _failure("INVALID_ANCHOR_RECORD")
		var anchor_id: String = str(anchor.get("anchor_id", ""))
		var district_id: String = str(anchor.get("district_id", ""))
		var family: String = str(anchor.get("family", ""))
		if anchor_id.is_empty() or district_id.is_empty() or family.is_empty() or by_id.has(anchor_id):
			return _failure("DUPLICATE_OR_INVALID_ANCHOR")
		if typeof(anchor.get("x", null)) != TYPE_INT or typeof(anchor.get("z", null)) != TYPE_INT:
			return _failure("INVALID_ANCHOR_COORDINATE")
		by_id[anchor_id] = anchor
		if family == "expansion":
			if str(anchor.get("side", "")) == "south":
				if not expansion.is_empty():
					return _failure("DUPLICATE_SOUTH_EXPANSION_ANCHOR")
				expansion = anchor
		else:
			if district_ids.has(district_id):
				return _failure("DUPLICATE_DISTRICT_ID")
			district_ids[district_id] = true
			if family_sides.has(family):
				if str(anchor.get("side", "")) != str(family_sides[family]):
					return _failure("REQUIRED_DISTRICT_SIDE_MISMATCH")
				required.append(anchor)
	for family in family_sides.keys():
		var matches: int = 0
		for anchor in required:
			if str(anchor["family"]) == str(family):
				matches += 1
		if matches != 1:
			return _failure("REQUIRED_DISTRICT_ANCHOR_MISSING", [str(family)])
	if expansion.is_empty():
		return _failure("SOUTHERN_EXPANSION_ANCHOR_MISSING")
	required.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["anchor_id"]) < str(b["anchor_id"])
	)

	var blocked_pairs: Dictionary = {}
	for constraint in constraints:
		if not (constraint is Dictionary):
			return _failure("INVALID_CONSTRAINT_RECORD")
		var constraint_id: String = str(constraint.get("constraint_id", ""))
		var start_id: String = str(constraint.get("start_anchor_id", ""))
		var end_id: String = str(constraint.get("end_anchor_id", ""))
		if constraint_id.is_empty() or not by_id.has(start_id) or not by_id.has(end_id) or start_id == end_id:
			return _failure("CONSTRAINT_ANCHOR_UNKNOWN", [constraint_id])
		if bool(constraint.get("hard", true)) and not bool(constraint.get("allowed", true)):
			return _failure("HARD_ROUTE_CONSTRAINT_CONFLICT", [constraint_id])
		if not bool(constraint.get("hard", true)) and not bool(constraint.get("allowed", true)):
			blocked_pairs[_pair_key(start_id, end_id)] = true

	var nodes: Dictionary = {}
	var adjacency: Dictionary = {}
	for anchor in anchors:
		var anchor_id: String = str(anchor["anchor_id"])
		nodes[anchor_id] = {"node_id": anchor_id, "x": int(anchor["x"]), "z": int(anchor["z"]), "role": "expansion_anchor" if str(anchor["family"]) == "expansion" else "district_anchor", "connected_edge_ids": []}
		adjacency[anchor_id] = []
	var edges: Dictionary = {}
	for i in range(required.size()):
		for j in range(i + 1, required.size()):
			var left: Dictionary = required[i]
			var right: Dictionary = required[j]
			var key: String = _pair_key(str(left["anchor_id"]), str(right["anchor_id"]))
			if blocked_pairs.has(key):
				continue
			if not _add_edge(left, right, "arterial", tie, edges, adjacency):
				return _failure("ROAD_EDGE_CREATION_FAILED")
	for constraint in constraints:
		if bool(constraint.get("allowed", true)):
			var left: Dictionary = by_id[str(constraint["start_anchor_id"])]
			var right: Dictionary = by_id[str(constraint["end_anchor_id"])]
			if not _add_edge(left, right, "arterial", tie, edges, adjacency):
				return _failure("ROAD_EDGE_CREATION_FAILED", [str(constraint["constraint_id"])])
	var nearest: Dictionary = required[0]
	var nearest_distance: int = 0x7FFFFFFF
	for anchor in required:
		var distance: int = absi(int(anchor["x"]) - int(expansion["x"])) + absi(int(anchor["z"]) - int(expansion["z"]))
		if distance < nearest_distance or (distance == nearest_distance and str(anchor["anchor_id"]) < str(nearest["anchor_id"])):
			nearest = anchor
			nearest_distance = distance
	if not _add_edge(nearest, expansion, "expansion_connector", tie, edges, adjacency):
		return _failure("EXPANSION_EDGE_CREATION_FAILED")

	for constraint in constraints:
		if bool(constraint.get("allowed", true)):
			var edge_id: String = _stable_id("road", [min(str(constraint["start_anchor_id"]), str(constraint["end_anchor_id"])), max(str(constraint["start_anchor_id"]), str(constraint["end_anchor_id"]))])
			if edges.has(edge_id):
				edges[edge_id]["constraint_ids"].append(str(constraint["constraint_id"]))
	for edge_id in edges:
		edges[edge_id]["constraint_ids"].sort()
	for node_id in adjacency:
		adjacency[node_id].sort()
		nodes[node_id]["connected_edge_ids"] = adjacency[node_id].duplicate()

	var resolved_constraints: Array = []
	for constraint in constraints:
		var start_id: String = str(constraint["start_anchor_id"])
		var end_id: String = str(constraint["end_anchor_id"])
		var resolved: Array = []
		var resolution: String = ""
		if bool(constraint.get("allowed", true)):
			resolved = [_stable_id("road", [min(start_id, end_id), max(start_id, end_id)])]
			resolution = "required_route" if bool(constraint.get("hard", true)) else "selected_soft_corridor"
		else:
			resolved = _shortest_edge_path(start_id, end_id, adjacency, edges)
			if resolved.size() < 2:
				return _failure("SOFT_ROUTE_UNRESOLVED", [str(constraint["constraint_id"])])
			resolution = "alternate_path"
		var record: Dictionary = constraint.duplicate(true)
		record["resolution"] = resolution
		record["resolved_edge_ids"] = resolved
		resolved_constraints.append(record)
	resolved_constraints.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["constraint_id"]) < str(b["constraint_id"])
	)

	for anchor in anchors:
		if bool(anchor.get("required_road_access", true)) and adjacency[str(anchor["anchor_id"])].is_empty():
			return _failure("DISTRICT_ROAD_ACCESS_MISSING", [str(anchor["anchor_id"])])
	var districts: Array = []
	for anchor in required:
		districts.append({"district_id": str(anchor["district_id"]), "family": str(anchor["family"]), "anchor_id": str(anchor["anchor_id"]), "x": int(anchor["x"]), "z": int(anchor["z"]), "conceptual_side": str(anchor["side"])})
	districts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["district_id"]) < str(b["district_id"])
	)
	var model := {
		"world_id": world_id,
		"world_seed": seed_hex,
		"generator_version": generator_version,
		"content_catalog_version": content_catalog_version,
		"macro_schema_version": MACRO_SCHEMA_VERSION,
		"authored_catalog_version": authored_catalog_version,
		"authored_catalog_hash": catalog_hash,
		"macro_revision": 1,
		"coordinate_frame_id": COORDINATE_FRAME_ID,
		"districts": districts,
		"landmark_anchors": [],
		"road_nodes": _dictionary_values_sorted(nodes),
		"road_edges": _dictionary_values_sorted(edges),
		"expansion_anchors": [{"anchor_id": str(expansion["anchor_id"]), "x": int(expansion["x"]), "z": int(expansion["z"]), "continuation": true}],
		"protected_constraints": resolved_constraints,
		"generation_provenance": {"generator": generator_version, "catalog_version": authored_catalog_version, "catalog_hash": catalog_hash, "streams": ["district_macro", "road_topology"], "algorithm_version": GENERATION_ALGORITHM_VERSION}
	}
	model["canonical_model_hash"] = _sha256_hex(_canonical_json(model).to_utf8_buffer())
	var validation: Dictionary = validate_model(model)
	return model if bool(validation.get("ok", false)) else _failure(str(validation.get("error", "MACRO_VALIDATION_FAILED")), validation.get("refs", []))


static func validate_model(model: Dictionary) -> Dictionary:
	var digest: String = str(model.get("canonical_model_hash", ""))
	var base: Dictionary = model.duplicate(true)
	base.erase("canonical_model_hash")
	if digest.is_empty() or _sha256_hex(_canonical_json(base).to_utf8_buffer()) != digest:
		return _failure("MACRO_HASH_MISMATCH")
	if str(model.get("coordinate_frame_id", "")) != COORDINATE_FRAME_ID or int(model.get("macro_schema_version", -1)) != MACRO_SCHEMA_VERSION:
		return _failure("UNSUPPORTED_MACRO_VERSION")
	var nodes: Dictionary = {}
	var edges: Dictionary = {}
	for node in model.get("road_nodes", []):
		var node_id: String = str(node.get("node_id", ""))
		if node_id.is_empty() or nodes.has(node_id):
			return _failure("DUPLICATE_GRAPH_ID", [node_id])
		nodes[node_id] = node
	for edge in model.get("road_edges", []):
		var edge_id: String = str(edge.get("edge_id", ""))
		if edge_id.is_empty() or edges.has(edge_id):
			return _failure("DUPLICATE_GRAPH_ID", [edge_id])
		edges[edge_id] = edge
	var expected: Dictionary = {}
	for node_id in nodes:
		expected[node_id] = []
	for edge_id in edges:
		var edge: Dictionary = edges[edge_id]
		var start_id: String = str(edge.get("start_node_id", ""))
		var end_id: String = str(edge.get("end_node_id", ""))
		if not nodes.has(start_id) or not nodes.has(end_id) or start_id == end_id:
			return _failure("DANGLING_ROAD_ENDPOINT", [edge_id])
		if str(edge_id) != _stable_id("road", [min(start_id, end_id), max(start_id, end_id)]):
			return _failure("NONCANONICAL_ROAD_ID", [edge_id])
		var points: Array = edge.get("points", [])
		if points.size() < 2 or points[0] != [int(nodes[start_id]["x"]), int(nodes[start_id]["z"])] or points[-1] != [int(nodes[end_id]["x"]), int(nodes[end_id]["z"])]:
			return _failure("ROAD_GEOMETRY_ENDPOINT_MISMATCH", [edge_id])
		if edge.get("constraint_ids", []) != edge.get("constraint_ids", []).duplicate() or edge.get("constraint_ids", []) != _sorted_unique_strings(edge.get("constraint_ids", [])):
			return _failure("NONCANONICAL_EDGE_CONSTRAINTS", [edge_id])
		expected[start_id].append(edge_id)
		expected[end_id].append(edge_id)
	for node_id in nodes:
		expected[node_id].sort()
		if nodes[node_id].get("connected_edge_ids", []) != expected[node_id]:
			return _failure("ASYMMETRIC_ADJACENCY", [node_id])
	for district in model.get("districts", []):
		var anchor_id: String = str(district.get("anchor_id", ""))
		if not nodes.has(anchor_id) or int(nodes[anchor_id]["x"]) != int(district["x"]) or int(nodes[anchor_id]["z"]) != int(district["z"]):
			return _failure("DISTRICT_ANCHOR_MISMATCH", [str(district.get("district_id", ""))])
	for constraint in model.get("protected_constraints", []):
		var start_id: String = str(constraint.get("start_anchor_id", ""))
		var end_id: String = str(constraint.get("end_anchor_id", ""))
		var resolved: Array = constraint.get("resolved_edge_ids", [])
		if not nodes.has(start_id) or not nodes.has(end_id) or resolved.is_empty():
			return _failure("CONSTRAINT_UNRESOLVED", [str(constraint.get("constraint_id", ""))])
		for edge_id in resolved:
			if not edges.has(str(edge_id)):
				return _failure("CONSTRAINT_EDGE_REFERENCE_INVALID", [str(constraint.get("constraint_id", ""))])
		if bool(constraint.get("hard", true)) and str(constraint.get("resolution", "")) != "required_route":
			return _failure("HARD_CONSTRAINT_RESOLUTION_INVALID", [str(constraint.get("constraint_id", ""))])
		if not bool(constraint.get("hard", true)) and not bool(constraint.get("allowed", true)) and resolved.size() < 2:
			return _failure("SOFT_ALTERNATIVE_PATH_INVALID", [str(constraint.get("constraint_id", ""))])
	var expansion: Array = model.get("expansion_anchors", [])
	if expansion.size() != 1 or not nodes.has(str(expansion[0].get("anchor_id", ""))) or nodes[str(expansion[0]["anchor_id"])].get("connected_edge_ids", []).is_empty():
		return _failure("EXPANSION_ANCHOR_UNCONNECTED")
	return {"ok": true, "error": "", "refs": []}


static func serialize_snapshot(model: Dictionary) -> String:
	var validation: Dictionary = validate_model(model)
	if not bool(validation.get("ok", false)):
		return ""
	return _canonical_json({"macro_schema_version": MACRO_SCHEMA_VERSION, "model": model})


static func restore_snapshot(raw_text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary) or parsed.size() != 2 or int(parsed.get("macro_schema_version", -1)) != MACRO_SCHEMA_VERSION:
		return _failure("UNSUPPORTED_MACRO_SNAPSHOT")
	if _canonical_json(parsed) != raw_text:
		return _failure("NONCANONICAL_MACRO_SNAPSHOT")
	var model: Variant = parsed.get("model", null)
	if not (model is Dictionary):
		return _failure("INVALID_MACRO_MODEL_RECORD")
	var validation: Dictionary = validate_model(model)
	return model if bool(validation.get("ok", false)) else validation


static func _add_edge(left: Dictionary, right: Dictionary, road_class: String, tie: int, edges: Dictionary, adjacency: Dictionary) -> bool:
	var left_id: String = str(left["anchor_id"])
	var right_id: String = str(right["anchor_id"])
	var start_id: String = min(left_id, right_id)
	var end_id: String = max(left_id, right_id)
	var edge_id: String = _stable_id("road", [start_id, end_id])
	if edges.has(edge_id):
		return true
	var start: Dictionary = left if left_id == start_id else right
	var finish: Dictionary = right if left_id == start_id else left
	var sx: int = int(start["x"])
	var sz: int = int(start["z"])
	var ex: int = int(finish["x"])
	var ez: int = int(finish["z"])
	var points: Array = [[sx, sz]]
	if sx != ex and sz != ez:
		var variant: int = (tie ^ int(_sha256_hex((start_id + end_id).to_utf8_buffer()).substr(0, 8).hex_to_int())) & 1
		points.append([ex, sz] if variant == 0 else [sx, ez])
	points.append([ex, ez])
	edges[edge_id] = {"edge_id": edge_id, "start_node_id": start_id, "end_node_id": end_id, "road_class": road_class, "points": points, "constraint_ids": []}
	adjacency[start_id].append(edge_id)
	adjacency[end_id].append(edge_id)
	return true


static func _shortest_edge_path(start_id: String, end_id: String, adjacency: Dictionary, edges: Dictionary) -> Array:
	if not adjacency.has(start_id) or not adjacency.has(end_id):
		return []
	var queue: Array = [start_id]
	var previous: Dictionary = {start_id: {"parent": "", "edge_id": ""}}
	var cursor: int = 0
	while cursor < queue.size():
		var current: String = str(queue[cursor])
		cursor += 1
		if current == end_id:
			break
		for edge_id in adjacency[current]:
			var edge: Dictionary = edges[str(edge_id)]
			var other: String = str(edge["end_node_id"]) if str(edge["start_node_id"]) == current else str(edge["start_node_id"])
			if not previous.has(other):
				previous[other] = {"parent": current, "edge_id": str(edge_id)}
				queue.append(other)
	if not previous.has(end_id):
		return []
	var path: Array = []
	var node_id: String = end_id
	while node_id != start_id:
		var step: Dictionary = previous[node_id]
		path.push_front(str(step["edge_id"]))
		node_id = str(step["parent"])
	return path


static func _pair_key(left: String, right: String) -> String:
	return min(left, right) + "|" + max(left, right)


static func _stable_id(namespace: String, parts: Array) -> String:
	var values: Array = [namespace]
	values.append_array(parts)
	return namespace + "_" + _sha256_hex(_canonical_json(values).to_utf8_buffer()).substr(0, 20)


static func _dictionary_values_sorted(source: Dictionary) -> Array:
	var keys: Array = source.keys()
	keys.sort()
	var values: Array = []
	for key in keys:
		values.append(source[key])
	return values


static func _sorted_unique_strings(values: Array) -> Array:
	var result: Array = values.duplicate()
	result.sort()
	var unique: Array = []
	for value in result:
		if unique.is_empty() or unique[-1] != value:
			unique.append(value)
	return unique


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
