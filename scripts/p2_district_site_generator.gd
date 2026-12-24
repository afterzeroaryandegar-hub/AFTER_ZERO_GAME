class_name P2DistrictSiteGenerator
extends RefCounted
## Geometry-derived frontage candidate sites. All geometry, spacing and offsets are explicit inputs.

const GENERATION_VERSION: int = 2
const BOUNDARY_EPSILON: float = 0.000000001


static func generate(
	macro_model: Dictionary,
	content_catalog: Dictionary,
	district_regions: Array,
	frontage_spacing: float,
	road_half_width: float,
	setback: float,
	max_candidate_sites: int,
	parcel_frontage_width: float = 0.0,
	parcel_depth: float = 0.0,
	local_street_spacing: float = 0.0,
	local_street_length: float = 0.0,
	local_road_width: float = 0.0,
	max_local_street_segments: int = 0,
	region_catalog_version: String = "",
	region_catalog_hash: String = ""
) -> Dictionary:
	var macro_validation: Dictionary = P2MacroWorld.validate_model(macro_model)
	if not macro_validation.get("ok", false):
		return _failure("INVALID_MACRO_MODEL", [str(macro_validation.get("error", ""))])
	if str(content_catalog.get("catalog_version", "")) != str(macro_model.get("content_catalog_version", "")):
		return _failure("CONTENT_CATALOG_VERSION_MISMATCH")
	if not is_finite(frontage_spacing) or not is_finite(road_half_width) or not is_finite(setback) or not is_finite(parcel_frontage_width) or not is_finite(parcel_depth) or frontage_spacing <= 0.0 or road_half_width < 0.0 or setback < 0.0 or max_candidate_sites <= 0 or parcel_frontage_width < 0.0 or parcel_depth < 0.0 or ((parcel_frontage_width == 0.0) != (parcel_depth == 0.0)) or (parcel_frontage_width > 0.0 and (parcel_frontage_width > frontage_spacing or parcel_depth <= 0.0)) or not is_finite(local_street_spacing) or not is_finite(local_street_length) or not is_finite(local_road_width) or local_street_spacing < 0.0 or local_street_length < 0.0 or local_road_width < 0.0 or ((local_street_spacing == 0.0 or local_street_length == 0.0 or local_road_width == 0.0 or max_local_street_segments == 0) and (local_street_spacing != 0.0 or local_street_length != 0.0 or local_road_width != 0.0 or max_local_street_segments != 0)) or (local_street_spacing > 0.0 and max_local_street_segments <= 0) or ((region_catalog_version.is_empty()) != (region_catalog_hash.is_empty())):
		return _failure("INVALID_SITE_GENERATION_DIMENSIONS")
	var archetype_ids: Variant = content_catalog.get("archetype_ids", null)
	if not (archetype_ids is Array) or archetype_ids.is_empty():
		return _failure("INVALID_CONTENT_CATALOG_ARCHETYPE_IDS")
	var allowed: Dictionary = {}
	for value in archetype_ids:
		var archetype_id: String = str(value)
		if archetype_id.is_empty() or allowed.has(archetype_id):
			return _failure("INVALID_CONTENT_CATALOG_ARCHETYPE_IDS")
		allowed[archetype_id] = true
	var macro_districts: Dictionary = {}
	for district in macro_model.get("districts", []):
		macro_districts[str(district.get("district_id", ""))] = str(district.get("family", ""))
	var regions: Array = district_regions.duplicate(true)
	for region in regions:
		if not (region is Dictionary):
			return _failure("INVALID_DISTRICT_REGION")
	regions.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("district_id", "")) < str(b.get("district_id", ""))
	)
	var seen_districts: Dictionary = {}
	var sites: Array = []
	var local_street_generation: Dictionary = {}
	if local_street_spacing > 0.0:
		local_street_generation = P2DistrictLocalStreetGenerator.generate(macro_model, regions, local_street_spacing, local_street_length, local_road_width, max_local_street_segments)
		if local_street_generation.has("error"):
			return _failure("LOCAL_STREET_GENERATION_FAILED", [str(local_street_generation.get("error", ""))])
	var local_streets_by_district: Dictionary = {}
	for street in local_street_generation.get("local_streets", []):
		var street_district_id: String = str(street["district_id"])
		var district_streets: Array = local_streets_by_district.get(street_district_id, [])
		district_streets.append(street)
		local_streets_by_district[street_district_id] = district_streets
	var rejected_sites: Array = []
	var parcel_polygons_by_district: Dictionary = {}
	var attempts: int = 0
	var road_edges: Array = macro_model.get("road_edges", []).duplicate(true)
	road_edges.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("edge_id", "")) < str(b.get("edge_id", ""))
	)
	for region in regions:
		var district_id: String = str(region.get("district_id", ""))
		var family: String = str(region.get("family", ""))
		var polygon: Variant = region.get("polygon", null)
		var options: Variant = region.get("content_options", null)
		if district_id.is_empty() or seen_districts.has(district_id) or str(macro_districts.get(district_id, "")) != family:
			return _failure("DISTRICT_REGION_SCOPE_MISMATCH", [district_id])
		seen_districts[district_id] = true
		if not (polygon is Array) or polygon.size() < 3 or not (options is Array) or options.is_empty():
			return _failure("INVALID_DISTRICT_REGION_GEOMETRY", [district_id])
		for point in polygon:
			if not (point is Array) or point.size() != 2:
				return _failure("INVALID_DISTRICT_REGION_GEOMETRY", [district_id])
			for coordinate in point:
				if (typeof(coordinate) != TYPE_INT and typeof(coordinate) != TYPE_FLOAT) or not is_finite(float(coordinate)):
					return _failure("INVALID_DISTRICT_REGION_GEOMETRY", [district_id])
		if not _valid_polygon(polygon):
			return _failure("INVALID_DISTRICT_REGION_POLYGON", [district_id])
		var option_ids: Dictionary = {}
		var total_weight: int = 0
		for option in options:
			var option_id: String = str(option.get("id", "")) if option is Dictionary else ""
			if not (option is Dictionary) or not allowed.has(option_id) or option_ids.has(option_id) or typeof(option.get("weight", null)) != TYPE_INT or int(option["weight"]) <= 0:
				return _failure("DISTRICT_REGION_CONTENT_OPTIONS_INVALID", [district_id])
			option_ids[option_id] = true
			total_weight += int(option["weight"])
			if total_weight > 4294967296:
				return _failure("DISTRICT_REGION_CONTENT_OPTIONS_INVALID", [district_id])
		for edge in road_edges:
			var points: Array = edge.get("points", [])
			for segment_index in range(points.size() - 1):
				var start: Array = points[segment_index]
				var finish: Array = points[segment_index + 1]
				var dx: float = float(finish[0]) - float(start[0])
				var dz: float = float(finish[1]) - float(start[1])
				var length: float = sqrt(dx * dx + dz * dz)
				if not is_finite(length) or length <= BOUNDARY_EPSILON:
					return _failure("INVALID_MACRO_ROAD_SEGMENT", [str(edge.get("edge_id", ""))])
				var slot_count: int = int(floor(length / frontage_spacing))
				for slot in range(slot_count):
					var t: float = (float(slot) + 0.5) / float(slot_count)
					var center_x: float = float(start[0]) + dx * t
					var center_z: float = float(start[1]) + dz * t
					for side in [-1, 1]:
						attempts += 1
						if attempts > max_candidate_sites:
							return _failure("DISTRICT_SITE_BUDGET_EXCEEDED", [district_id])
						var normal := Vector2(-dz / length, dx / length) * float(side)
						var frontage_position := Vector2(center_x, center_z) + normal * (road_half_width + setback)
						var parcel_center: Vector2 = frontage_position + normal * (parcel_depth * 0.5)
						var tangent := Vector2(dx / length, dz / length)
						var site_id: String = P2MacroWorld._stable_id("district_site", [district_id, str(edge["edge_id"]), str(segment_index), str(side), str(slot)])
						var site: Dictionary = {
							"site_id": site_id,
							"district_id": district_id,
							"family": family,
							"source_road_id": str(edge["edge_id"]),
							"source_segment_index": segment_index,
							"side": side,
							"position": [parcel_center.x, parcel_center.y],
							"frontage_position": [frontage_position.x, frontage_position.y],
							"content_options": options.duplicate(true)
						}
						if parcel_frontage_width > 0.0:
							var half_frontage: float = parcel_frontage_width * 0.5
							var half_depth: float = parcel_depth * 0.5
							var corners: Array[Vector2] = [
								parcel_center - tangent * half_frontage - normal * half_depth,
								parcel_center + tangent * half_frontage - normal * half_depth,
								parcel_center + tangent * half_frontage + normal * half_depth,
								parcel_center - tangent * half_frontage + normal * half_depth
							]
							var parcel_polygon: Array = []
							for corner in corners:
								parcel_polygon.append([corner.x, corner.y])
							var inside_region: bool = _polygon_inside_polygon(parcel_polygon, polygon)
							if not inside_region:
								rejected_sites.append({"site_id": site_id, "district_id": district_id, "reason": "PARCEL_OUTSIDE_DISTRICT_REGION"})
								continue
							var district_parcels: Array = parcel_polygons_by_district.get(district_id, [])
							var overlaps: bool = false
							for street in local_streets_by_district.get(district_id, []):
								if _polygons_overlap(parcel_polygon, street["corridor_polygon"]):
									overlaps = true
									break
							if overlaps:
								rejected_sites.append({"site_id": site_id, "district_id": district_id, "reason": "PARCEL_OVERLAPS_LOCAL_STREET"})
								continue
							for existing_polygon in district_parcels:
								if _polygons_overlap(parcel_polygon, existing_polygon):
									overlaps = true
									break
							if overlaps:
								rejected_sites.append({"site_id": site_id, "district_id": district_id, "reason": "PARCEL_OVERLAP"})
								continue
							site["parcel_polygon"] = parcel_polygon
							district_parcels.append(parcel_polygon)
							parcel_polygons_by_district[district_id] = district_parcels
						if _point_in_polygon(parcel_center, polygon):
							sites.append(site)
						else:
							rejected_sites.append({"site_id": site_id, "district_id": district_id, "reason": "SITE_CENTER_OUTSIDE_DISTRICT_REGION"})
	sites.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["site_id"]) < str(b["site_id"])
	)
	var site_ids: Array = []
	for site in sites:
		site_ids.append(str(site["site_id"]))
	if sites.is_empty() or site_ids.size() != _unique_count(site_ids):
		return _failure("DISTRICT_SITE_SET_EMPTY_OR_DUPLICATED")
	rejected_sites.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["site_id"]) < str(b["site_id"])
	)
	var result := {
		"site_generation_version": GENERATION_VERSION,
		"world_id": str(macro_model["world_id"]),
		"macro_model_hash": str(macro_model["canonical_model_hash"]),
		"content_catalog_version": str(content_catalog["catalog_version"]),
		"frontage_spacing": frontage_spacing,
		"road_half_width": road_half_width,
		"setback": setback,
		"parcel_frontage_width": parcel_frontage_width,
		"parcel_depth": parcel_depth,
		"local_street_spacing": local_street_spacing,
		"local_street_length": local_street_length,
		"local_road_width": local_road_width,
		"max_local_street_segments": max_local_street_segments,
		"local_street_generation": local_street_generation,
		"region_catalog_version": region_catalog_version,
		"region_catalog_hash": region_catalog_hash,
		"max_candidate_sites": max_candidate_sites,
		"candidate_sites": sites,
		"rejected_sites": rejected_sites
	}
	result["site_generation_hash"] = P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(result).to_utf8_buffer())
	return result


