class_name P2MacroWorld
extends RefCounted
## Pure-data macro graph reference. Fixture coordinates are abstract units, not production scale.

const MACRO_SCHEMA_VERSION: int = 2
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
	expected_catalog_hash: String = "",
	authored_landmarks: Array = []
) -> Dictionary:
	if world_id.is_empty() or generator_version.is_empty() or content_catalog_version.is_empty() or authored_catalog_version.is_empty():
		return _failure("INVALID_WORLD_PROVENANCE")
	if P2SeedRng.parse_seed(seed_hex).size() != 16:
		return _failure("INVALID_WORLD_SEED")
	var anchors: Array = authored_anchors.duplicate(true)
	var constraints: Array = authored_constraints.duplicate(true)
	var landmarks: Array = authored_landmarks.duplicate(true)
	for anchor in anchors:
		if not (anchor is Dictionary):
			return _failure("INVALID_ANCHOR_RECORD")
	for constraint in constraints:
		if not (constraint is Dictionary):
			return _failure("INVALID_CONSTRAINT_RECORD")
	for landmark in landmarks:
		if not (landmark is Dictionary):
			return _failure("INVALID_LANDMARK_RECORD")
	anchors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("anchor_id", "")) < str(b.get("anchor_id", ""))
	)
	constraints.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("constraint_id", "")) < str(b.get("constraint_id", ""))
	)
	landmarks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("landmark_id", "")) < str(b.get("landmark_id", ""))
	)
	var catalog_payload := {"anchors": anchors, "constraints": constraints, "landmarks": landmarks}
	var catalog_hash: String = _sha256_hex(_canonical_json(catalog_payload).to_utf8_buffer())
	if catalog_hash.is_empty() or (not expected_catalog_hash.is_empty() and expected_catalog_hash != catalog_hash):
		return _failure("AUTHORED_CATALOG_HASH_MISMATCH")
	var district_stream: Dictionary = P2SeedRng.derive_stream(seed_hex, generator_version, content_catalog_version, "district_macro", "region_root")
	if district_stream.is_empty():
		return _failure("RNG_STREAM_INVALID")
	var stream: Dictionary = P2SeedRng.derive_stream(seed_hex, generator_version, content_catalog_version, "road_topology", "region_root")
	if stream.is_empty():
		return _failure("RNG_STREAM_INVALID")
	var topology_tie: int = P2SeedRng.next_u32(stream)
	var geometry_seed: int = P2SeedRng.next_u32(stream)
	if topology_tie < 0 or geometry_seed < 0:
		return _failure("RNG_STREAM_INVALID")

	var by_id: Dictionary = {}
	var district_ids: Dictionary = {}
	var required: Array = []
	var secondary: Array = []
	var expansion: Dictionary = {}
	var family_sides := {"residential": "west", "commercial": "east", "industrial": "north"}
	var supported_families: Array[String] = ["residential", "commercial", "industrial", "medical", "military", "outskirts"]
	for anchor in anchors:
		if not (anchor is Dictionary):
			return _failure("INVALID_ANCHOR_RECORD")
		var anchor_id: String = str(anchor.get("anchor_id", ""))
		var district_id: String = str(anchor.get("district_id", ""))
		var family: String = str(anchor.get("family", ""))
		if anchor_id.is_empty() or district_id.is_empty() or family.is_empty() or by_id.has(anchor_id):
			return _failure("DUPLICATE_OR_INVALID_ANCHOR")
		if not _is_integral_number(anchor.get("x", null)) or not _is_integral_number(anchor.get("z", null)):
			return _failure("INVALID_ANCHOR_COORDINATE")
		by_id[anchor_id] = anchor
		if family == "expansion":
			if str(anchor.get("side", "")) == "south":
				if not expansion.is_empty():
					return _failure("DUPLICATE_SOUTH_EXPANSION_ANCHOR")
				expansion = anchor
		else:
			if not supported_families.has(family):
				return _failure("UNSUPPORTED_DISTRICT_FAMILY", [family])
			if district_ids.has(district_id):
				return _failure("DUPLICATE_DISTRICT_ID")
			district_ids[district_id] = true
			if family_sides.has(family):
				if str(anchor.get("side", "")) != str(family_sides[family]):
					return _failure("REQUIRED_DISTRICT_SIDE_MISMATCH")
				required.append(anchor)
			else:
				secondary.append(anchor)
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
	secondary.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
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
	var network_anchors: Array = required.duplicate(true)
	for secondary_anchor in secondary:
		var nearest_anchor: Dictionary = network_anchors[0]
		var nearest_distance: int = 0x7FFFFFFF
		for network_anchor in network_anchors:
			var distance: int = absi(int(network_anchor["x"]) - int(secondary_anchor["x"])) + absi(int(network_anchor["z"]) - int(secondary_anchor["z"]))
			if distance < nearest_distance or (distance == nearest_distance and str(network_anchor["anchor_id"]) < str(nearest_anchor["anchor_id"])):
				nearest_anchor = network_anchor
				nearest_distance = distance
		if not _add_edge(nearest_anchor, secondary_anchor, "district_connector", geometry_seed, edges, adjacency):
			return _failure("SECONDARY_DISTRICT_EDGE_CREATION_FAILED", [str(secondary_anchor["district_id"])])
		network_anchors.append(secondary_anchor)
	for i in range(required.size()):
		for j in range(i + 1, required.size()):
			var left: Dictionary = required[i]
			var right: Dictionary = required[j]
			var key: String = _pair_key(str(left["anchor_id"]), str(right["anchor_id"]))
			if blocked_pairs.has(key):
				continue
			if not _add_edge(left, right, "arterial", geometry_seed, edges, adjacency):
				return _failure("ROAD_EDGE_CREATION_FAILED")
	for constraint in constraints:
		if bool(constraint.get("allowed", true)):
			var left: Dictionary = by_id[str(constraint["start_anchor_id"])]
			var right: Dictionary = by_id[str(constraint["end_anchor_id"])]
			if not _add_edge(left, right, "arterial", topology_tie, edges, adjacency):
				return _failure("ROAD_EDGE_CREATION_FAILED", [str(constraint["constraint_id"])])
	var nearest: Dictionary = required[0]
	var nearest_distance: int = 0x7FFFFFFF
	for anchor in required:
		var distance: int = absi(int(anchor["x"]) - int(expansion["x"])) + absi(int(anchor["z"]) - int(expansion["z"]))
		if distance < nearest_distance or (distance == nearest_distance and str(anchor["anchor_id"]) < str(nearest["anchor_id"])):
			nearest = anchor
			nearest_distance = distance
	if not _add_edge(nearest, expansion, "expansion_connector", geometry_seed, edges, adjacency):
		return _failure("EXPANSION_EDGE_CREATION_FAILED")

	for constraint in constraints:
		if bool(constraint.get("allowed", true)):
			var constraint_pair: Array = _ordered_pair(str(constraint["start_anchor_id"]), str(constraint["end_anchor_id"]))
			var edge_id: String = _stable_id("road", constraint_pair)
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
			resolved = [_stable_id("road", _ordered_pair(start_id, end_id))]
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
	for anchor in secondary:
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
		"landmark_anchors": landmarks,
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
	if str(model.get("world_id", "")).is_empty() or str(model.get("generator_version", "")).is_empty() or str(model.get("content_catalog_version", "")).is_empty() or str(model.get("authored_catalog_version", "")).is_empty() or int(model.get("macro_revision", 0)) < 1:
		return _failure("INVALID_WORLD_PROVENANCE")
	var catalog_hash: String = str(model.get("authored_catalog_hash", ""))
	if catalog_hash.length() != 64 or catalog_hash != catalog_hash.to_lower():
		return _failure("INVALID_AUTHORED_CATALOG_HASH")
	if P2SeedRng.parse_seed(str(model.get("world_seed", ""))).size() != 16:
		return _failure("INVALID_WORLD_SEED")
	var provenance: Dictionary = model.get("generation_provenance", {})
	if str(provenance.get("generator", "")) != str(model["generator_version"]) or str(provenance.get("catalog_version", "")) != str(model["authored_catalog_version"]) or str(provenance.get("catalog_hash", "")) != str(model["authored_catalog_hash"]):
		return _failure("GENERATION_PROVENANCE_MISMATCH")
	var node_order: Array = []
	var edge_order: Array = []
	var nodes: Dictionary = {}
	var edges: Dictionary = {}
	for node in model.get("road_nodes", []):
		var node_id: String = str(node.get("node_id", ""))
		if node_id.is_empty() or nodes.has(node_id):
			return _failure("DUPLICATE_GRAPH_ID", [node_id])
		nodes[node_id] = node
		node_order.append(node_id)
	for edge in model.get("road_edges", []):
		var edge_id: String = str(edge.get("edge_id", ""))
		if edge_id.is_empty() or edges.has(edge_id):
			return _failure("DUPLICATE_GRAPH_ID", [edge_id])
		edges[edge_id] = edge
		edge_order.append(edge_id)
	if node_order != _sorted_unique_strings(node_order) or edge_order != _sorted_unique_strings(edge_order):
		return _failure("NONCANONICAL_GRAPH_ORDER")
	var expected: Dictionary = {}
	for node_id in nodes:
		expected[node_id] = []
	var known_constraints: Dictionary = {}
	var constraint_ids: Array = []
	for constraint in model.get("protected_constraints", []):
		var constraint_id: String = str(constraint.get("constraint_id", ""))
		if constraint_id.is_empty() or known_constraints.has(constraint_id):
			return _failure("DUPLICATE_CONSTRAINT_ID", [constraint_id])
		known_constraints[constraint_id] = constraint
		constraint_ids.append(constraint_id)
	if constraint_ids != _sorted_unique_strings(constraint_ids):
		return _failure("NONCANONICAL_CONSTRAINT_ORDER")
	for edge_id in edges:
		var edge: Dictionary = edges[edge_id]
		var start_id: String = str(edge.get("start_node_id", ""))
		var end_id: String = str(edge.get("end_node_id", ""))
		if not nodes.has(start_id) or not nodes.has(end_id) or start_id == end_id:
			return _failure("DANGLING_ROAD_ENDPOINT", [edge_id])
		if str(edge_id) != _stable_id("road", _ordered_pair(start_id, end_id)):
			return _failure("NONCANONICAL_ROAD_ID", [edge_id])
		var points: Array = edge.get("points", [])
		if points.size() < 2 or points[0] != [int(nodes[start_id]["x"]), int(nodes[start_id]["z"])] or points[-1] != [int(nodes[end_id]["x"]), int(nodes[end_id]["z"])]:
			return _failure("ROAD_GEOMETRY_ENDPOINT_MISMATCH", [edge_id])
		for point in points:
			if not (point is Array) or point.size() != 2:
				return _failure("INVALID_ROAD_GEOMETRY", [edge_id])
			for coordinate in point:
				if (typeof(coordinate) != TYPE_INT and typeof(coordinate) != TYPE_FLOAT) or not is_finite(float(coordinate)):
					return _failure("INVALID_ROAD_GEOMETRY", [edge_id])
		var edge_constraints: Array = edge.get("constraint_ids", [])
		if edge_constraints != _sorted_unique_strings(edge_constraints):
			return _failure("NONCANONICAL_EDGE_CONSTRAINTS", [edge_id])
		for constraint_id in edge_constraints:
			if not known_constraints.has(str(constraint_id)) or not bool(known_constraints[str(constraint_id)].get("allowed", true)):
				return _failure("UNKNOWN_EDGE_CONSTRAINT", [edge_id, str(constraint_id)])
		for point_index in range(points.size() - 1):
			if points[point_index] == points[point_index + 1]:
				return _failure("ZERO_LENGTH_ROAD_SEGMENT", [edge_id])
		expected[start_id].append(edge_id)
		expected[end_id].append(edge_id)
	for node_id in nodes:
		expected[node_id].sort()
		if nodes[node_id].get("connected_edge_ids", []) != expected[node_id]:
			return _failure("ASYMMETRIC_ADJACENCY", [node_id])
	var district_ids: Array = []
	var district_anchor_ids: Dictionary = {}
	var known_districts: Dictionary = {}
	var required_sides := {"residential": "west", "commercial": "east", "industrial": "north"}
	var supported_families: Array[String] = ["residential", "commercial", "industrial", "medical", "military", "outskirts"]
	for district in model.get("districts", []):
		var district_id: String = str(district.get("district_id", ""))
		var anchor_id: String = str(district.get("anchor_id", ""))
		if district_id.is_empty() or district_anchor_ids.has(anchor_id) or not supported_families.has(str(district.get("family", ""))):
			return _failure("DUPLICATE_OR_UNSUPPORTED_DISTRICT", [district_id])
		district_ids.append(district_id)
		known_districts[district_id] = true
		district_anchor_ids[anchor_id] = true
		if required_sides.has(str(district.get("family", ""))) and str(district.get("conceptual_side", "")) != str(required_sides[str(district["family"])]):
			return _failure("REQUIRED_DISTRICT_LAYOUT_INVALID", [district_id])
		if not nodes.has(anchor_id) or int(nodes[anchor_id]["x"]) != int(district["x"]) or int(nodes[anchor_id]["z"]) != int(district["z"]):
			return _failure("DISTRICT_ANCHOR_MISMATCH", [str(district.get("district_id", ""))])
	if district_ids != _sorted_unique_strings(district_ids):
		return _failure("NONCANONICAL_DISTRICT_ORDER")
	var landmark_ids: Array = []
	for landmark in model.get("landmark_anchors", []):
		var landmark_id: String = str(landmark.get("landmark_id", ""))
		var district_id: String = str(landmark.get("district_id", ""))
		var archetype_id: String = str(landmark.get("archetype_id", ""))
		if landmark_id.is_empty() or landmark_ids.has(landmark_id) or not known_districts.has(district_id) or archetype_id.is_empty():
			return _failure("INVALID_LANDMARK_REFERENCE", [landmark_id, district_id, archetype_id])
		for coordinate_name in ["x", "z"]:
			var coordinate: Variant = landmark.get(coordinate_name, null)
			if (typeof(coordinate) != TYPE_INT and typeof(coordinate) != TYPE_FLOAT) or not is_finite(float(coordinate)):
				return _failure("INVALID_LANDMARK_COORDINATE", [landmark_id, coordinate_name])
		landmark_ids.append(landmark_id)
	if landmark_ids != _sorted_unique_strings(landmark_ids):
		return _failure("NONCANONICAL_LANDMARK_ORDER")
	for family in required_sides:
		var family_count: int = 0
		for district in model.get("districts", []):
			if str(district.get("family", "")) == str(family):
				family_count += 1
		if family_count != 1:
			return _failure("REQUIRED_DISTRICT_ANCHOR_MISSING", [str(family)])
	for constraint in model.get("protected_constraints", []):
		var start_id: String = str(constraint.get("start_anchor_id", ""))
		var end_id: String = str(constraint.get("end_anchor_id", ""))
		var constraint_id: String = str(constraint.get("constraint_id", ""))
		var resolved: Array = constraint.get("resolved_edge_ids", [])
		if not nodes.has(start_id) or not nodes.has(end_id) or resolved.is_empty():
			return _failure("CONSTRAINT_UNRESOLVED", [constraint_id])
		for edge_id in resolved:
			if not edges.has(str(edge_id)):
				return _failure("CONSTRAINT_EDGE_REFERENCE_INVALID", [constraint_id])
		if bool(constraint.get("allowed", true)):
			var required_edge: String = _stable_id("road", _ordered_pair(start_id, end_id))
			if resolved != [required_edge] or not edges.has(required_edge) or not edges[required_edge]["constraint_ids"].has(constraint_id):
				return _failure("CONSTRAINT_EDGE_REFERENCE_INVALID", [constraint_id])
		if bool(constraint.get("hard", true)) and str(constraint.get("resolution", "")) != "required_route":
			return _failure("HARD_CONSTRAINT_RESOLUTION_INVALID", [constraint_id])
		if not bool(constraint.get("hard", true)) and not bool(constraint.get("allowed", true)) and (resolved.size() < 2 or str(constraint.get("resolution", "")) != "alternate_path"):
			return _failure("SOFT_ALTERNATIVE_PATH_INVALID", [constraint_id])
	var expansion: Array = model.get("expansion_anchors", [])
	if expansion.size() != 1 or not nodes.has(str(expansion[0].get("anchor_id", ""))) or nodes[str(expansion[0]["anchor_id"])].get("connected_edge_ids", []).is_empty():
		return _failure("EXPANSION_ANCHOR_UNCONNECTED")
	var core_node_ids: Array = district_anchor_ids.keys()
	if core_node_ids.size() != 3:
		return _failure("REQUIRED_DISTRICT_LAYOUT_INVALID")
	var visited: Dictionary = {str(core_node_ids[0]): true}
	var queue: Array = [str(core_node_ids[0])]
	var cursor: int = 0
	while cursor < queue.size():
		var current: String = str(queue[cursor])
		cursor += 1
		for edge_id in nodes[current]["connected_edge_ids"]:
			var edge: Dictionary = edges[str(edge_id)]
			var other: String = str(edge["end_node_id"]) if str(edge["start_node_id"]) == current else str(edge["start_node_id"])
			if not visited.has(other):
				visited[other] = true
				queue.append(other)
	for core_id in core_node_ids:
		if not visited.has(str(core_id)):
			return _failure("ROAD_GRAPH_DISCONNECTED")
	var blocked_soft_pair: bool = false
	for constraint in model.get("protected_constraints", []):
		if not bool(constraint.get("hard", true)) and not bool(constraint.get("allowed", true)):
			blocked_soft_pair = true
	if not blocked_soft_pair:
		var core_edges: int = 0
		for edge in model.get("road_edges", []):
			if district_anchor_ids.has(str(edge["start_node_id"])) and district_anchor_ids.has(str(edge["end_node_id"])):
				core_edges += 1
		if core_edges < 3:
			return _failure("ALTERNATE_ROUTE_MISSING")
	return {"ok": true, "error": "", "refs": []}


