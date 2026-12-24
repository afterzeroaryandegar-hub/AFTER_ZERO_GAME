class_name P2DistrictComposer
extends RefCounted
## Seeded local content selection over caller-authored candidate sites. No geometry or density defaults.

const COMPOSITION_ALGORITHM_VERSION: int = 1
const DISTRICT_FAMILIES: Array[String] = [
	"residential", "commercial", "industrial", "medical", "military", "outskirts"
]


static func compose(
	world_seed: String,
	generator_version: String,
	content_catalog_version: String,
	district_id: String,
	family: String,
	candidate_sites: Array
) -> Dictionary:
	if P2SeedRng.parse_seed(world_seed).size() != 16 or generator_version.is_empty() or content_catalog_version.is_empty() or district_id.is_empty():
		return _failure("INVALID_DISTRICT_COMPOSITION_PROVENANCE")
	if not DISTRICT_FAMILIES.has(family):
		return _failure("UNSUPPORTED_DISTRICT_FAMILY", [family])
	var sites: Array = candidate_sites.duplicate(true)
	for site in sites:
		if not (site is Dictionary):
			return _failure("INVALID_DISTRICT_SITE")
	sites.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("site_id", "")) < str(b.get("site_id", ""))
	)
	var seen_sites: Dictionary = {}
	var placements: Array[Dictionary] = []
	for site in sites:
		var site_id: String = str(site.get("site_id", ""))
		var position: Variant = site.get("position", null)
		var options: Variant = site.get("content_options", null)
		if site_id.is_empty() or seen_sites.has(site_id):
			return _failure("DUPLICATE_OR_INVALID_DISTRICT_SITE", [site_id])
		seen_sites[site_id] = true
		if str(site.get("district_id", "")) != district_id or str(site.get("family", "")) != family:
			return _failure("DISTRICT_SITE_SCOPE_MISMATCH", [site_id])
		if not (position is Array) or position.size() != 2:
			return _failure("INVALID_DISTRICT_SITE_POSITION", [site_id])
		for coordinate in position:
			if typeof(coordinate) != TYPE_INT and typeof(coordinate) != TYPE_FLOAT:
				return _failure("INVALID_DISTRICT_SITE_POSITION", [site_id])
			if not is_finite(float(coordinate)):
				return _failure("INVALID_DISTRICT_SITE_POSITION", [site_id])
		if not (options is Array) or options.is_empty():
			return _failure("DISTRICT_SITE_CONTENT_OPTIONS_REQUIRED", [site_id])
		var stream: Dictionary = P2SeedRng.derive_stream(
			world_seed, generator_version, content_catalog_version,
			"district_detail", district_id + "/" + site_id
		)
		if stream.is_empty():
			return _failure("DISTRICT_DETAIL_STREAM_INVALID", [site_id])
		var archetype_id: String = P2SeedRng.weighted_choice(stream, options)
		if archetype_id.is_empty():
			return _failure("DISTRICT_SITE_OPTIONS_INVALID", [site_id])
		var placement: Dictionary = {
			"placement_id": P2MacroWorld._stable_id("placement", [district_id, site_id]),
			"site_id": site_id,
			"district_id": district_id,
			"family": family,
			"archetype_id": archetype_id,
			"position": [float(position[0]), float(position[1])]
		}
		if site.has("frontage_position"):
			placement["frontage_position"] = site["frontage_position"].duplicate(true)
		if site.has("parcel_polygon"):
			placement["parcel_polygon"] = site["parcel_polygon"].duplicate(true)
		placements.append(placement)
	var composition := {
		"composition_algorithm_version": COMPOSITION_ALGORITHM_VERSION,
		"world_seed": world_seed,
		"generator_version": generator_version,
		"content_catalog_version": content_catalog_version,
		"district_id": district_id,
		"family": family,
		"placements": placements
	}
	composition["composition_hash"] = P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(composition).to_utf8_buffer())
	return composition