static func validate_generation(
	generation: Dictionary,
	macro_model: Dictionary,
	content_catalog: Dictionary,
	district_regions: Array
) -> Dictionary:
	var base: Dictionary = generation.duplicate(true)
	var digest: String = str(base.get("site_generation_hash", ""))
	base.erase("site_generation_hash")
	if digest.length() != 64 or P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(base).to_utf8_buffer()) != digest:
		return _failure("DISTRICT_SITE_GENERATION_HASH_MISMATCH")
	if int(generation.get("site_generation_version", -1)) != GENERATION_VERSION:
		return _failure("UNSUPPORTED_DISTRICT_SITE_GENERATION_VERSION")
	var expected: Dictionary = generate(
		macro_model, content_catalog, district_regions,
		float(generation.get("frontage_spacing", 0.0)),
		float(generation.get("road_half_width", -1.0)),
		float(generation.get("setback", -1.0)),
		int(generation.get("max_candidate_sites", 0)),
		float(generation.get("parcel_frontage_width", 0.0)),
		float(generation.get("parcel_depth", 0.0)),
		float(generation.get("local_street_spacing", 0.0)),
		float(generation.get("local_street_length", 0.0)),
		float(generation.get("local_road_width", 0.0)),
		int(generation.get("max_local_street_segments", 0)),
		str(generation.get("region_catalog_version", "")),
		str(generation.get("region_catalog_hash", ""))
	)
	if expected.has("error"):
		return expected
	if P2MacroWorld._canonical_json(expected) != P2MacroWorld._canonical_json(generation):
		return _failure("DISTRICT_SITE_GENERATION_DERIVATION_MISMATCH")
	return {"ok": true}