static func validate_content_catalog_references(model: Dictionary, catalog_version: String, archetype_ids: Array) -> Dictionary:
	var model_validation: Dictionary = validate_model(model)
	if not bool(model_validation.get("ok", false)):
		return model_validation
	if catalog_version.is_empty() or catalog_version != str(model.get("content_catalog_version", "")):
		return _failure("CONTENT_CATALOG_VERSION_MISMATCH")
	var available: Dictionary = {}
	for value in archetype_ids:
		if typeof(value) != TYPE_STRING or str(value).is_empty() or available.has(str(value)):
			return _failure("INVALID_CONTENT_CATALOG_ARCHETYPE_IDS")
		available[str(value)] = true
	for landmark in model.get("landmark_anchors", []):
		var archetype_id: String = str(landmark.get("archetype_id", ""))
		if not available.has(archetype_id):
			return _failure("UNKNOWN_LANDMARK_ARCHETYPE", [str(landmark.get("landmark_id", "")), archetype_id])
	return {"ok": true, "error": "", "refs": []}


static func serialize_snapshot(model: Dictionary) -> String:
	var validation: Dictionary = validate_model(model)
	if not bool(validation.get("ok", false)):
		return ""
	return _canonical_json({"macro_schema_version": MACRO_SCHEMA_VERSION, "model": model})