static func validate_composition(composition: Dictionary) -> Dictionary:
	var digest: String = str(composition.get("composition_hash", ""))
	var base: Dictionary = composition.duplicate(true)
	base.erase("composition_hash")
	if digest.length() != 64 or P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(base).to_utf8_buffer()) != digest:
		return _failure("DISTRICT_COMPOSITION_HASH_MISMATCH")
	if typeof(composition.get("composition_algorithm_version", null)) != TYPE_INT or int(composition["composition_algorithm_version"]) != COMPOSITION_ALGORITHM_VERSION:
		return _failure("UNSUPPORTED_DISTRICT_COMPOSITION_VERSION")
	if P2SeedRng.parse_seed(str(composition.get("world_seed", ""))).size() != 16:
		return _failure("INVALID_DISTRICT_COMPOSITION_SEED")
	var district_id: String = str(composition.get("district_id", ""))
	var family: String = str(composition.get("family", ""))
	if district_id.is_empty() or not DISTRICT_FAMILIES.has(family) or str(composition.get("generator_version", "")).is_empty() or str(composition.get("content_catalog_version", "")).is_empty():
		return _failure("INVALID_DISTRICT_COMPOSITION_PROVENANCE")
	var placements: Variant = composition.get("placements", null)
	if not (placements is Array):
		return _failure("INVALID_DISTRICT_PLACEMENTS")
	var prior_site_id: String = ""
	for placement in placements:
		if not (placement is Dictionary):
			return _failure("INVALID_DISTRICT_PLACEMENT")
		var site_id: String = str(placement.get("site_id", ""))
		if site_id.is_empty() or (not prior_site_id.is_empty() and site_id <= prior_site_id):
			return _failure("NONCANONICAL_DISTRICT_PLACEMENT_ORDER", [site_id])
		prior_site_id = site_id
		if str(placement.get("district_id", "")) != district_id or str(placement.get("family", "")) != family or str(placement.get("archetype_id", "")).is_empty():
			return _failure("DISTRICT_PLACEMENT_SCOPE_MISMATCH", [site_id])
		if str(placement.get("placement_id", "")) != P2MacroWorld._stable_id("placement", [district_id, site_id]):
			return _failure("DISTRICT_PLACEMENT_ID_MISMATCH", [site_id])
		var position: Variant = placement.get("position", null)
		if not (position is Array) or position.size() != 2:
			return _failure("INVALID_DISTRICT_PLACEMENT_POSITION", [site_id])
		for coordinate in position:
			if (typeof(coordinate) != TYPE_INT and typeof(coordinate) != TYPE_FLOAT) or not is_finite(float(coordinate)):
				return _failure("INVALID_DISTRICT_PLACEMENT_POSITION", [site_id])
		if placement.has("parcel_polygon"):
			var frontage_position: Variant = placement.get("frontage_position", null)
			var parcel_polygon: Variant = placement.get("parcel_polygon", null)
			if not (frontage_position is Array) or frontage_position.size() != 2 or not (parcel_polygon is Array) or parcel_polygon.size() != 4:
				return _failure("INVALID_DISTRICT_PARCEL_GEOMETRY", [site_id])
			for coordinate in frontage_position:
				if (typeof(coordinate) != TYPE_INT and typeof(coordinate) != TYPE_FLOAT) or not is_finite(float(coordinate)):
					return _failure("INVALID_DISTRICT_PARCEL_GEOMETRY", [site_id])
			for point in parcel_polygon:
				if not (point is Array) or point.size() != 2:
					return _failure("INVALID_DISTRICT_PARCEL_GEOMETRY", [site_id])
				for coordinate in point:
					if (typeof(coordinate) != TYPE_INT and typeof(coordinate) != TYPE_FLOAT) or not is_finite(float(coordinate)):
						return _failure("INVALID_DISTRICT_PARCEL_GEOMETRY", [site_id])
			if not P2DistrictSiteGenerator._valid_polygon(parcel_polygon) or not P2DistrictSiteGenerator._point_in_polygon(Vector2(float(position[0]), float(position[1])), parcel_polygon):
				return _failure("INVALID_DISTRICT_PARCEL_GEOMETRY", [site_id])
	return {"ok": true}


static func _failure(code: String, refs: Array = []) -> Dictionary:
	return {"ok": false, "error": code, "refs": refs}
