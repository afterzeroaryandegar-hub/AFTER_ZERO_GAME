class_name P2DistrictWorldComposer
extends RefCounted
## Deterministically composes district content from explicit macro anchors and authored candidate sites.
## It never invents geometry, density, or site positions.

const WORLD_COMPOSITION_VERSION: int = 2


static func compose_authored_landmarks(macro_model: Dictionary, content_catalog: Dictionary) -> Dictionary:
	var macro_validation: Dictionary = P2MacroWorld.validate_model(macro_model)
	if not macro_validation.get("ok", false):
		return _failure("INVALID_MACRO_MODEL", [str(macro_validation.get("error", ""))])
	var catalog_version: String = str(content_catalog.get("catalog_version", ""))
	var archetype_ids: Variant = content_catalog.get("archetype_ids", null)
	if catalog_version != str(macro_model.get("content_catalog_version", "")) or not (archetype_ids is Array):
		return _failure("CONTENT_CATALOG_VERSION_MISMATCH")
	var allowed: Dictionary = {}
	for value in archetype_ids:
		var archetype_id: String = str(value)
		if archetype_id.is_empty() or allowed.has(archetype_id):
			return _failure("INVALID_CONTENT_CATALOG_ARCHETYPE_IDS")
		allowed[archetype_id] = true
	var districts: Dictionary = {}
	for district in macro_model.get("districts", []):
		districts[str(district.get("district_id", ""))] = str(district.get("family", ""))
	var sites_by_district: Dictionary = {}
	for landmark in macro_model.get("landmark_anchors", []):
		var district_id: String = str(landmark.get("district_id", ""))
		var archetype_id: String = str(landmark.get("archetype_id", ""))
		if not districts.has(district_id) or not allowed.has(archetype_id):
			return _failure("AUTHORED_LANDMARK_CONTENT_UNRESOLVED", [str(landmark.get("landmark_id", "")), archetype_id])
		var family: String = str(districts[district_id])
		if not sites_by_district.has(district_id):
			sites_by_district[district_id] = {"family": family, "sites": []}
		sites_by_district[district_id]["sites"].append({
			"site_id": str(landmark["landmark_id"]),
			"district_id": district_id,
			"family": family,
			"position": [float(landmark["x"]), float(landmark["z"])],
			"content_options": [{"id": archetype_id, "weight": 1}]
		})
	var compositions: Array = []
	var district_ids: Array = sites_by_district.keys()
	district_ids.sort()
	for district_id in district_ids:
		var entry: Dictionary = sites_by_district[district_id]
		var composition: Dictionary = P2DistrictComposer.compose(
			str(macro_model["world_seed"]), str(macro_model["generator_version"]),
			catalog_version, str(district_id), str(entry["family"]), entry["sites"]
		)
		if composition.has("error"):
			return _failure("DISTRICT_COMPOSITION_FAILED", [str(district_id), str(composition.get("error", ""))])
		for placement in composition.get("placements", []):
			if not allowed.has(str(placement.get("archetype_id", ""))):
				return _failure("COMPOSED_ARCHETYPE_UNRESOLVED", [str(placement.get("site_id", ""))])
		compositions.append(composition)
	var result := {
		"world_composition_version": WORLD_COMPOSITION_VERSION,
		"world_id": str(macro_model["world_id"]),
		"macro_model_hash": str(macro_model["canonical_model_hash"]),
		"content_catalog_version": catalog_version,
		"district_compositions": compositions
	}
	result["world_composition_hash"] = P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(result).to_utf8_buffer())
	return result


static func validate_world_composition(composition: Dictionary, macro_model: Dictionary, content_catalog: Dictionary) -> Dictionary:
	var base: Dictionary = composition.duplicate(true)
	var digest: String = str(base.get("world_composition_hash", ""))
	base.erase("world_composition_hash")
	if digest.length() != 64 or P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(base).to_utf8_buffer()) != digest:
		return _failure("WORLD_COMPOSITION_HASH_MISMATCH")
	if int(composition.get("world_composition_version", -1)) != WORLD_COMPOSITION_VERSION:
		return _failure("UNSUPPORTED_WORLD_COMPOSITION_VERSION")
	if str(composition.get("world_id", "")) != str(macro_model.get("world_id", "")) or str(composition.get("macro_model_hash", "")) != str(macro_model.get("canonical_model_hash", "")):
		return _failure("WORLD_COMPOSITION_MACRO_MISMATCH")
	var expected: Dictionary = compose_authored_landmarks(macro_model, content_catalog)
	if expected.has("error"):
		return expected
	if P2MacroWorld._canonical_json(expected) != P2MacroWorld._canonical_json(composition):
		return _failure("WORLD_COMPOSITION_DERIVATION_MISMATCH")
	return {"ok": true}


static func _failure(code: String, refs: Array = []) -> Dictionary:
	return {"ok": false, "error": code, "refs": refs}