static func restore_snapshot(raw_text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary) or parsed.size() != 2 or not [1, MACRO_SCHEMA_VERSION].has(int(parsed.get("macro_schema_version", -1))):
		return _failure("UNSUPPORTED_MACRO_SNAPSHOT")
	if _canonical_json(parsed) != raw_text:
		return _failure("NONCANONICAL_MACRO_SNAPSHOT")
	var model: Variant = parsed.get("model", null)
	if not (model is Dictionary):
		return _failure("INVALID_MACRO_MODEL_RECORD")
	var schema_version: int = int(parsed.get("macro_schema_version", -1))
	if schema_version == 1:
		if int(model.get("macro_schema_version", -1)) != 1 or not (model.get("landmark_anchors", null) is Array) or not model["landmark_anchors"].is_empty():
			return _failure("UNSUPPORTED_LEGACY_MACRO_MODEL")
		var legacy_base: Dictionary = model.duplicate(true)
		var legacy_digest: String = str(legacy_base.get("canonical_model_hash", ""))
		legacy_base.erase("canonical_model_hash")
		if legacy_digest.is_empty() or _sha256_hex(_canonical_json(legacy_base).to_utf8_buffer()) != legacy_digest:
			return _failure("MACRO_HASH_MISMATCH")
		model["macro_schema_version"] = MACRO_SCHEMA_VERSION
		model["landmark_anchors"] = []
		model.erase("canonical_model_hash")
		model["canonical_model_hash"] = _sha256_hex(_canonical_json(model).to_utf8_buffer())
	elif schema_version != MACRO_SCHEMA_VERSION:
		return _failure("UNSUPPORTED_MACRO_SNAPSHOT")
	var validation: Dictionary = validate_model(model)
	return model if bool(validation.get("ok", false)) else validation


