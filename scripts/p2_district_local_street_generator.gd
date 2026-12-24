class_name P2DistrictLocalStreetGenerator
extends RefCounted
## Deterministic connected local-street spurs clipped to explicit district polygons.

const GENERATION_VERSION: int = 2
const EPSILON: float = 0.000000001


static func generate(
	macro_model: Dictionary,
	district_regions: Array,
	street_spacing: float,
	street_length: float,
	road_width: float,
	max_segments: int
) -> Dictionary:
	if not is_finite(street_spacing) or not is_finite(street_length) or not is_finite(road_width) or street_spacing <= 0.0 or street_length <= 0.0 or road_width <= 0.0 or max_segments <= 0:
		return _failure("INVALID_LOCAL_STREET_POLICY")
	var edges: Array = macro_model.get("road_edges", []).duplicate(true)
	edges.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("edge_id", "")) < str(b.get("edge_id", ""))
	)
	var regions: Array = district_regions.duplicate(true)
	for region_value in regions:
		if not (region_value is Dictionary):
			return _failure("INVALID_LOCAL_STREET_REGION")
		var district_id_value: Variant = region_value.get("district_id", null)
		var polygon_value: Variant = region_value.get("polygon", null)
		if typeof(district_id_value) != TYPE_STRING or String(district_id_value).is_empty() or not (polygon_value is Array) or polygon_value.size() < 3 or not _valid_polygon(polygon_value):
			return _failure("INVALID_LOCAL_STREET_REGION")
	regions.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("district_id", "")) < str(b.get("district_id", ""))
	)
	var streets: Array = []
	var rejected: Array = []
	var corridors_by_district: Dictionary = {}
	var attempts: int = 0
	for region in regions:
		var district_id: String = str(region.get("district_id", ""))
		var polygon: Array = region.get("polygon", [])
		if district_id.is_empty() or polygon.size() < 3 or not _valid_polygon(polygon):
			return _failure("INVALID_LOCAL_STREET_REGION")
		for edge in edges:
			var points: Array = edge.get("points", [])
			for segment_index in range(points.size() - 1):
				var start: Array = points[segment_index]
				var finish: Array = points[segment_index + 1]
				var delta := Vector2(float(finish[0]) - float(start[0]), float(finish[1]) - float(start[1]))
				var length: float = delta.length()
				if not is_finite(length) or length <= EPSILON:
					return _failure("INVALID_MACRO_ROAD_SEGMENT")
				var slot_count: int = int(floor(length / street_spacing))
				for slot in range(slot_count):
					var t: float = (float(slot) + 0.5) / float(slot_count)
					var origin := Vector2(float(start[0]), float(start[1])) + delta * t
					for side in [-1, 1]:
						attempts += 1
						if attempts > max_segments:
							return _failure("LOCAL_STREET_BUDGET_EXCEEDED", [district_id])
						var normal := Vector2(-delta.y / length, delta.x / length) * float(side)
						var destination: Vector2 = origin + normal * street_length
						var tangent := delta / length
						var half_width: float = road_width * 0.5
						var corridor: Array = [
							[origin.x - tangent.x * half_width, origin.y - tangent.y * half_width],
							[origin.x + tangent.x * half_width, origin.y + tangent.y * half_width],
							[destination.x + tangent.x * half_width, destination.y + tangent.y * half_width],
							[destination.x - tangent.x * half_width, destination.y - tangent.y * half_width]
						]
						var inside: bool = _polygon_inside_polygon(corridor, polygon)
						var street_id: String = P2MacroWorld._stable_id("local_street", [district_id, str(edge["edge_id"]), str(segment_index), str(side), str(slot)])
						if not inside:
							rejected.append({"street_id": street_id, "district_id": district_id, "reason": "LOCAL_STREET_OUTSIDE_REGION"})
							continue
						var existing: Array = corridors_by_district.get(district_id, [])
						var overlaps: bool = false
						for previous in existing:
							if _polygons_overlap(corridor, previous):
								overlaps = true
								break
						if overlaps:
							rejected.append({"street_id": street_id, "district_id": district_id, "reason": "LOCAL_STREET_OVERLAP"})
							continue
					existing.append(corridor)
						corridors_by_district[district_id] = existing
						streets.append({
							"street_id": street_id,
							"district_id": district_id,
							"source_road_id": str(edge["edge_id"]),
							"source_segment_index": segment_index,
							"side": side,
						"road_class": "local_street",
						"road_width": road_width,
						"connected_at": [origin.x, origin.y],
						"points": [[origin.x, origin.y], [destination.x, destination.y]],
						"corridor_polygon": corridor
						})
	streets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["street_id"]) < str(b["street_id"])
	)
	rejected.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["street_id"]) < str(b["street_id"])
	)
	if streets.is_empty():
		return _failure("LOCAL_STREET_SET_EMPTY")
	var result := {
		"local_street_generation_version": GENERATION_VERSION,
		"macro_model_hash": str(macro_model.get("canonical_model_hash", "")),
		"street_spacing": street_spacing,
		"street_length": street_length,
		"road_width": road_width,
		"max_segments": max_segments,
		"local_streets": streets,
		"rejected_streets": rejected
	}
	result["local_street_generation_hash"] = P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(result).to_utf8_buffer())
	return result