static func compose_candidate_sites(
	macro_model: Dictionary,
	content_catalog: Dictionary,
	site_generation: Dictionary,
	district_regions: Array
) -> Dictionary:
	var macro_validation: Dictionary = P2MacroWorld.validate_model(macro_model)
	if not macro_validation.get("ok", false):
		return _failure("INVALID_MACRO_MODEL", [str(macro_validation.get("error", ""))])
	var site_validation: Dictionary = P2DistrictSiteGenerator.validate_generation(site_generation, macro_model, content_catalog, district_regions)
	if not site_validation.get("ok", false):
		return _failure("INVALID_DISTRICT_SITE_GENERATION", [str(site_validation.get("error", ""))])
	var site_base: Dictionary = site_generation.duplicate(true)
	var site_digest: String = str(site_base.get("site_generation_hash", ""))
	site_base.erase("site_generation_hash")
	if site_digest.length() != 64 or P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(site_base).to_utf8_buffer()) != site_digest:
		return _failure("DISTRICT_SITE_GENERATION_HASH_MISMATCH")
	if str(site_generation.get("world_id", "")) != str(macro_model.get("world_id", "")) or str(site_generation.get("macro_model_hash", "")) != str(macro_model.get("canonical_model_hash", "")):
		return _failure("DISTRICT_SITE_GENERATION_MACRO_MISMATCH")
	if str(content_catalog.get("catalog_version", "")) != str(macro_model.get("content_catalog_version", "")) or str(site_generation.get("content_catalog_version", "")) != str(content_catalog.get("catalog_version", "")):
		return _failure("CONTENT_CATALOG_VERSION_MISMATCH")
	var allowed: Dictionary = {}
	for value in content_catalog.get("archetype_ids", []):
		var archetype_id: String = str(value)
		if archetype_id.is_empty() or allowed.has(archetype_id):
			return _failure("INVALID_CONTENT_CATALOG_ARCHETYPE_IDS")
		allowed[archetype_id] = true
	var districts: Dictionary = {}
	for district in macro_model.get("districts", []):
		districts[str(district["district_id"])] = str(district["family"])
	var grouped: Dictionary = {}
	for site in site_generation.get("candidate_sites", []):
		var district_id: String = str(site.get("district_id", ""))
		var family: String = str(site.get("family", ""))
		if not districts.has(district_id) or str(districts[district_id]) != family:
			return _failure("DISTRICT_SITE_SCOPE_MISMATCH", [str(site.get("site_id", ""))])
		for option in site.get("content_options", []):
			if not allowed.has(str(option.get("id", ""))):
				return _failure("DISTRICT_SITE_ARCHETYPE_UNRESOLVED", [str(site.get("site_id", ""))])
		if not grouped.has(district_id):
			grouped[district_id] = {"family": family, "sites": []}
		grouped[district_id]["sites"].append(site)
	var compositions: Array = []
	var district_ids: Array = grouped.keys()
	district_ids.sort()
	for district_id in district_ids:
		var entry: Dictionary = grouped[district_id]
		var composition: Dictionary = P2DistrictComposer.compose(
			str(macro_model["world_seed"]), str(macro_model["generator_version"]),
			str(content_catalog["catalog_version"]), str(district_id), str(entry["family"]), entry["sites"]
		)
		if composition.has("error"):
			return _failure("DISTRICT_COMPOSITION_FAILED", [str(district_id), str(composition.get("error", ""))])
		compositions.append(composition)
	var result := {
		"world_composition_version": WORLD_COMPOSITION_VERSION,
		"world_id": str(macro_model["world_id"]),
		"macro_model_hash": str(macro_model["canonical_model_hash"]),
		"content_catalog_version": str(content_catalog["catalog_version"]),
		"site_generation_hash": site_digest,
		"local_street_generation_hash": str(site_generation.get("local_street_generation", {}).get("local_street_generation_hash", "")),
		"local_streets": site_generation.get("local_street_generation", {}).get("local_streets", []).duplicate(true),
		"district_compositions": compositions
	}
	result["world_composition_hash"] = P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(result).to_utf8_buffer())
	return result



static func validate_candidate_world_composition(
	district_content: Dictionary,
	macro_model: Dictionary,
	content_catalog: Dictionary,
	district_regions: Array
) -> Dictionary:
	var site_generation: Variant = district_content.get("site_generation", null)
	var world_composition: Variant = district_content.get("world_composition", null)
	if not (site_generation is Dictionary) or not (world_composition is Dictionary):
		return _failure("INVALID_DISTRICT_CONTENT_ENVELOPE")
	var expected: Dictionary = compose_candidate_sites(macro_model, content_catalog, site_generation, district_regions)
	if expected.has("error"):
		return expected
	if P2MacroWorld._canonical_json(expected) != P2MacroWorld._canonical_json(world_composition):
		return _failure("DISTRICT_CONTENT_DERIVATION_MISMATCH")
	return {"ok": true, "district_content_hash": str(world_composition.get("world_composition_hash", ""))}
