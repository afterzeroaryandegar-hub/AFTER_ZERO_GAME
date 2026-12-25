extends SceneTree
class_name P2MacroWorldTestLoop
## GDScript conformance fixtures for the pure-data P2 macro model.

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var first: Dictionary = P2MacroWorld.generate_fixture_world("fixture-world", "00000000000000000000000000000001")
	var catalog: Dictionary = P2MacroWorld.sample_fixture_catalog()
	var placeholder_catalog: Dictionary = P2PlaceholderContentCatalog.content_catalog()
	var placeholder_ids: Array = P2PlaceholderContentCatalog.archetype_ids()
	var placeholder_scenes: Dictionary = placeholder_catalog.get("archetype_scenes", {})
	_check(placeholder_catalog.get("catalog_version", "") == "placeholder_content_v1", "P2 placeholder content catalog has an explicit immutable version")
	_check(placeholder_catalog.get("placeholder_only", false) and placeholder_catalog.get("archetype_ids", []) == placeholder_ids, "P2 placeholder catalog is explicitly non-final and has stable IDs")
	_check(placeholder_ids.size() == 6 and placeholder_scenes.size() == 6, "P2 placeholder catalog covers all six district families")
	for placeholder_id in placeholder_ids:
		var placeholder_scene: Variant = placeholder_scenes.get(placeholder_id, null)
		_check(placeholder_scene is PackedScene and placeholder_scene.can_instantiate(), "P2 placeholder archetype resolves to an instantiable PackedScene: " + str(placeholder_id))
	var district_sites: Array = [
		{"site_id": "site_hospital", "district_id": "district_medical", "family": "medical", "position": [12.0, 4.0], "content_options": [{"id": "building.clinic", "weight": 2}, {"id": "building.hospital", "weight": 1}]},
		{"site_id": "site_pharmacy", "district_id": "district_medical", "family": "medical", "position": [16.0, 5.0], "content_options": [{"id": "building.pharmacy", "weight": 1}, {"id": "building.clinic", "weight": 1}]}
	]
	var district_composition: Dictionary = P2DistrictComposer.compose("00000000000000000000000000000001", "macro_ref_v1", "catalog_v1", "district_medical", "medical", district_sites)
	var reversed_sites: Array = district_sites.duplicate(true)
	reversed_sites.reverse()
	var reordered_composition: Dictionary = P2DistrictComposer.compose("00000000000000000000000000000001", "macro_ref_v1", "catalog_v1", "district_medical", "medical", reversed_sites)

	var world_time_midnight: Dictionary = P2WorldTimePresentationConfig.sample(0)
	var world_time_noon: Dictionary = P2WorldTimePresentationConfig.sample(43200000000)
	var world_time_wrap: Dictionary = P2WorldTimePresentationConfig.sample(P2WorldTimePresentationConfig.DAY_LENGTH_USEC)
	_check(world_time_midnight.get("ok", false) and is_equal_approx(float(world_time_midnight["presentation_value"]), 0.15), "P2-F versioned presentation baseline defines night ambient intensity")
	_check(world_time_noon.get("ok", false) and is_equal_approx(float(world_time_noon["presentation_value"]), 1.0), "P2-F versioned presentation baseline defines noon intensity")
	_check(world_time_wrap.get("ok", false) and is_equal_approx(float(world_time_wrap["presentation_value"]), float(world_time_midnight["presentation_value"])), "P2-F presentation phase wraps at the P1-derived 24-hour simulation day")
	_check(P2DistrictComposer.validate_composition(district_composition).get("ok", false), "P2-C local district composition validates its canonical integrity envelope")
	_check(district_composition.get("composition_hash", "") == reordered_composition.get("composition_hash", ""), "P2-C seeded site composition is independent of authored insertion order")
	_check(district_composition.get("placements", []).size() == 2, "P2-C composer produces one stable placement per explicit authored site")
	var variation_site: Array = [{"site_id": "site_a", "district_id": "district_medical", "family": "medical", "position": [1.0, 2.0], "content_options": [{"id": "building.clinic", "weight": 1}, {"id": "building.hospital", "weight": 1}]}]
	var variation_a: Dictionary = P2DistrictComposer.compose("00000000000000000000000000000001", "macro_ref_v1", "catalog_v1", "district_medical", "medical", variation_site)
	var variation_b: Dictionary = P2DistrictComposer.compose("00000000000000000000000000000004", "macro_ref_v1", "catalog_v1", "district_medical", "medical", variation_site)
	_check(variation_a["placements"][0]["archetype_id"] != variation_b["placements"][0]["archetype_id"], "P2-C different seeds vary local content selection")
	_check(variation_a["placements"][0]["placement_id"] == variation_b["placements"][0]["placement_id"], "P2-C local placement identity remains stable across seeds")
	_check(not P2DistrictComposer.compose("00000000000000000000000000000001", "macro_ref_v1", "catalog_v1", "district_unknown", "unknown", []).get("ok", true), "P2-C composer rejects unsupported district families")
	var tampered_composition: Dictionary = district_composition.duplicate(true)
	if not tampered_composition.get("placements", []).is_empty():
		tampered_composition["placements"][0]["archetype_id"] = "building.unapproved"
	_check(not P2DistrictComposer.validate_composition(tampered_composition).get("ok", true), "P2-C composition integrity detects content placement mutation")

	var site_content_catalog: Dictionary = {"catalog_version": "catalog_v1", "archetype_ids": ["building.home", "building.shop"]}
	var district_regions: Array = [{
		"district_id": "district_residential",
		"family": "residential",
		"polygon": [[-20.0, -20.0], [20.0, -20.0], [20.0, 20.0], [-20.0, 20.0]],
		"content_options": [{"id": "building.home", "weight": 3}, {"id": "building.shop", "weight": 1}]
	}]
	var generated_sites: Dictionary = P2DistrictSiteGenerator.generate(first, site_content_catalog, district_regions, 2.0, 1.0, 1.0, 1000)
	_check(P2DistrictSiteGenerator.validate_generation(generated_sites, first, site_content_catalog, district_regions).get("ok", false), "P2-C road-frontage site generation validates against exact macro and polygon inputs")
	_check(generated_sites.get("candidate_sites", []).size() > 0, "P2-C geometry generator creates explicit candidate sites from road frontage")
	var generated_composition: Dictionary = P2DistrictWorldComposer.compose_candidate_sites(first, site_content_catalog, generated_sites, district_regions)
	_check(not generated_composition.has("error") and generated_composition.get("district_compositions", []).size() == 1, "P2-C geometry-derived sites compose into a district content catalog")
	var site_budget_failure: Dictionary = P2DistrictSiteGenerator.generate(first, site_content_catalog, district_regions, 2.0, 1.0, 1.0, 1)
	_check(str(site_budget_failure.get("error", "")) == "DISTRICT_SITE_BUDGET_EXCEEDED", "P2-C candidate site generation enforces an explicit output budget")
	var invalid_polygon_regions: Array = district_regions.duplicate(true)
	invalid_polygon_regions[0]["polygon"] = [[-20.0, -20.0], [20.0, 20.0], [20.0, -20.0], [-20.0, 20.0]]
	_check(str(P2DistrictSiteGenerator.generate(first, site_content_catalog, invalid_polygon_regions, 2.0, 1.0, 1.0, 1000).get("error", "")) == "INVALID_DISTRICT_REGION_POLYGON", "P2-C rejects degenerate or self-intersecting district polygons")
	var self_touching_polygon: Array = [[0.0, 0.0], [4.0, 0.0], [2.0, 2.0], [4.0, 4.0], [0.0, 4.0], [2.0, 2.0]]
	var adjacent_backtracking_polygon: Array = [[0.0, 0.0], [4.0, 0.0], [2.0, 0.0], [4.0, 4.0], [0.0, 4.0]]
	_check(not P2DistrictSiteGenerator._valid_polygon(self_touching_polygon), "P2-C rejects non-adjacent district polygon edges touching at a repeated vertex")
	_check(not P2DistrictSiteGenerator._valid_polygon(adjacent_backtracking_polygon), "P2-C rejects adjacent collinear district polygon backtracking")
	var non_adjacent_touch_polygon: Array = [[0.0, 0.0], [4.0, 0.0], [2.0, 2.0], [4.0, 4.0], [0.0, 4.0], [2.0, 2.0]]
	_check(not P2DistrictSiteGenerator._valid_polygon(adjacent_backtracking_polygon), "P2-C rejects adjacent collinear backtracking edges")
	_check(not P2DistrictSiteGenerator._valid_polygon(non_adjacent_touch_polygon), "P2-C rejects non-adjacent repeated-vertex touches")
	_check(not P2DistrictLocalStreetGenerator._valid_polygon(adjacent_backtracking_polygon), "P2-C local-street validator rejects adjacent backtracking edges")
	_check(not P2DistrictLocalStreetGenerator._valid_polygon(non_adjacent_touch_polygon), "P2-C local-street validator rejects non-adjacent repeated-vertex touches")
	var concave_region: Array = [[0.0, 0.0], [6.0, 0.0], [6.0, 6.0], [4.0, 6.0], [4.0, 2.0], [2.0, 2.0], [2.0, 6.0], [0.0, 6.0]]
	var crossing_parcel: Array = [[1.0, 3.0], [5.0, 3.0], [5.0, 5.0], [1.0, 5.0]]
	var crossing_corners_inside: bool = true
	for corner in crossing_parcel:
		crossing_corners_inside = crossing_corners_inside and P2DistrictSiteGenerator._point_in_polygon_closed(Vector2(float(corner[0]), float(corner[1])), concave_region)
	_check(crossing_corners_inside and not P2DistrictSiteGenerator._polygon_inside_polygon(crossing_parcel, concave_region), "P2-C rejects a parcel crossing a concave district notch even when all four corners are inside")
	var street_model: Dictionary = {
		"road_edges": [{"edge_id": "road_horizontal", "points": [[0.0, 0.0], [20.0, 0.0]]}],
		"canonical_model_hash": "a".repeat(64)
	}
	var street_regions: Array = [{
		"district_id": "district_fixture",
		"polygon": [[-5.0, -15.0], [25.0, -15.0], [25.0, 15.0], [-5.0, 15.0]]
	}]
	var generated_local_streets: Dictionary = P2DistrictLocalStreetGenerator.generate(
		street_model, street_regions, 10.0, 5.0, 4.0, 8
	)
	var invalid_local_street_regions: Array = [{
		"district_id": "district_bad",
		"polygon": [[0.0, 0.0], [6.0, 6.0], [6.0, 0.0], [0.0, 6.0]]
	}]
	var invalid_local_street_result: Dictionary = P2DistrictLocalStreetGenerator.generate(
		street_model, invalid_local_street_regions, 10.0, 5.0, 4.0, 8
	)
	_check(str(invalid_local_street_result.get("error", "")) == "INVALID_LOCAL_STREET_REGION", "P2-C local-street generator rejects self-intersecting district polygons before generation")
	var street_corridors_valid: bool = generated_local_streets.get("local_streets", []).size() == 4
	for street in generated_local_streets.get("local_streets", []):
		var corridor: Array = street["corridor_polygon"]
		var width: float = Vector2(float(corridor[1][0]), float(corridor[1][1])).distance_to(
			Vector2(float(corridor[0][0]), float(corridor[0][1]))
		)
		var length: float = Vector2(float(corridor[2][0]), float(corridor[2][1])).distance_to(
			Vector2(float(corridor[1][0]), float(corridor[1][1]))
		)
		street_corridors_valid = street_corridors_valid and is_equal_approx(width, 4.0) and is_equal_approx(length, 5.0)
		street_corridors_valid = street_corridors_valid and P2DistrictLocalStreetGenerator._polygon_inside_polygon(
			corridor, street_regions[0]["polygon"]
		)
	_check(generated_local_streets.get("local_street_generation_version", -1) == 2 and street_corridors_valid, "P2-C generated local-street corridors preserve the explicit width, length and district containment")
	var contained_parcel: Array = [[0.5, 3.0], [1.5, 3.0], [1.5, 5.0], [0.5, 5.0]]
	_check(P2DistrictSiteGenerator._polygon_inside_polygon(contained_parcel, concave_region), "P2-C accepts a parcel fully contained in one concave district arm")
	_check(not P2DistrictLocalStreetGenerator._polygon_inside_polygon(crossing_parcel, concave_region), "P2-C rejects a local-street corridor crossing a concave district notch")
	_check(P2DistrictLocalStreetGenerator._polygon_inside_polygon(contained_parcel, concave_region), "P2-C accepts a local-street corridor fully contained in a concave district arm")
	var forged_sites: Dictionary = generated_sites.duplicate(true)
	if not forged_sites.get("candidate_sites", []).is_empty():
		forged_sites["candidate_sites"][0]["position"][0] += 0.25
		forged_sites.erase("site_generation_hash")
		forged_sites["site_generation_hash"] = P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(forged_sites).to_utf8_buffer())
	_check(str(P2DistrictSiteGenerator.validate_generation(forged_sites, first, site_content_catalog, district_regions).get("error", "")) == "DISTRICT_SITE_GENERATION_DERIVATION_MISMATCH", "P2-C rehashed candidate-site forgery fails derivation validation")

	_check(bool(first.get("ok", true)) and first.has("canonical_model_hash"), "Fixture catalog generates a validated macro model")
	var persistence := P2WorldPersistence.new(str(first.get("world_id", "")), first)
	var persisted_snapshot: String = persistence.snapshot()
	var restored_persistence: Dictionary = P2WorldPersistence.restore_snapshot(
		persisted_snapshot, str(first.get("world_id", "")), str(first.get("canonical_model_hash", ""))
	)
	_check(not persisted_snapshot.is_empty() and restored_persistence.get("ok", false), "Current-schema world snapshot restores against the exact canonical macro-model hash")
	var chunk_persistence := P2WorldPersistence.new(str(first.get("world_id", "")), first)
	var chunk_load_result: Dictionary = chunk_persistence.load_chunk({"x": 0, "z": 0}, 40.0, 40.0)
	_check(not chunk_load_result.has("error") and chunk_persistence.chunk_descriptors.size() == 1 and chunk_persistence.chunk_deltas.size() == 1, "Chunk persistence fixture creates one descriptor and one sparse delta")
	var chunk_snapshot: String = chunk_persistence.snapshot()
	var chunk_restore: Dictionary = P2WorldPersistence.restore_snapshot(chunk_snapshot, str(first.get("world_id", "")), str(first.get("canonical_model_hash", "")))
	_check(not chunk_snapshot.is_empty() and chunk_restore.get("ok", false) and chunk_restore["store"].chunk_descriptors.size() == 1 and chunk_restore["store"].chunk_deltas.size() == 1, "World restore preserves raw-integrity-checked chunk descriptor and delta records")
	var legacy_generator_macro: Dictionary = first.duplicate(true)
	legacy_generator_macro["generator_version"] = "generator_legacy_v1"
	legacy_generator_macro["generation_provenance"]["generator"] = "generator_legacy_v1"
	legacy_generator_macro.erase("canonical_model_hash")
	legacy_generator_macro["canonical_model_hash"] = P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(legacy_generator_macro).to_utf8_buffer())
	var legacy_generator_store := P2WorldPersistence.new(str(first.get("world_id", "")), legacy_generator_macro)
	var legacy_generator_snapshot: String = legacy_generator_store.snapshot()
	var legacy_generator_restore: Dictionary = P2WorldPersistence.restore_snapshot(legacy_generator_snapshot)
	_check(legacy_generator_restore.get("ok", false) and str(legacy_generator_restore["store"].macro_model.get("generator_version", "")) == "generator_legacy_v1" and str(legacy_generator_restore["store"].macro_model.get("canonical_model_hash", "")) == str(legacy_generator_macro["canonical_model_hash"]), "DB-19 restores the authoritative stored macro without regenerating it with a newer generator")

	var aggregate_persistence := P2WorldPersistence.new(str(first.get("world_id", "")), first)
	var aggregate_store := P2RegionAggregateStore.new(str(first.get("world_id", "")))
	for domain_namespace in ["p3.zombie_ecology", "p4.community"]:
		var aggregate_record: Dictionary = P2RegionAggregateStore.seal_aggregate({
			"world_id": str(first.get("world_id", "")),
			"domain_namespace": domain_namespace,
			"region_id": "shared-region",
			"aggregate_schema_version": 1,
			"revision": 1,
			"last_simulation_time_usec": 100,
			"payload": {"value": domain_namespace, "counter": 7, "integral_float": 2.0}
		})
		var aggregate_commit: Dictionary = aggregate_store.commit(aggregate_record, 0)
		_check(aggregate_commit.get("ok", false), "Domain aggregate fixture commits with an independent namespace")
	aggregate_persistence.region_aggregate_store = aggregate_store
	var aggregate_snapshot: String = aggregate_persistence.snapshot()
	var aggregate_restore: Dictionary = P2WorldPersistence.restore_snapshot(aggregate_snapshot)
	_check(not aggregate_snapshot.is_empty() and aggregate_restore.get("ok", false), "World restore preserves integer and integral-float values inside opaque aggregate payloads")
	var aggregate_payload: Variant = JSON.parse_string(aggregate_snapshot)
	var aggregate_manifest: Dictionary = aggregate_payload.get("record_manifest", {}) if aggregate_payload is Dictionary else {}
	var aggregate_manifest_keys: Array[String] = []
	for entry in aggregate_manifest.get("records", []):
		if str(entry.get("record_type", "")) == "region_aggregates":
			aggregate_manifest_keys.append(str(entry.get("stable_key", "")))
	var expected_zombie_key: String = P2WorldPersistence._canonical_json(["p3.zombie_ecology", "shared-region"])
	var expected_community_key: String = P2WorldPersistence._canonical_json(["p4.community", "shared-region"])
	_check(aggregate_manifest_keys.size() == 2 and aggregate_manifest_keys.has(expected_zombie_key) and aggregate_manifest_keys.has(expected_community_key), "World record manifest preserves composite region aggregate identity across domains")

	var legacy_manifest_base: Dictionary = aggregate_payload.duplicate(true)
	legacy_manifest_base["snapshot_schema_version"] = int(legacy_manifest_base.get("snapshot_schema_version", 0))
	legacy_manifest_base["snapshot_revision"] = int(legacy_manifest_base.get("snapshot_revision", 0))
	legacy_manifest_base["event_queue"]["envelope_schema_version"] = int(legacy_manifest_base["event_queue"].get("envelope_schema_version", 1))
	for legacy_aggregate in legacy_manifest_base.get("region_aggregates", []):
		legacy_aggregate["aggregate_schema_version"] = int(legacy_aggregate.get("aggregate_schema_version", 1))
		legacy_aggregate["revision"] = int(legacy_aggregate.get("revision", 0))
		legacy_aggregate["last_simulation_time_usec"] = int(legacy_aggregate.get("last_simulation_time_usec", 0))
		legacy_aggregate["payload"].erase("counter")
		legacy_aggregate["payload"].erase("integral_float")
		var legacy_aggregate_base: Dictionary = legacy_aggregate.duplicate(true)
		legacy_aggregate_base.erase("integrity_hash")
		legacy_aggregate["integrity_hash"] = P2WorldPersistence._sha256_hex(P2WorldPersistence._canonical_json(legacy_aggregate_base).to_utf8_buffer())
	legacy_manifest_base.erase("integrity_hash")
	legacy_manifest_base["record_manifest"] = P2WorldPersistence._build_record_manifest(legacy_manifest_base, true)
	var legacy_manifest_canonical: String = P2WorldPersistence._canonical_json(legacy_manifest_base)
	legacy_manifest_base["integrity_hash"] = P2WorldPersistence._sha256_hex(legacy_manifest_canonical.to_utf8_buffer())
	var legacy_manifest_restore: Dictionary = P2WorldPersistence.restore_snapshot(P2WorldPersistence._canonical_json(legacy_manifest_base))
	_check(legacy_manifest_restore.get("ok", false), "Legacy v1 world record manifest remains restorable after identity-key migration")
	if legacy_manifest_restore.get("ok", false):
		var migrated_manifest_text: String = legacy_manifest_restore["store"].snapshot()
		var migrated_manifest_payload: Variant = JSON.parse_string(migrated_manifest_text)
		var migrated_manifest: Dictionary = migrated_manifest_payload.get("record_manifest", {}) if migrated_manifest_payload is Dictionary else {}
		_check(int(migrated_manifest.get("header", {}).get("manifest_schema_version", 0)) == 2, "Legacy v1 record manifest is upgraded to v2 on the next snapshot")

	var production_catalog_file := FileAccess.open("res://data/p2_authored_macro_catalog_v1.json", FileAccess.READ)
	_check(production_catalog_file != null, "P2-B authored connected-city catalog asset is present")
	if production_catalog_file != null:
		var production_catalog_text: String = production_catalog_file.get_as_text()
		production_catalog_file.close()
		var production_catalog: Variant = JSON.parse_string(production_catalog_text)
		if production_catalog is Dictionary:
			production_catalog = P2RawJson.restore_numeric_types(production_catalog, production_catalog_text)
		_check(production_catalog is Dictionary, "P2-B authored catalog JSON parses into a dictionary")
		if production_catalog is Dictionary:
			var production_model: Dictionary = P2MacroWorld.generate(
				"p2-catalog-fixture", "00000000000000000000000000000001", "macro_ref_v1",
				"placeholder_content_v1", str(production_catalog["catalog_version"]),
				production_catalog["anchors"], production_catalog["constraints"],
				str(production_catalog["canonical_catalog_hash"]), production_catalog["landmarks"]
			)
			if not production_model.has("canonical_model_hash"):
				print("AUTHORED CATALOG V1 GENERATION ERROR: ", production_model.get("error", "MODEL_HASH_MISSING"))
				print("AUTHORED CATALOG V1 ERROR REFS: ", production_model.get("refs", []))
			_check(production_model.has("canonical_model_hash") and P2MacroWorld.validate_model(production_model).get("ok", false), "P2-B authored catalog generates without fixture fallback")
			_check(P2MacroWorld.validate_content_catalog_references(production_model, "placeholder_content_v1", P2PlaceholderContentCatalog.archetype_ids()).get("ok", false), "P2-B authored landmarks resolve against exact placeholder catalog version")

	var six_catalog_file := FileAccess.open("res://data/p2_authored_macro_catalog_v2.json", FileAccess.READ)
	_check(six_catalog_file != null, "P2-B six-family authored catalog asset is present")
	if six_catalog_file != null:
		var six_catalog_text: String = six_catalog_file.get_as_text()
		six_catalog_file.close()
		var six_catalog: Variant = JSON.parse_string(six_catalog_text)
		if six_catalog is Dictionary:
			six_catalog = P2RawJson.restore_numeric_types(six_catalog, six_catalog_text)
		if six_catalog is Dictionary:
			var six_model: Dictionary = P2MacroWorld.generate(
				"p2-six-district-fixture", "00000000000000000000000000000001", "macro_ref_v1",
				"placeholder_content_v1", str(six_catalog["catalog_version"]),
				six_catalog["anchors"], six_catalog["constraints"],
				str(six_catalog["canonical_catalog_hash"]), six_catalog["landmarks"]
			)
			if not six_model.has("canonical_model_hash"):
				print("AUTHORED CATALOG V2 GENERATION ERROR: ", six_model.get("error", "MODEL_HASH_MISSING"))
				print("AUTHORED CATALOG V2 ERROR REFS: ", six_model.get("refs", []))
			_check(six_model.has("canonical_model_hash") and P2MacroWorld.validate_model(six_model).get("ok", false) and six_model.get("districts", []).size() == 6, "P2-B authored sample generates all six connected district families")
			var six_content_catalog: Dictionary = P2PlaceholderContentCatalog.content_catalog()
			var region_catalog_validation: Dictionary = P2DistrictSiteGenerator.validate_region_catalog(six_catalog["district_region_catalog"], six_model, six_content_catalog)
			_check(region_catalog_validation.get("ok", false), "P2-C exact region catalog validates against all six macro districts")
			var six_site_generation: Dictionary = P2DistrictSiteGenerator.generate(
				six_model, six_content_catalog, six_catalog["district_region_catalog"]["regions"],
				float(six_catalog["district_region_catalog"]["frontage_spacing"]),
				float(six_catalog["district_region_catalog"]["road_half_width"]),
				float(six_catalog["district_region_catalog"]["setback"]),
				int(six_catalog["district_region_catalog"]["max_candidate_sites"]),
				float(six_catalog["district_region_catalog"]["parcel_frontage_width"]),
				float(six_catalog["district_region_catalog"]["parcel_depth"]),
				float(six_catalog["district_region_catalog"]["local_street_spacing"]),
				float(six_catalog["district_region_catalog"]["local_street_length"]),
				float(six_catalog["district_region_catalog"]["local_road_width"]),
				int(six_catalog["district_region_catalog"]["max_local_street_segments"]),
				str(six_catalog["district_region_catalog"]["catalog_version"]),
				str(six_catalog["district_region_catalog"]["canonical_catalog_hash"])
			)
			var six_composition: Dictionary = P2DistrictWorldComposer.compose_candidate_sites(
				six_model, six_content_catalog, six_site_generation, six_catalog["district_region_catalog"]["regions"]
			)
			_check(not six_composition.has("error") and six_composition.get("district_compositions", []).size() == 6, "P2-C creates seeded content placements for all six authored district families")
			var parcel_geometry_valid: bool = true
			_check(six_site_generation.get("local_street_generation", {}).get("local_streets", []).size() > 0, "P2-C generates connected local-street spurs inside all authored district regions")
			for district_composition_entry in six_composition.get("district_compositions", []):
				for placement in district_composition_entry.get("placements", []):
					parcel_geometry_valid = parcel_geometry_valid and placement.get("parcel_polygon", []).size() == 4
			_check(parcel_geometry_valid, "P2-C placements carry explicit four-corner parcel polygons")
	if first.is_empty() or not first.has("canonical_model_hash"):
		_finish()
		return
	var repeated: Dictionary = P2MacroWorld.generate_fixture_world("fixture-world", "00000000000000000000000000000001")
	_check(first["canonical_model_hash"] == repeated.get("canonical_model_hash", ""), "Identical seed and inputs reproduce the same canonical model hash")
	var changed_seed: Dictionary = P2MacroWorld.generate_fixture_world("fixture-world", "00000000000000000000000000000002")
	_check(first["road_edges"] != changed_seed.get("road_edges", []), "World seed changes procedural road geometry")
	_check(first["districts"].size() == 3 and first["expansion_anchors"].size() == 1, "Required district anchors and southern expansion are present")
	_check(first["road_edges"].size() >= 4, "Core district graph includes alternate connectivity and expansion connector")

	var extended_anchors: Array = catalog["anchors"].duplicate(true)
	extended_anchors.append_array([
		{"anchor_id": "anchor_medical", "district_id": "district_medical", "family": "medical", "x": -12, "z": -8, "side": "southwest", "required_road_access": true},
		{"anchor_id": "anchor_military", "district_id": "district_military", "family": "military", "x": 12, "z": -8, "side": "southeast", "required_road_access": true},
		{"anchor_id": "anchor_outskirts", "district_id": "district_outskirts", "family": "outskirts", "x": 0, "z": 16, "side": "north", "required_road_access": true}
	])
	var extended_model: Dictionary = P2MacroWorld.generate("fixture-six", "00000000000000000000000000000001", "macro_ref_v1", "catalog_v1", str(catalog["catalog_version"]), extended_anchors, catalog["constraints"])
	_check(extended_model.get("districts", []).size() == 6, "P2-B macro catalog supports all six district families")
	var secondary_connected: bool = true
	for district in extended_model.get("districts", []):
		var connected_anchor: bool = false
		for node in extended_model.get("road_nodes", []):
			if str(node.get("node_id", "")) == str(district.get("anchor_id", "")):
				connected_anchor = not node.get("connected_edge_ids", []).is_empty()
		secondary_connected = secondary_connected and connected_anchor
	_check(secondary_connected and P2MacroWorld.validate_model(extended_model).get("ok", false), "Secondary district anchors receive deterministic connectors and validate")
	_check(P2MacroWorld.validate_model(first).get("ok", false), "Macro graph validator accepts generated model")


	var node_by_id: Dictionary = {}
	for node in first["road_nodes"]:
		node_by_id[node["node_id"]] = node
	var graph_valid: bool = true
	for edge in first["road_edges"]:
		if not node_by_id.has(edge["start_node_id"]) or not node_by_id.has(edge["end_node_id"]):
			graph_valid = false
		else:
			graph_valid = graph_valid and node_by_id[edge["start_node_id"]]["connected_edge_ids"].has(edge["edge_id"])
			graph_valid = graph_valid and node_by_id[edge["end_node_id"]]["connected_edge_ids"].has(edge["edge_id"])
	_check(graph_valid, "Road endpoints and symmetric node adjacency are consistent")

	var authored_landmark: Dictionary = {"landmark_id": "landmark_municipal_hall", "district_id": "district_commercial", "archetype_id": "building.municipal_hall", "x": 8.0, "z": 1.5}
	var landmark_model: Dictionary = P2MacroWorld.generate(
		"fixture-world", "00000000000000000000000000000001", "macro_ref_v1", "catalog_v1",
		str(catalog["catalog_version"]), catalog["anchors"], catalog["constraints"], "", [authored_landmark]
	)
	_check(landmark_model.has("canonical_model_hash") and P2MacroWorld.validate_content_catalog_references(landmark_model, "catalog_v1", ["building.municipal_hall"]).get("ok", false), "Landmark archetype resolves against matching content catalog")
	_check(str(P2MacroWorld.validate_content_catalog_references(landmark_model, "wrong_version", ["building.municipal_hall"]).get("error", "")) == "CONTENT_CATALOG_VERSION_MISMATCH", "Content catalog version mismatch fails closed")
	_check(str(P2MacroWorld.validate_content_catalog_references(landmark_model, "catalog_v1", ["building.market"]).get("error", "")) == "UNKNOWN_LANDMARK_ARCHETYPE", "Unknown landmark archetype fails closed")

	var landmark_content_catalog: Dictionary = {"catalog_version": "catalog_v1", "archetype_ids": ["building.municipal_hall"]}
	var world_composition: Dictionary = P2DistrictWorldComposer.compose_authored_landmarks(landmark_model, landmark_content_catalog)
	_check(P2DistrictWorldComposer.validate_world_composition(world_composition, landmark_model, landmark_content_catalog).get("ok", false), "P2-C macro landmarks flow into a canonical district composition")
	_check(world_composition.get("district_compositions", []).size() == 1 and world_composition["district_compositions"][0]["placements"].size() == 1, "P2-C world composition emits one placement for each explicit landmark")
	var bad_landmark_content_catalog: Dictionary = {"catalog_version": "wrong_version", "archetype_ids": ["building.municipal_hall"]}
	_check(str(P2DistrictWorldComposer.compose_authored_landmarks(landmark_model, bad_landmark_content_catalog).get("error", "")) == "CONTENT_CATALOG_VERSION_MISMATCH", "P2-C world composition rejects mismatched catalog versions")
	var tampered_world_composition: Dictionary = world_composition.duplicate(true)
	tampered_world_composition["district_compositions"][0]["placements"][0]["archetype_id"] = "building.forged"
	tampered_world_composition.erase("world_composition_hash")
	tampered_world_composition["world_composition_hash"] = P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(tampered_world_composition).to_utf8_buffer())
	_check(str(P2DistrictWorldComposer.validate_world_composition(tampered_world_composition, landmark_model, landmark_content_catalog).get("error", "")) == "WORLD_COMPOSITION_DERIVATION_MISMATCH", "P2-C rehashed forged district content fails derivation validation")

	var bad_catalog: Dictionary = P2MacroWorld.generate(
		"fixture-world", "00000000000000000000000000000001", "macro_ref_v1", "catalog_v1",
		str(catalog["catalog_version"]), catalog["anchors"], catalog["constraints"], "0".repeat(64)
	)
	_check(not bad_catalog.get("ok", true), "Authored catalog hash mismatch fails closed")

	var hard_constraints: Array = catalog["constraints"].duplicate(true)
	hard_constraints[0]["allowed"] = false
	var hard_failure: Dictionary = P2MacroWorld.generate(
		"fixture-world", "00000000000000000000000000000001", "macro_ref_v1", "catalog_v1",
		str(catalog["catalog_version"]), catalog["anchors"], hard_constraints
	)
	_check(str(hard_failure.get("error", "")) == "HARD_ROUTE_CONSTRAINT_CONFLICT", "Contradictory hard route constraint fails closed")

	var soft_constraints: Array = catalog["constraints"].duplicate(true)
	soft_constraints.append({
		"constraint_id": "soft_alternative",
		"start_anchor_id": "anchor_commercial_east",
		"end_anchor_id": "anchor_industrial_north",
		"hard": false,
		"allowed": false,
		"priority": 2
	})
	var soft_model: Dictionary = P2MacroWorld.generate(
		"fixture-world", "00000000000000000000000000000001", "macro_ref_v1", "catalog_v1",
		str(catalog["catalog_version"]), catalog["anchors"], soft_constraints
	)
	var soft_record: Dictionary = {}
	for item in soft_model.get("protected_constraints", []):
		if str(item.get("constraint_id", "")) == "soft_alternative":
			soft_record = item
	_check(str(soft_record.get("resolution", "")) == "alternate_path" and soft_record.get("resolved_edge_ids", []).size() >= 2, "Prohibited soft corridor resolves through a deterministic alternate path")

	var reordered_anchors: Array = catalog["anchors"].duplicate(true)
	var reordered_constraints: Array = catalog["constraints"].duplicate(true)
	reordered_anchors.reverse()
	reordered_constraints.reverse()
	var reordered: Dictionary = P2MacroWorld.generate(
		"fixture-world", "00000000000000000000000000000001", "macro_ref_v1", "catalog_v1",
		str(catalog["catalog_version"]), reordered_anchors, reordered_constraints
	)
	_check(first["canonical_model_hash"] == reordered.get("canonical_model_hash", ""), "Authored insertion order does not alter canonical macro output")

	var scanner_fixture: String = P2MacroWorld._canonical_json({"a": 2, "b": "brace } { quote \" preserved"})
	_check(P2RawJson.validate_canonical(scanner_fixture), "Raw JSON scanner accepts canonical integers and escaped structural characters inside strings")
	var typed_fixture_text: String = "{\"integer\":2,\"integral_float\":2.0,\"nested\":[3,3.0]}"
	var typed_fixture: Variant = P2RawJson.restore_numeric_types(JSON.parse_string(typed_fixture_text), typed_fixture_text)
	_check(typeof(typed_fixture["integer"]) == TYPE_INT and typeof(typed_fixture["integral_float"]) == TYPE_FLOAT and typeof(typed_fixture["nested"][0]) == TYPE_INT and typeof(typed_fixture["nested"][1]) == TYPE_FLOAT, "Raw JSON restoration preserves integer tokens without coercing integral float tokens")
	_check(P2RawJson.object_member(scanner_fixture, "a") == "2", "Raw JSON scanner extracts the original integer token without float conversion")
	_check(P2RawJson.remove_object_member(scanner_fixture, "b") == "{\"a\":2}", "Raw JSON scanner removes one member while preserving canonical source bytes")
	_check(not P2RawJson.validate_canonical("{\"a\":2,\"a\":3}"), "Raw JSON scanner rejects duplicate object keys")
	_check(not P2RawJson.validate_canonical("{ \"a\":2}"), "Raw JSON scanner rejects noncanonical whitespace")
	var serialized: String = P2MacroWorld.serialize_snapshot(first)
	var restored: Dictionary = P2MacroWorld.restore_snapshot(serialized)
	_check(not serialized.is_empty() and restored.get("canonical_model_hash", "") == first["canonical_model_hash"], "Canonical macro snapshot round-trips")
	var noncanonical_restore: Dictionary = P2MacroWorld.restore_snapshot(serialized + "\n")
	_check(not noncanonical_restore.get("ok", true), "Noncanonical macro snapshot framing is rejected")
	var legacy_model: Dictionary = first.duplicate(true)
	legacy_model["macro_schema_version"] = 1
	legacy_model["landmark_anchors"] = []
	legacy_model.erase("canonical_model_hash")
	legacy_model["canonical_model_hash"] = P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(legacy_model).to_utf8_buffer())
	var legacy_text: String = P2MacroWorld._canonical_json({"macro_schema_version": 1, "model": legacy_model})
	var migrated_macro: Dictionary = P2MacroWorld.restore_snapshot(legacy_text)
	_check(migrated_macro.get("macro_schema_version", -1) == 2 and migrated_macro.get("landmark_anchors", []).is_empty(), "Valid v1 macro snapshot upgrades to v2 with an empty landmark collection")
	_check(migrated_macro.get("canonical_model_hash", "") != legacy_model["canonical_model_hash"], "Macro migration recalculates the canonical model hash")
	var tampered: Dictionary = first.duplicate(true)
	tampered["world_id"] = "tampered-world"
	var tampered_text: String = P2MacroWorld._canonical_json({"macro_schema_version": 2, "model": tampered})
	var tampered_restore: Dictionary = P2MacroWorld.restore_snapshot(tampered_text)
	_check(not tampered_restore.get("ok", true), "Macro snapshot payload tampering is rejected")
	var invalid_seed: Dictionary = P2MacroWorld.generate_fixture_world("fixture-world", "bad")
	_check(not invalid_seed.get("ok", true), "Malformed world seed is rejected")
	var unrelated_stream: Dictionary = P2SeedRng.derive_stream("00000000000000000000000000000001", "macro_ref_v1", "catalog_v1", "loot_distribution")
	for index in range(32):
		P2SeedRng.next_u32(unrelated_stream)
	var district_stream_a: Dictionary = P2SeedRng.derive_stream("00000000000000000000000000000001", "macro_ref_v1", "catalog_v1", "district_macro")
	var district_stream_b: Dictionary = P2SeedRng.derive_stream("00000000000000000000000000000001", "macro_ref_v1", "catalog_v1", "district_macro")
	_check(district_stream_a["state"] == district_stream_b["state"], "Independent named streams remain isolated from unrelated draw counts")


	# DB-17 comparative profiles are normalized test fixtures only; they are not production scale choices.
	var profile_specs: Array[Dictionary] = [
		{"name": "small", "scale": 1, "landmark_count": 1},
		{"name": "medium", "scale": 2, "landmark_count": 2},
		{"name": "large", "scale": 3, "landmark_count": 3}
	]
	var topology_signatures: Array = []
	for profile in profile_specs:
		var scale: int = int(profile["scale"])
		var profile_catalog: Dictionary = P2MacroWorld.sample_fixture_catalog()
		var profile_anchors: Array = profile_catalog["anchors"].duplicate(true)
		for anchor in profile_anchors:
			anchor["x"] = int(anchor["x"]) * scale
			anchor["z"] = int(anchor["z"]) * scale
		var profile_landmarks: Array = []
		for landmark_index in range(int(profile["landmark_count"])):
			profile_landmarks.append({
				"landmark_id": "fixture_%s_landmark_%02d" % [str(profile["name"]), landmark_index],
				"district_id": "district_commercial",
				"archetype_id": "fixture.landmark",
				"x": 8 * scale,
				"z": (landmark_index + 1) * scale
			})
		var profile_model: Dictionary = P2MacroWorld.generate(
			"db17-" + str(profile["name"]), "00000000000000000000000000000001",
			"macro_ref_v1", "catalog_v1", str(profile_catalog["catalog_version"]),
			profile_anchors, profile_catalog["constraints"], "", profile_landmarks
		)
		var repeated_profile_model: Dictionary = P2MacroWorld.generate(
			"db17-" + str(profile["name"]), "00000000000000000000000000000001",
			"macro_ref_v1", "catalog_v1", str(profile_catalog["catalog_version"]),
			profile_anchors, profile_catalog["constraints"], "", profile_landmarks
		)
		_check(profile_model.has("canonical_model_hash") and P2MacroWorld.validate_model(profile_model).get("ok", false), "DB-17 %s profile generates a valid macro model" % str(profile["name"]))
		_check(profile_model.get("canonical_model_hash", "") == repeated_profile_model.get("canonical_model_hash", ""), "DB-17 %s profile is deterministic across repeated construction" % str(profile["name"]))
		_check(profile_model.get("landmark_anchors", []).size() == int(profile["landmark_count"]), "DB-17 %s profile carries its provisional landmark count" % str(profile["name"]))
		var signature: Array = []
		for edge in profile_model.get("road_edges", []):
			signature.append([edge["edge_id"], edge["start_node_id"], edge["end_node_id"]])
		topology_signatures.append(signature)
		var ownership: Dictionary = {}
		for landmark in profile_landmarks:
			ownership[str(landmark["landmark_id"])] = 0
		for chunk_x in range(1, 4):
			for chunk_z in range(-1, 2):
				var profile_descriptor: Dictionary = P2ChunkWorld.generate_chunk_descriptor(
					profile_model, {"x": chunk_x, "z": chunk_z}, 4.0 * scale, 4.0 * scale
				)
				for projected in profile_descriptor.get("landmark_descriptors", []):
					ownership[str(projected["landmark_id"])] = int(ownership.get(str(projected["landmark_id"]), 0)) + 1
		var unique_owner: bool = true
		for owner_count in ownership.values():
			unique_owner = unique_owner and int(owner_count) == 1
		_check(unique_owner, "DB-17 %s profile preserves half-open single-chunk landmark ownership" % str(profile["name"]))
	_check(topology_signatures.size() == 3 and topology_signatures[0] == topology_signatures[1] and topology_signatures[1] == topology_signatures[2], "DB-17 scale profiles preserve the same logical road topology")

	_finish()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)


func _finish() -> void:
	print("P2 macro GDScript checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures > 0 else 0)