static func validate_region_catalog(
	region_catalog: Dictionary,
	macro_model: Dictionary,
	content_catalog: Dictionary
) -> Dictionary:
	var base: Dictionary = region_catalog.duplicate(true)
	var digest: String = str(base.get("canonical_catalog_hash", ""))
	base.erase("canonical_catalog_hash")
	if str(region_catalog.get("catalog_version", "")).is_empty() or digest.length() != 64 or P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(base).to_utf8_buffer()) != digest:
		return _failure("DISTRICT_REGION_CATALOG_HASH_MISMATCH")
	if str(region_catalog.get("content_catalog_version", "")) != str(content_catalog.get("catalog_version", "")) or str(region_catalog.get("content_catalog_version", "")) != str(macro_model.get("content_catalog_version", "")):
		return _failure("DISTRICT_REGION_CATALOG_CONTENT_VERSION_MISMATCH")
	var regions: Variant = region_catalog.get("regions", null)
	if not (regions is Array):
		return _failure("INVALID_DISTRICT_REGION_CATALOG")
	var expected_ids: Array = []
	for district in macro_model.get("districts", []):
		expected_ids.append(str(district.get("district_id", "")))
	expected_ids.sort()
	var actual_ids: Array = []
	for region in regions:
		if not (region is Dictionary):
			return _failure("INVALID_DISTRICT_REGION_CATALOG")
		actual_ids.append(str(region.get("district_id", "")))
	actual_ids.sort()
	if actual_ids != expected_ids:
		return _failure("DISTRICT_REGION_CATALOG_COVERAGE_MISMATCH")
	var generated: Dictionary = generate(
		macro_model, content_catalog, regions,
		float(region_catalog.get("frontage_spacing", 0.0)),
		float(region_catalog.get("road_half_width", -1.0)),
		float(region_catalog.get("setback", -1.0)),
		int(region_catalog.get("max_candidate_sites", 0)),
		float(region_catalog.get("parcel_frontage_width", 0.0)),
		float(region_catalog.get("parcel_depth", 0.0)),
		float(region_catalog.get("local_street_spacing", 0.0)),
		float(region_catalog.get("local_street_length", 0.0)),
		float(region_catalog.get("local_road_width", 0.0)),
		int(region_catalog.get("max_local_street_segments", 0)),
		str(region_catalog.get("catalog_version", "")),
		str(region_catalog.get("canonical_catalog_hash", ""))
	)
	if generated.has("error"):
		return _failure("DISTRICT_REGION_CATALOG_INVALID", [str(generated.get("error", ""))])
	return {"ok": true, "candidate_site_count": generated["candidate_sites"].size(), "catalog_hash": digest}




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
	if length_squared <= BOUNDARY_EPSILON:
		return false
	var parameters: Array[float] = [0.0, 1.0]
	for index in range(polygon.size()):
		var edge_start: Vector2 = Vector2(float(polygon[index][0]), float(polygon[index][1]))
		var edge_finish: Vector2 = Vector2(float(polygon[(index + 1) % polygon.size()][0]), float(polygon[(index + 1) % polygon.size()][1]))
		var edge: Vector2 = edge_finish - edge_start
		var offset: Vector2 = edge_start - start
		var denominator: float = direction.cross(edge)
		if absf(denominator) > BOUNDARY_EPSILON:
			var t: float = offset.cross(edge) / denominator
			var u: float = offset.cross(direction) / denominator
			if t >= -BOUNDARY_EPSILON and t <= 1.0 + BOUNDARY_EPSILON and u >= -BOUNDARY_EPSILON and u <= 1.0 + BOUNDARY_EPSILON:
				parameters.append(clampf(t, 0.0, 1.0))
		elif absf(offset.cross(direction)) <= BOUNDARY_EPSILON:
			var first_t: float = offset.dot(direction) / length_squared
			var second_t: float = (edge_finish - start).dot(direction) / length_squared
			if first_t >= -BOUNDARY_EPSILON and first_t <= 1.0 + BOUNDARY_EPSILON:
				parameters.append(clampf(first_t, 0.0, 1.0))
			if second_t >= -BOUNDARY_EPSILON and second_t <= 1.0 + BOUNDARY_EPSILON:
				parameters.append(clampf(second_t, 0.0, 1.0))
	parameters.sort()
	var previous_t: float = -1.0
	for parameter in parameters:
		if previous_t >= 0.0 and parameter - previous_t > BOUNDARY_EPSILON:
			var midpoint: Vector2 = start + direction * ((previous_t + parameter) * 0.5)
			if not _point_in_polygon_closed(midpoint, polygon):
				return false
		previous_t = parameter
	return true