static func _add_edge(left: Dictionary, right: Dictionary, road_class: String, tie: int, edges: Dictionary, adjacency: Dictionary) -> bool:
	var left_id: String = str(left["anchor_id"])
	var right_id: String = str(right["anchor_id"])
	var ordered_pair: Array = _ordered_pair(left_id, right_id)
	var start_id: String = str(ordered_pair[0])
	var end_id: String = str(ordered_pair[1])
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


static func _ordered_pair(left: String, right: String) -> Array:
	return [left, right] if left <= right else [right, left]


static func _pair_key(left: String, right: String) -> String:
	var pair: Array = _ordered_pair(left, right)
	return str(pair[0]) + "|" + str(pair[1])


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
	var result: Array = values.duplicate()
	result.sort()
	var unique: Array = []
	for value in result:
		if unique.is_empty() or unique[-1] != value:
			unique.append(value)
	return unique


static func _is_integral_number(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return abs(float(value)) <= 9007199254740991.0
	return typeof(value) == TYPE_FLOAT and is_finite(float(value)) and floor(float(value)) == float(value) and absf(float(value)) <= 9007199254740991.0


static func _canonical_json(value: Variant) -> String:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_STRING:
			return JSON.stringify(value)
		TYPE_INT:
			return JSON.stringify(value) if abs(float(value)) <= 9007199254740991.0 else ""
		TYPE_FLOAT:
			if not is_finite(float(value)):
				return ""
			# JSON.parse_string may expose integer tokens as floats. Normalize exact
			# whole-number values so authored hashes match the Python reference.
			if floor(float(value)) == float(value) and absf(float(value)) <= 9007199254740991.0:
				return JSON.stringify(int(value))
			return JSON.stringify(value)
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