static func validate_generation(generation: Dictionary, macro_model: Dictionary, district_regions: Array) -> Dictionary:
	var base: Dictionary = generation.duplicate(true)
	var digest: String = str(base.get("local_street_generation_hash", ""))
	base.erase("local_street_generation_hash")
	if digest.length() != 64 or P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(base).to_utf8_buffer()) != digest:
		return _failure("LOCAL_STREET_GENERATION_HASH_MISMATCH")
	if int(generation.get("local_street_generation_version", -1)) != GENERATION_VERSION or str(generation.get("macro_model_hash", "")) != str(macro_model.get("canonical_model_hash", "")):
		return _failure("LOCAL_STREET_GENERATION_PROVENANCE_MISMATCH")
	var expected: Dictionary = generate(
		macro_model, district_regions,
		float(generation.get("street_spacing", 0.0)),
		float(generation.get("street_length", 0.0)),
		float(generation.get("road_width", 0.0)),
		int(generation.get("max_segments", 0))
	)
	if expected.has("error"):
		return expected
	if P2MacroWorld._canonical_json(expected) != P2MacroWorld._canonical_json(generation):
		return _failure("LOCAL_STREET_GENERATION_DERIVATION_MISMATCH")
	return {"ok": true}


static func _valid_polygon(polygon: Array) -> bool:
	if polygon.size() < 3:
		return false
	var points: Array[Vector2] = []
	var area: float = 0.0
	for point in polygon:
		if not (point is Array) or point.size() != 2:
			return false
		for coordinate in point:
			if (typeof(coordinate) != TYPE_INT and typeof(coordinate) != TYPE_FLOAT) or not is_finite(float(coordinate)):
				return false
		points.append(Vector2(float(point[0]), float(point[1])))
	var area: float = 0.0
	for index in range(points.size()):
		var previous: Vector2 = points[(index - 1 + points.size()) % points.size()]
		var current: Vector2 = points[index]
		var following: Vector2 = points[(index + 1) % points.size()]
		if current.distance_to(following) <= EPSILON:
			return false
		var incoming: Vector2 = current - previous
		var outgoing: Vector2 = following - current
		if absf(incoming.cross(outgoing)) <= EPSILON and incoming.dot(outgoing) < -EPSILON:
			return false
		area += current.x * following.y - following.x * current.y
	if absf(area) <= EPSILON:
		return false
	for left_index in range(points.size()):
		var left_next: int = (left_index + 1) % points.size()
		for right_index in range(left_index + 1, points.size()):
			var right_next: int = (right_index + 1) % points.size()
			if left_next == right_index or right_next == left_index:
				continue
			if _segments_intersect(points[left_index], points[left_next], points[right_index], points[right_next]):
				return false
	return true