static func _point_in_polygon_closed(point: Vector2, polygon: Array) -> bool:
	for index in range(polygon.size()):
		var start: Vector2 = Vector2(float(polygon[index][0]), float(polygon[index][1]))
		var finish: Vector2 = Vector2(float(polygon[(index + 1) % polygon.size()][0]), float(polygon[(index + 1) % polygon.size()][1]))
		var edge: Vector2 = finish - start
		var offset: Vector2 = point - start
		if absf(edge.cross(offset)) <= BOUNDARY_EPSILON and offset.dot(edge) >= -BOUNDARY_EPSILON and offset.dot(edge) <= edge.length_squared() + BOUNDARY_EPSILON:
			return true
	return _point_in_polygon(point, polygon)


static func _polygons_overlap(left: Array, right: Array) -> bool:
	for polygon in [left, right]:
		for index in range(polygon.size()):
			var start: Vector2 = Vector2(float(polygon[index][0]), float(polygon[index][1]))
			var finish: Vector2 = Vector2(float(polygon[(index + 1) % polygon.size()][0]), float(polygon[(index + 1) % polygon.size()][1]))
			var edge: Vector2 = finish - start
			var axis := Vector2(-edge.y, edge.x).normalized()
			var left_min: float = INF
			var left_max: float = -INF
			var right_min: float = INF
			var right_max: float = -INF
			for point in left:
				var projection: float = Vector2(float(point[0]), float(point[1])).dot(axis)
				left_min = minf(left_min, projection)
				left_max = maxf(left_max, projection)
			for point in right:
				var projection: float = Vector2(float(point[0]), float(point[1])).dot(axis)
				right_min = minf(right_min, projection)
				right_max = maxf(right_max, projection)
			if left_max <= right_min + BOUNDARY_EPSILON or right_max <= left_min + BOUNDARY_EPSILON:
				return false
	return true


static func _valid_polygon(polygon: Array) -> bool:
	if polygon.size() < 3:
		return false
	var twice_area: float = 0.0
	for index in range(polygon.size()):
		var previous: Vector2 = Vector2(float(polygon[(index - 1 + polygon.size()) % polygon.size()][0]), float(polygon[(index - 1 + polygon.size()) % polygon.size()][1]))
		var a: Vector2 = Vector2(float(polygon[index][0]), float(polygon[index][1]))
		var b: Vector2 = Vector2(float(polygon[(index + 1) % polygon.size()][0]), float(polygon[(index + 1) % polygon.size()][1]))
		if a.distance_to(b) <= BOUNDARY_EPSILON:
			return false
		var incoming: Vector2 = a - previous
		var outgoing: Vector2 = b - a
		if absf(incoming.cross(outgoing)) <= BOUNDARY_EPSILON and incoming.dot(outgoing) < -BOUNDARY_EPSILON:
			return false
		twice_area += a.x * b.y - b.x * a.y
	if absf(twice_area) <= BOUNDARY_EPSILON:
		return false
	for left_index in range(polygon.size()):
		var left_next: int = (left_index + 1) % polygon.size()
		for right_index in range(left_index + 1, polygon.size()):
			var right_next: int = (right_index + 1) % polygon.size()
			if left_index == right_index or left_next == right_index or right_next == left_index:
				continue
			if _segments_intersect(
				Vector2(float(polygon[left_index][0]), float(polygon[left_index][1])),
				Vector2(float(polygon[left_next][0]), float(polygon[left_next][1])),
				Vector2(float(polygon[right_index][0]), float(polygon[right_index][1])),
				Vector2(float(polygon[right_next][0]), float(polygon[right_next][1]))
			):
				return false
	return true