static func _segments_intersect(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	var ab_c: float = (b - a).cross(c - a)
	var ab_d: float = (b - a).cross(d - a)
	var cd_a: float = (d - c).cross(a - c)
	var cd_b: float = (d - c).cross(b - c)
	if ((ab_c > EPSILON and ab_d < -EPSILON) or (ab_c < -EPSILON and ab_d > EPSILON)) and ((cd_a > EPSILON and cd_b < -EPSILON) or (cd_a < -EPSILON and cd_b > EPSILON)):
		return true
	if absf(ab_c) <= EPSILON and (c - a).dot(c - b) <= EPSILON:
		return true
	if absf(ab_d) <= EPSILON and (d - a).dot(d - b) <= EPSILON:
		return true
	if absf(cd_a) <= EPSILON and (a - c).dot(a - d) <= EPSILON:
		return true
	if absf(cd_b) <= EPSILON and (b - c).dot(b - d) <= EPSILON:
		return true
	return false


static func _polygon_inside_polygon(inner_polygon: Array, outer_polygon: Array) -> bool:
	if inner_polygon.size() < 3 or outer_polygon.size() < 3:
		return false
	for index in range(inner_polygon.size()):
		var start: Vector2 = Vector2(float(inner_polygon[index][0]), float(inner_polygon[index][1]))
		var finish: Vector2 = Vector2(float(inner_polygon[(index + 1) % inner_polygon.size()][0]), float(inner_polygon[(index + 1) % inner_polygon.size()][1]))
		if not _point_in_polygon_closed(start, outer_polygon) or not _segment_inside_polygon(start, finish, outer_polygon):
			return false
	return true


static func _segment_inside_polygon(start: Vector2, finish: Vector2, polygon: Array) -> bool:
	if not _point_in_polygon_closed(finish, polygon):
		return false
	var direction: Vector2 = finish - start
	var length_squared: float = direction.length_squared()
	if length_squared <= EPSILON:
		return false
	var parameters: Array[float] = [0.0, 1.0]
	for index in range(polygon.size()):
		var edge_start: Vector2 = Vector2(float(polygon[index][0]), float(polygon[index][1]))
		var edge_finish: Vector2 = Vector2(float(polygon[(index + 1) % polygon.size()][0]), float(polygon[(index + 1) % polygon.size()][1]))
		var edge: Vector2 = edge_finish - edge_start
		var offset: Vector2 = edge_start - start
		var denominator: float = direction.cross(edge)
		if absf(denominator) > EPSILON:
			var t: float = offset.cross(edge) / denominator
			var u: float = offset.cross(direction) / denominator
			if t >= -EPSILON and t <= 1.0 + EPSILON and u >= -EPSILON and u <= 1.0 + EPSILON:
				parameters.append(clampf(t, 0.0, 1.0))
		elif absf(offset.cross(direction)) <= EPSILON:
			var first_t: float = offset.dot(direction) / length_squared
			var second_t: float = (edge_finish - start).dot(direction) / length_squared
			if first_t >= -EPSILON and first_t <= 1.0 + EPSILON:
				parameters.append(clampf(first_t, 0.0, 1.0))
			if second_t >= -EPSILON and second_t <= 1.0 + EPSILON:
				parameters.append(clampf(second_t, 0.0, 1.0))
	parameters.sort()
	var previous_t: float = -1.0
	for parameter in parameters:
		if previous_t >= 0.0 and parameter - previous_t > EPSILON:
			var midpoint: Vector2 = start + direction * ((previous_t + parameter) * 0.5)
			if not _point_in_polygon_closed(midpoint, polygon):
				return false
		previous_t = parameter
	return true


static func _point_in_polygon_closed(point: Vector2, polygon: Array) -> bool:
	for index in range(polygon.size()):
		var start := Vector2(float(polygon[index][0]), float(polygon[index][1]))
		var finish := Vector2(float(polygon[(index + 1) % polygon.size()][0]), float(polygon[(index + 1) % polygon.size()][1]))
		var edge := finish - start
		var offset := point - start
		var dot_value: float = offset.dot(edge)
		if absf(edge.cross(offset)) <= EPSILON and dot_value >= -EPSILON and dot_value <= edge.length_squared() + EPSILON:
			return true
	return _point_in_polygon(point, polygon)


static func _point_in_polygon(point: Vector2, polygon: Array) -> bool:
	var inside: bool = false
	for index in range(polygon.size()):
		var start: Array = polygon[index]
		var finish: Array = polygon[(index + 1) % polygon.size()]
		if (float(start[1]) > point.y) != (float(finish[1]) > point.y):
			var intersection_x: float = (float(finish[0]) - float(start[0])) * (point.y - float(start[1])) / (float(finish[1]) - float(start[1])) + float(start[0])
			if point.x < intersection_x:
				inside = not inside
	return inside


static func _polygons_overlap(left: Array, right: Array) -> bool:
	for polygon in [left, right]:
		for index in range(polygon.size()):
			var start := Vector2(float(polygon[index][0]), float(polygon[index][1]))
			var finish := Vector2(float(polygon[(index + 1) % polygon.size()][0]), float(polygon[(index + 1) % polygon.size()][1]))
			var edge := finish - start
			var axis := Vector2(-edge.y, edge.x).normalized()
			var left_values: Array[float] = []
			var right_values: Array[float] = []
			for point in left:
				left_values.append(Vector2(float(point[0]), float(point[1])).dot(axis))
			for point in right:
				right_values.append(Vector2(float(point[0]), float(point[1])).dot(axis))
			if left_values.max() <= right_values.min() + EPSILON or right_values.max() <= left_values.min() + EPSILON:
				return false
	return true


static func _failure(code: String, refs: Array = []) -> Dictionary:
	return {"ok": false, "error": code, "refs": refs}