static func _segments_intersect(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	var ab_c: float = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
	var ab_d: float = (b.x - a.x) * (d.y - a.y) - (b.y - a.y) * (d.x - a.x)
	var cd_a: float = (d.x - c.x) * (a.y - c.y) - (d.y - c.y) * (a.x - c.x)
	var cd_b: float = (d.x - c.x) * (b.y - c.y) - (d.y - c.y) * (b.x - c.x)
	if ((ab_c > BOUNDARY_EPSILON and ab_d < -BOUNDARY_EPSILON) or (ab_c < -BOUNDARY_EPSILON and ab_d > BOUNDARY_EPSILON)) and ((cd_a > BOUNDARY_EPSILON and cd_b < -BOUNDARY_EPSILON) or (cd_a < -BOUNDARY_EPSILON and cd_b > BOUNDARY_EPSILON)):
		return true
	if absf(ab_c) <= BOUNDARY_EPSILON and (c - a).dot(c - b) <= BOUNDARY_EPSILON:
		return true
	if absf(ab_d) <= BOUNDARY_EPSILON and (d - a).dot(d - b) <= BOUNDARY_EPSILON:
		return true
	if absf(cd_a) <= BOUNDARY_EPSILON and (a - c).dot(a - d) <= BOUNDARY_EPSILON:
		return true
	if absf(cd_b) <= BOUNDARY_EPSILON and (b - c).dot(b - d) <= BOUNDARY_EPSILON:
		return true
	return false


static func _point_in_polygon(point: Vector2, polygon: Array) -> bool:
	var inside: bool = false
	for index in range(polygon.size()):
		var a: Vector2 = Vector2(float(polygon[index][0]), float(polygon[index][1]))
		var b: Vector2 = Vector2(float(polygon[(index + 1) % polygon.size()][0]), float(polygon[(index + 1) % polygon.size()][1]))
		var cross: float = (point.x - a.x) * (b.y - a.y) - (point.y - a.y) * (b.x - a.x)
		if absf(cross) <= BOUNDARY_EPSILON and point.x >= minf(a.x, b.x) - BOUNDARY_EPSILON and point.x <= maxf(a.x, b.x) + BOUNDARY_EPSILON and point.y >= minf(a.y, b.y) - BOUNDARY_EPSILON and point.y <= maxf(a.y, b.y) + BOUNDARY_EPSILON:
			return true
		if (a.y > point.y) != (b.y > point.y):
			var crossing_x: float = (b.x - a.x) * (point.y - a.y) / (b.y - a.y) + a.x
			if point.x < crossing_x:
				inside = not inside
	return inside


static func _unique_count(values: Array) -> int:
	var seen: Dictionary = {}
	for value in values:
		seen[str(value)] = true
	return seen.size()


static func _failure(code: String, refs: Array = []) -> Dictionary:
	return {"ok": false, "error": code, "refs": refs}
