extends SceneTree
class_name P2ChunkWorldTestLoop
## GDScript fixtures for chunk identity, descriptor/delta integrity and entity index transactions.


var checks: int = 0
var failures: int = 0


var simulation_clock: Variant
var world_session_coordinator: Variant

func _initialize() -> void:

	simulation_clock = root.get_node("SimulationClock")
	world_session_coordinator = root.get_node("WorldSessionCoordinator")
	call_deferred("_run")


func _run() -> void:
	_check(Vector2(P2ChunkScalePolicy.CHUNK_WIDTH, P2ChunkScalePolicy.CHUNK_DEPTH) == Vector2(40.0, 40.0), "P2-D uses the versioned 40x40 initial chunk geometry baseline")
	_check(is_finite(P2ChunkScalePolicy.CHUNK_WIDTH) and P2ChunkScalePolicy.CHUNK_WIDTH > 0.0 and is_finite(P2ChunkScalePolicy.CHUNK_DEPTH) and P2ChunkScalePolicy.CHUNK_DEPTH > 0.0, "P2-D chunk scale policy exposes positive finite dimensions")
	_check(P2ChunkWorld.chunk_key_for_position(-0.1, 0.0, 10.0, 10.0)["key"] == {"x": -1, "z": 0}, "Negative fractional coordinates use mathematical floor")

	var local_street_fixture: Dictionary = {
		"local_street_generation_version": 2,
		"macro_model_hash": "fixture-macro-hash",
		"street_spacing": 10.0, "street_length": 10.0, "road_width": 3.5, "max_segments": 10,
		"local_streets": [{
			"street_id": "local_street_fixture", "district_id": "district_fixture",
			"source_road_id": "road_fixture", "road_width": 3.5,
			"points": [[35.0, 5.0], [45.0, 5.0]]
		}]
	}
	local_street_fixture["local_street_generation_hash"] = P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(local_street_fixture).to_utf8_buffer())
	var local_street_left: Dictionary = P2ChunkWorld.project_local_streets(local_street_fixture, {"x": 0, "z": 0}, 40.0, 40.0, "fixture-macro-hash")
	var local_street_right: Dictionary = P2ChunkWorld.project_local_streets(local_street_fixture, {"x": 1, "z": 0}, 40.0, 40.0, "fixture-macro-hash")
	_check(local_street_left.get("ok", false) and local_street_left["streets"].size() == 1 and local_street_left["streets"][0]["points"] == [[35.0, 5.0], [40.0, 5.0]], "Local street geometry clips to the first half-open chunk")
	_check(local_street_right.get("ok", false) and local_street_right["streets"].size() == 1 and local_street_right["streets"][0]["points"] == [[40.0, 5.0], [45.0, 5.0]], "Local street geometry continues in the adjacent chunk without overlap")
	var legacy_local_street_fixture: Dictionary = local_street_fixture.duplicate(true)
	legacy_local_street_fixture["local_street_generation_version"] = 1
	legacy_local_street_fixture.erase("local_street_generation_hash")
	legacy_local_street_fixture["local_street_generation_hash"] = P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(legacy_local_street_fixture).to_utf8_buffer())
	var stale_local_street_result: Dictionary = P2ChunkWorld.project_local_streets(legacy_local_street_fixture, {"x": 0, "z": 0}, 40.0, 40.0, "fixture-macro-hash")
	_check(str(stale_local_street_result.get("error", "")) == "LOCAL_STREET_GENERATION_PROVENANCE_MISMATCH", "Chunk projection rejects stale local-street generation v1 after the v2 corridor correction")
	_check(P2ChunkWorld.chunk_key_for_position(-10.0, 10.0, 10.0, 10.0)["key"] == {"x": -1, "z": 1}, "Exact negative boundary maps to negative-side cell")
	_check(not P2ChunkWorld.chunk_key_for_position(0.0, 0.0, 0.0, 10.0).get("ok", true), "Invalid chunk dimensions fail closed")
	_check(P2ChunkWorld.chunk_bounds({"x": -1, "z": 2}, 10.0, 5.0)["bounds"] == [-10.0, 10.0, 0.0, 15.0], "Chunk bounds use the global origin")

	var streaming_plan: Dictionary = P2ChunkStreamingPlanner.plan(
		Vector2.ZERO, Vector2.RIGHT, 10.0, 10.0, 20.0, 30.0,
		[{"x": 1, "z": 0}, {"x": -1, "z": 0}, {"x": 0, "z": 1}, {"x": 0, "z": 0}],
		[], [{"x": 0, "z": 1}], [], 2, 2
	)
	_check(streaming_plan.get("ok", false) and streaming_plan["load_now"] == [{"x": 0, "z": 0}, {"x": 1, "z": 0}], "P2-D streaming planner prioritizes player occupancy and movement direction deterministically")
	var invalid_route_key_plan: Dictionary = P2ChunkStreamingPlanner.plan(
		Vector2.ZERO, Vector2.ZERO, 10.0, 10.0, 20.0, 30.0, [], [], ["0,1"], [], 1, 1
	)
	_check(not invalid_route_key_plan.get("ok", true) and str(invalid_route_key_plan.get("error", "")) == "INVALID_ROUTE_RELEVANCE_CHUNK_KEY", "P2-D streaming planner rejects malformed route-priority keys")
	var route_priority_plan: Dictionary = P2ChunkStreamingPlanner.plan(
		Vector2.ZERO, Vector2.ONE, 10.0, 10.0, 35.0, 45.0,
		[{"x": 1, "z": 1}, {"x": 2, "z": 2}], [], [{"x": 2, "z": 2}], [], 2, 2
	)
	_check(route_priority_plan.get("ok", false) and route_priority_plan["load_now"] == [{"x": 2, "z": 2}, {"x": 1, "z": 1}], "P2-D streaming planner applies route relevance before distance after equal movement direction")
	var safety_priority_plan: Dictionary = P2ChunkStreamingPlanner.plan(
		Vector2.ZERO, Vector2.RIGHT, 10.0, 10.0, 20.0, 30.0,
		[{"x": 1, "z": 0}, {"x": 0, "z": 1}], [], [], [{"x": 0, "z": 1}], 2, 2
	)
	_check(safety_priority_plan.get("ok", false) and safety_priority_plan["load_now"][0] == {"x": 0, "z": 1}, "P2-D explicit safety priority precedes movement direction")
	var unload_plan: Dictionary = P2ChunkStreamingPlanner.plan(
		Vector2.ZERO, Vector2.ZERO, 10.0, 10.0, 15.0, 25.0, [],
		[
			{"chunk_key": {"x": 4, "z": 0}, "dirty": true},
			{"chunk_key": {"x": 5, "z": 0}, "authoritative_ownership": true},
			{"chunk_key": {"x": 1, "z": 0}}
		], [], [], 0, 2
	)
	_check(unload_plan.get("ok", false) and unload_plan["unload_blocked"].size() == 2 and unload_plan["retained"] == [{"x": 1, "z": 0}], "P2-D release hysteresis retains near chunks and blocks unsafe unloads")
	var presentation_curve := Curve.new()
	presentation_curve.clear_points()
	presentation_curve.add_point(Vector2(0.0, 0.0))
	presentation_curve.add_point(Vector2(1.0, 1.0))
	var time_sample: Dictionary = P2WorldTimeAdapter.sample(150, 100, presentation_curve)
	_check(time_sample.get("ok", false) and is_equal_approx(float(time_sample["day_phase"]), 0.5), "World time adapter derives normalized phase from explicit duration")
	_check(is_equal_approx(float(time_sample.get("presentation_value", -1.0)), presentation_curve.sample_baked(0.5)), "World time adapter samples only the caller-supplied presentation curve")
	_check(not P2WorldTimeAdapter.sample(-1, 100, presentation_curve).get("ok", true), "World time adapter rejects negative simulation time")
	_check(not P2WorldTimeAdapter.sample(0, 0, presentation_curve).get("ok", true), "World time adapter rejects missing day duration")
	_check(not P2WorldTimeAdapter.sample(0, 100, null).get("ok", true), "World time adapter rejects missing presentation curve")
	var prior_simulation_time: int = simulation_clock.simulation_time_usec
	simulation_clock.simulation_time_usec = 250_000_000
	var current_time_sample: Dictionary = P2WorldTimeAdapter.sample_current(100_000_000, presentation_curve)
	_check(current_time_sample.get("ok", false) and is_equal_approx(float(current_time_sample["day_phase"]), 0.5), "World time adapter reads the authoritative SimulationClock without owning a second clock")
	simulation_clock.simulation_time_usec = prior_simulation_time

	var macro: Dictionary = P2MacroWorld.generate_fixture_world("fixture-world", "00000000000000000000000000000001")
	var mismatched_world_store := P2WorldPersistence.new("different-world", macro)
	_check(mismatched_world_store.snapshot().is_empty(), "World snapshot rejects a persistence-store identity that differs from its authoritative macro world")
	var legacy_generator_catalog: Dictionary = P2MacroWorld.sample_fixture_catalog()
	var legacy_generator_macro: Dictionary = P2MacroWorld.generate(
		"legacy-generator-world", "00000000000000000000000000000001",
		"generator_legacy_v1", "catalog_v1", str(legacy_generator_catalog["catalog_version"]),
		legacy_generator_catalog["anchors"], legacy_generator_catalog["constraints"]
	)
	var legacy_generator_store := P2WorldPersistence.new("legacy-generator-world", legacy_generator_macro)
	var legacy_generator_snapshot: String = legacy_generator_store.snapshot()
	var legacy_generator_restore: Dictionary = P2WorldPersistence.restore_snapshot(legacy_generator_snapshot)
	_check(legacy_generator_restore.get("ok", false), "DB-19 restores an authoritative stored macro snapshot without requiring the current generator")
	_check(str(legacy_generator_restore["store"].macro_model["generator_version"]) == "generator_legacy_v1", "DB-19 preserves the stored generator provenance instead of silently regenerating")
	_check(str(legacy_generator_restore["store"].macro_model["canonical_model_hash"]) == str(legacy_generator_macro["canonical_model_hash"]), "DB-19 stored macro integrity survives restore")

	var unavailable_catalog_session: Dictionary = P2WorldSession.create_from_macro_model(legacy_generator_macro)
	var unavailable_catalog_snapshot: String = unavailable_catalog_session["session"].snapshot()
	var unavailable_catalog_restore: Dictionary = P2WorldSession.restore_snapshot(unavailable_catalog_snapshot)
	_check(not unavailable_catalog_restore.get("ok", true) and str(unavailable_catalog_restore.get("error", "")) == "CONTENT_CATALOG_VERSION_UNAVAILABLE", "DB-19 unavailable old catalog versions block restore without remapping")
	_check(unavailable_catalog_snapshot == unavailable_catalog_session["session"].snapshot(), "DB-19 incompatible restore preserves the original snapshot bytes")

	var key := {"x": 0, "z": 0}
	var descriptor: Dictionary = P2ChunkWorld.generate_chunk_descriptor(macro, key, 4.0, 4.0)
	var descriptor_again: Dictionary = P2ChunkWorld.generate_chunk_descriptor(macro, key, 4.0, 4.0)
	_check(descriptor.get("descriptor_hash", "") == descriptor_again.get("descriptor_hash", ""), "Chunk descriptor is deterministic")
	_check(P2ChunkWorld.validate_chunk_descriptor(descriptor).get("ok", false), "Chunk descriptor validates against its canonical hash")

	var surface_projection: Dictionary = P2ChunkWorld.project_district_surfaces([
		{"district_id": "district_inside", "family": "residential", "polygon": [[-10, -10], [10, -10], [10, 10], [-10, 10]]},
		{"district_id": "district_outside", "family": "industrial", "polygon": [[20, 20], [30, 20], [30, 30], [20, 30]]}
	], {"x": 0, "z": 0}, 4.0, 4.0)
	_check(surface_projection.get("ok", false) and surface_projection.get("surfaces", []).size() == 1 and is_equal_approx(float(surface_projection["surfaces"][0]["area"]), 16.0), "P2-D clips authored district surfaces to exact chunk bounds")
	var invalid_surface_projection: Dictionary = P2ChunkWorld.project_district_surfaces([
		{"district_id": "district_bad", "family": "residential", "polygon": [[0, 0], [NAN, 1], [1, 0]]}
	], {"x": 0, "z": 0}, 4.0, 4.0)
	_check(not invalid_surface_projection.get("ok", true), "P2-D rejects non-finite district surface geometry")

	var over_budget_streets: Array = []
	for street_index in range(P2ChunkScalePolicy.MAX_MATERIALIZED_NODES_PER_CHUNK + 1):
		over_budget_streets.append({
			"street_id": "budget_street_%03d" % street_index,
			"district_id": "district_budget",
			"source_road_id": "road_budget",
			"road_width": 0.5,
			"points": [[0.5, 0.5], [1.5, 0.5]]
		})
	var budget_descriptor: Dictionary = descriptor.duplicate(true)
	budget_descriptor["landmark_descriptors"] = []
	var budget_descriptor_base: Dictionary = budget_descriptor.duplicate(true)
	budget_descriptor_base.erase("descriptor_hash")
	budget_descriptor["descriptor_hash"] = P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(budget_descriptor_base).to_utf8_buffer())
	var over_budget_generation: Dictionary = {
		"local_street_generation_version": 2,
		"macro_model_hash": str(descriptor["macro_model_hash"]),
		"street_spacing": 1.0, "street_length": 1.0, "road_width": 0.5,
		"max_segments": 256, "local_streets": over_budget_streets
	}
	over_budget_generation["local_street_generation_hash"] = P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(over_budget_generation).to_utf8_buffer())
	var over_budget_materialization: Dictionary = P2ChunkMaterializer.materialize(budget_descriptor, 4.0, 0.2, {}, [], over_budget_generation)
	_check(not over_budget_materialization.get("ok", true) and str(over_budget_materialization.get("error", "")) == "CHUNK_SCENE_NODE_BUDGET_EXCEEDED", "P2-G chunk materializer enforces the per-chunk scene-node cap before instantiation")
	var authored_catalog: Dictionary = P2MacroWorld.sample_fixture_catalog()
	var authored_landmark := {"landmark_id": "landmark_municipal_hall", "district_id": "district_commercial", "archetype_id": "building.municipal_hall", "x": 8.0, "z": 1.5}
	var landmark_macro: Dictionary = P2MacroWorld.generate("landmark-world", "00000000000000000000000000000001", "macro_ref_v1", "catalog_v1", str(authored_catalog["catalog_version"]), authored_catalog["anchors"], authored_catalog["constraints"], "", [authored_landmark])
	_check(P2MacroWorld.validate_model(landmark_macro).get("ok", false), "Schema v2 accepts a valid authored landmark reference")
	var landmark_owner: Dictionary = P2ChunkWorld.generate_chunk_descriptor(landmark_macro, {"x": 2, "z": 0}, 4.0, 4.0)
	var landmark_non_owner: Dictionary = P2ChunkWorld.generate_chunk_descriptor(landmark_macro, {"x": 1, "z": 0}, 4.0, 4.0)
	_check(landmark_owner.get("landmark_descriptors", []).size() == 1 and landmark_non_owner.get("landmark_descriptors", []).is_empty(), "Landmark on an exact chunk boundary has one half-open owner")
	_check(landmark_owner["landmark_descriptors"][0] == {"landmark_id": "landmark_municipal_hall", "district_id": "district_commercial", "archetype_id": "building.municipal_hall", "position": [8.0, 1.5]}, "Landmark chunk materialization preserves stable identity, archetype and global position")
	var landmark_scene_root := Node3D.new()
	var landmark_scene := PackedScene.new()
	_check(landmark_scene.pack(landmark_scene_root) == OK, "Fixture landmark scene packs for explicit catalog binding")
	landmark_scene_root.free()
	var runtime_parent := Node3D.new()
	root.add_child(runtime_parent)
	var runtime_store := P2WorldPersistence.new("fixture-world", macro)
	var runtime_delta: Dictionary = P2ChunkWorld.empty_chunk_delta({"x": 0, "z": 0})
	runtime_delta["revision"] = 1
	runtime_delta["mutations"] = [{"mutation_id": "mutation_door_01", "mutation_type_id": "door_state", "state_schema_version": 1, "payload": {"open": true}}]
	runtime_delta["entity_records"] = [{"entity_id": "fixture_anchor_01", "entity_type_id": "fixture_anchor", "entity_schema_version": 1, "state_revision": 0}]
	runtime_delta["tombstones"] = ["removed_fixture_feature"]
	runtime_delta = P2ChunkWorld.seal_chunk_delta(runtime_delta)
	runtime_store.chunk_deltas["0,0"] = runtime_delta
	var chunk_runtime := P2ChunkSceneRuntime.new(runtime_store, runtime_parent, 2.0, 0.2)
	var runtime_activation: Dictionary = chunk_runtime.activate_chunk({"x": 0, "z": 0}, 4.0, 4.0)
	_check(runtime_activation.get("ok", false) and chunk_runtime.lifecycle.is_active({"x": 0, "z": 0}), "P2-D scene runtime joins persisted descriptor, lifecycle and SceneTree publication")
	if runtime_activation.get("ok", false):
		var runtime_node: Node3D = runtime_activation["node"]
		var runtime_mutations: Dictionary = runtime_node.get_meta("persistent_mutations_by_id", {})
		var runtime_entities: Dictionary = runtime_node.get_meta("persistent_entities_by_id", {})
		var runtime_tombstones: Array = runtime_node.get_meta("persistent_tombstones", [])
		_check(runtime_mutations.get("mutation_door_01", {}).get("payload", {}).get("open", false), "P2-D activation carries committed mutation payloads onto the published chunk root")
		_check(runtime_entities.has("fixture_anchor_01"), "P2-D activation carries chunk-local persistent entity records onto the published root")
		_check(runtime_tombstones == ["removed_fixture_feature"], "P2-D activation carries canonical tombstones onto the published root")
	if runtime_activation.get("ok", false):
		_check(chunk_runtime.release_chunk({"x": 0, "z": 0}, int(runtime_activation["token"])).get("ok", false), "P2-D scene runtime unloads a clean chunk through the lifecycle barrier")
		_check(not runtime_store.loaded_chunks.has("0,0") and chunk_runtime.lifecycle.state({"x": 0, "z": 0}) == "UNLOADED", "P2-D clean unload releases persistence and scene ownership together")
	var dirty_activation: Dictionary = chunk_runtime.activate_chunk({"x": 0, "z": 0}, 4.0, 4.0)
	if dirty_activation.get("ok", false):
		runtime_store.mark_chunk_dirty({"x": 0, "z": 0})
		_check(not chunk_runtime.release_chunk({"x": 0, "z": 0}, int(dirty_activation["token"])).get("ok", true), "P2-D scene runtime refuses to unload uncommitted chunk mutations")
		_check(chunk_runtime.lifecycle.is_active({"x": 0, "z": 0}), "Rejected dirty unload leaves the chunk active")
	runtime_parent.queue_free()

	var materialized := P2ChunkMaterializer.materialize(landmark_owner, 2.0, 0.2, {"building.municipal_hall": landmark_scene})
	_check(materialized.get("ok", false), "Validated chunk descriptors materialize into an isolated scene root")
	if materialized.get("ok", false):
		var materialized_root: Node3D = materialized["node"]
		var landmark_node: Node = materialized_root.get_node_or_null("Landmark_landmark_municipal_hall")
		_check(landmark_node is Node3D and (landmark_node as Node3D).position == Vector3(8.0, 0.0, 1.5), "Landmark scene uses the stable descriptor identity and authored world position")
		materialized_root.free()
	_check(not P2ChunkMaterializer.materialize(landmark_owner, 2.0, 0.2, {}).get("ok", true), "Missing landmark scene mapping fails before scene publication")
	_check(not P2ChunkMaterializer.materialize(landmark_owner, 0.0, 0.2, {"building.municipal_hall": landmark_scene}).get("ok", true), "Materializer requires explicit positive road dimensions")

	var district_candidate_sites: Array = [{
		"site_id": "site_municipal_hall",
		"district_id": "district_commercial",
		"family": "commercial",
		"position": [8.0, 1.5],
		"content_options": [{"id": "building.municipal_hall", "weight": 1}]
	}]
	var district_composition: Dictionary = P2DistrictComposer.compose(
		str(landmark_macro["world_seed"]), str(landmark_macro["generator_version"]),
		str(landmark_macro["content_catalog_version"]), "district_commercial", "commercial",
		district_candidate_sites
	)
	var projected_placements: Dictionary = P2ChunkWorld.project_district_placements([district_composition], {"x": 2, "z": 0}, 4.0, 4.0)
	var non_owner_placements: Dictionary = P2ChunkWorld.project_district_placements([district_composition], {"x": 1, "z": 0}, 4.0, 4.0)
	_check(projected_placements.get("ok", false) and projected_placements["placements"].size() == 1 and non_owner_placements.get("placements", []).is_empty(), "P2-C seeded district placements have one half-open chunk owner")
	var district_materialized := P2ChunkMaterializer.materialize(landmark_owner, 2.0, 0.2, {"building.municipal_hall": landmark_scene}, [district_composition])
	_check(district_materialized.get("ok", false), "P2-D materializer validates and instantiates P2-C district compositions")
	if district_materialized.get("ok", false):
		var placement_node: Node = district_materialized["node"].get_node_or_null("Placement_%s" % str(projected_placements["placements"][0]["placement_id"]))
		_check(placement_node is Node3D and str(placement_node.get_meta("stable_site_id", "")) == "site_municipal_hall", "Chunk scene preserves stable district placement identity and site metadata")
		district_materialized["node"].free()

	var district_runtime_store := P2WorldPersistence.new("landmark-world", landmark_macro)
	var district_runtime := P2ChunkSceneRuntime.new(district_runtime_store, runtime_parent, 2.0, 0.2, {"building.municipal_hall": landmark_scene})
	var district_runtime_activation: Dictionary = district_runtime.activate_chunk({"x": 2, "z": 0}, 4.0, 4.0, [district_composition])
	_check(district_runtime_activation.get("ok", false), "P2-D runtime activation accepts canonical P2-C district compositions")
	if district_runtime_activation.get("ok", false):
		var runtime_placement: Node = district_runtime_activation["node"].get_node_or_null("Placement_%s" % str(projected_placements["placements"][0]["placement_id"]))
		_check(runtime_placement is Node3D, "P2-C district placement survives the full chunk lifecycle bridge")
		_check(district_runtime.release_chunk({"x": 2, "z": 0}, int(district_runtime_activation["token"])).get("ok", false), "District-composed chunk releases through the existing persistence lifecycle")
	var invalid_landmark_macro: Dictionary = P2MacroWorld.generate("invalid-landmark-world", "00000000000000000000000000000001", "macro_ref_v1", "catalog_v1", str(authored_catalog["catalog_version"]), authored_catalog["anchors"], authored_catalog["constraints"], "", [{"landmark_id": "bad", "district_id": "missing", "archetype_id": "building.bad", "x": 0, "z": 0}])
	_check(invalid_landmark_macro.has("ok") and not invalid_landmark_macro.get("ok", true), "Landmarks with dangling district references fail closed")
	var feature_ids: Array = []
	for feature in descriptor["feature_descriptors"]:
		feature_ids.append(feature["feature_id"])
	_check(feature_ids == P2ChunkWorld._sorted_unique_strings(feature_ids), "Chunk feature IDs are stable, unique and canonically ordered")
	var left_descriptor: Dictionary = P2ChunkWorld.generate_chunk_descriptor(macro, {"x": -1, "z": 0}, 4.0, 4.0)
	var right_descriptor: Dictionary = P2ChunkWorld.generate_chunk_descriptor(macro, {"x": 0, "z": 0}, 4.0, 4.0)
	var left_connectors: Dictionary = {}
	for seam in left_descriptor["seam_connectors"]:
		left_connectors[seam["connector_id"]] = true
	var shared_seam: bool = false
	for seam in right_descriptor["seam_connectors"]:
		if left_connectors.has(seam["connector_id"]):
			shared_seam = true
	_check(shared_seam, "Neighboring chunks share stable road seam connector IDs")
	var tampered_descriptor: Dictionary = descriptor.duplicate(true)
	tampered_descriptor["generator_version"] = "tampered"
	_check(not P2ChunkWorld.validate_chunk_descriptor(tampered_descriptor).get("ok", true), "Descriptor tampering is rejected")
	var rehashed_bad_geometry: Dictionary = descriptor.duplicate(true)
	if not rehashed_bad_geometry["feature_descriptors"].is_empty():
		rehashed_bad_geometry["feature_descriptors"][0]["geometry"][0] = [9999.0, 9999.0]
		rehashed_bad_geometry.erase("descriptor_hash")
		rehashed_bad_geometry["descriptor_hash"] = P2ChunkWorld._sha256_hex(P2ChunkWorld._canonical_json(rehashed_bad_geometry).to_utf8_buffer())
		_check(not P2ChunkWorld.validate_chunk_descriptor(rehashed_bad_geometry).get("ok", true), "Rehashed road geometry outside its owning chunk is rejected semantically")

	var delta: Dictionary = P2ChunkWorld.empty_chunk_delta(key)
	_check(P2ChunkWorld.validate_chunk_delta(delta).get("ok", false), "Empty chunk delta is valid and integrity-sealed")
	var unsorted_delta: Dictionary = delta.duplicate(true)
	unsorted_delta["mutations"] = [
		{"mutation_id": "z", "mutation_type_id": "container", "state_schema_version": 1, "payload": {"opened": true}},
		{"mutation_id": "a", "mutation_type_id": "pickup", "state_schema_version": 1, "payload": {"collected": true}}
	]
	unsorted_delta["tombstones"] = ["z_entity", "a_entity"]
	var sealed_delta: Dictionary = P2ChunkWorld.seal_chunk_delta(unsorted_delta)
	_check(sealed_delta["mutations"][0]["mutation_id"] == "a" and sealed_delta["tombstones"] == ["a_entity", "z_entity"], "Delta records and tombstones are canonically ordered")
	var duplicate_delta: Dictionary = delta.duplicate(true)
	duplicate_delta["mutations"] = [
		{"mutation_id": "dup", "mutation_type_id": "container", "state_schema_version": 1, "payload": {}},
		{"mutation_id": "dup", "mutation_type_id": "container", "state_schema_version": 1, "payload": {}}
	]
	_check(not P2ChunkWorld.seal_chunk_delta(duplicate_delta).get("ok", true), "Duplicate mutation IDs are rejected")
	var tampered_delta: Dictionary = delta.duplicate(true)
	tampered_delta["revision"] = 1
	_check(not P2ChunkWorld.validate_chunk_delta(tampered_delta).get("ok", true), "Delta integrity detects payload mutation")
	var candidate: Dictionary = delta.duplicate(true)
	candidate["revision"] = 1
	candidate["last_simulation_time_usec"] = 100
	candidate = P2ChunkWorld.seal_chunk_delta(candidate)
	_check(P2ChunkWorld.commit_chunk_delta(delta, candidate, 0).get("revision", -1) == 1, "Delta compare-and-swap accepts the expected next revision")
	_check(not P2ChunkWorld.commit_chunk_delta(delta, candidate, 1).get("ok", true), "Delta compare-and-swap rejects stale expected revision")
	var effective: Dictionary = P2ChunkWorld.apply_chunk_delta(descriptor, sealed_delta)
	_check(effective.get("descriptor_hash", "") == descriptor["descriptor_hash"], "Delta application retains generated descriptor identity")
	_check(descriptor["feature_descriptors"] == effective["generated_features"], "Delta application never mutates immutable generated base")

	var entity_records := {
		"entity_a": {"world_id": "w", "entity_id": "entity_a", "entity_type_id": "zombie", "entity_schema_version": 1, "state_revision": 4, "position": [-0.1, 0.0, 0.0]}
	}
	var spatial_index: Dictionary = P2ChunkWorld.build_entity_spatial_index(entity_records, "w", 10.0, 10.0)
	_check(spatial_index.has("-1,0"), "World entity registry builds signed chunk spatial index")
	var moved: Dictionary = P2ChunkWorld.prepare_entity_move(entity_records, "w", "entity_a", 4, [10.1, 0.0, 0.0], 10.0, 10.0)
	_check(moved.get("ok", false) and moved["records"]["entity_a"]["state_revision"] == 5, "Cross-chunk movement increments canonical revision exactly once")
	_check(entity_records["entity_a"]["state_revision"] == 4 and moved["records"]["entity_a"]["owner_chunk"] == {"x": 1, "z": 0}, "Prepared movement is isolated and computes new owner")
	_check(not P2ChunkWorld.prepare_entity_move(entity_records, "w", "entity_a", 3, [20.0, 0.0, 0.0], 10.0, 10.0).get("ok", true), "Stale entity revision is rejected")

	var lifecycle := P2ChunkLifecycleCoordinator.new()
	var token: int = lifecycle.request_load(key)
	_check(token > 0 and lifecycle.state(key) == "QUEUED", "Chunk load receives a generation token")
	var stages := ["GENERATING_DATA", "VALIDATING_DATA", "INSTANTIATING", "APPLYING_PERSISTENT_DELTA", "ACTIVE"]
	var stages_ok: bool = true
	for stage in stages:
		stages_ok = stages_ok and lifecycle.transition(key, token, stage)
	_check(stages_ok and lifecycle.is_active(key), "Chunk activation requires ordered lifecycle stages")
	_check(not lifecycle.cancel_load(key, token), "Active chunk load cannot be cancelled as an unloaded request")
	_check(lifecycle.request_unload(key, token), "Active chunk begins quiescing before unload")
	_check(lifecycle.transition(key, token, "CAPTURING_DELTA") and lifecycle.transition(key, token, "SAVING"), "Chunk unload captures delta before save")
	_check(not lifecycle.cancel_load(key, token), "Chunk cannot be cancelled while saving")
	_check(lifecycle.rollback_unload(key, token) and lifecycle.is_active(key), "Failed chunk unload can roll back to the exact active lifecycle state")
	_check(lifecycle.request_unload(key, token) and lifecycle.transition(key, token, "CAPTURING_DELTA") and lifecycle.transition(key, token, "SAVING"), "Rolled-back chunk can retry its unload transaction")
	_check(lifecycle.transition(key, token, "UNLOADED"), "Chunk reaches UNLOADED only after save stage")

	var cancel_token: int = lifecycle.request_load({"x": 1, "z": 0})
	_check(lifecycle.cancel_load({"x": 1, "z": 0}, cancel_token), "Pre-activation load may be cancelled")
	_check(not lifecycle.transition({"x": 1, "z": 0}, cancel_token, "GENERATING_DATA"), "Stale generation token cannot publish after cancellation")

	var store := P2WorldPersistence.new("fixture-world", macro)
	var loaded: Dictionary = store.load_chunk(key, 4.0, 4.0)
	_check(loaded.has("descriptor_hash"), "World persistence store generates and registers an immutable chunk descriptor")

	var mismatched_descriptor_store := P2WorldPersistence.new("fixture-world", macro)
	mismatched_descriptor_store.load_chunk(key, 4.0, 4.0)
	mismatched_descriptor_store.chunk_descriptors["wrong-index"] = mismatched_descriptor_store.chunk_descriptors["0,0"].duplicate(true)
	_check(mismatched_descriptor_store.snapshot().is_empty(), "World snapshot rejects descriptor dictionary identity mismatch")
	var forged_descriptor_store := P2WorldPersistence.new("fixture-world", macro)
	forged_descriptor_store.load_chunk(key, 4.0, 4.0)
	var forged_descriptor: Dictionary = forged_descriptor_store.chunk_descriptors["0,0"].duplicate(true)
	forged_descriptor["content_catalog_version"] = "forged_catalog"
	forged_descriptor.erase("descriptor_hash")
	forged_descriptor["descriptor_hash"] = P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(forged_descriptor).to_utf8_buffer())
	forged_descriptor_store.chunk_descriptors["0,0"] = forged_descriptor
	_check(forged_descriptor_store.snapshot().is_empty(), "World snapshot rejects rehashed descriptors not derived from the macro model")
	_check(store.mark_chunk_dirty(key), "Loaded chunk can be marked dirty after an authoritative mutation")
	_check(not store.unload_chunk(key) and store.snapshot().is_empty(), "Dirty chunk blocks unload and application snapshot until delta commit")
	var persistent_delta: Dictionary = P2ChunkWorld.empty_chunk_delta(key)
	persistent_delta["revision"] = 1
	persistent_delta["mutations"] = [{"mutation_id": "container_01", "mutation_type_id": "container", "state_schema_version": 1, "payload": {"opened": true}}]
	persistent_delta = P2ChunkWorld.seal_chunk_delta(persistent_delta)
	_check(store.commit_delta(key, persistent_delta, 0).get("revision", -1) == 1, "World store commits chunk delta with expected revision")
	_check(store.unload_chunk(key), "Loaded chunk can unload after its delta has been committed")
	var reloaded: Dictionary = store.load_chunk(key, 4.0, 4.0)
	_check(reloaded["mutations_by_id"]["container_01"]["payload"]["opened"], "Chunk reload reapplies committed sparse delta")
	_check(not store.load_chunk(key, 8.0, 8.0).get("ok", true), "Stored descriptor rejects a changed chunk dimension policy")
	var event_record := {
		"event_id": "event_world_checkpoint",
		"event_type_namespace": "p2.world",
		"event_type_id": "world.maintenance",
		"event_schema_version": 1,
		"envelope_schema_version": P2WorldEventQueue.ENVELOPE_SCHEMA_VERSION,
		"producer_id": "p2.scheduler",
		"consumer_id": "p2.world.adapter",
		"created_at_sim_usec": 0,
		"due_at_sim_usec": 100,
		"scope": {"kind": "world", "world_id": "fixture-world"},
		"payload": {"operation": "checkpoint"},
		"status": "scheduled",
		"attempt_count": 0
	}
	var revision_before_event: int = store.snapshot_revision
	_check(store.schedule_event(event_record).get("ok", false), "World event queue accepts a validated event")
	_check(store.snapshot_revision == revision_before_event + 1, "World event mutation advances the aggregate snapshot revision")
	var malformed_aggregate_store := P2RegionAggregateStore.new("fixture-world")
	malformed_aggregate_store.aggregates[1] = {}
	_check(not malformed_aggregate_store.snapshot_records().get("ok", true), "Region aggregate snapshot rejects non-string identity keys before sorting")
	malformed_aggregate_store.aggregates.clear()
	malformed_aggregate_store.aggregates["malformed"] = "not-a-dictionary"
	_check(not malformed_aggregate_store.snapshot_records().get("ok", true), "Region aggregate snapshot rejects malformed live record types")

	var aggregate_base := {
		"world_id": "fixture-world",
		"domain_namespace": "p3.zombie_ecology",
		"region_id": "region_north",
		"aggregate_schema_version": 1,
		"revision": 1,
		"last_simulation_time_usec": 100,
		"payload": {"population_band": "opaque-domain-data"}
	}
	var aggregate_record: Dictionary = P2RegionAggregateStore.seal_aggregate(aggregate_base)
	_check(store.commit_region_aggregate(aggregate_record, 0).get("ok", false), "Domain-owned region aggregate commits at the expected revision")
	_check(store.get_region_aggregate("p3.zombie_ecology", "region_north").get("revision", -1) == 1, "Region aggregate is retrievable by stable domain and region identity")
	var stale_aggregate: Dictionary = P2RegionAggregateStore.seal_aggregate(aggregate_base.duplicate(true))
	_check(not store.commit_region_aggregate(stale_aggregate, 0).get("ok", true), "Region aggregate compare-and-swap rejects stale revision")
	var time_regression_base: Dictionary = aggregate_base.duplicate(true)
	time_regression_base["revision"] = 2
	time_regression_base["last_simulation_time_usec"] = 99
	var time_regression: Dictionary = P2RegionAggregateStore.seal_aggregate(time_regression_base)
	_check(not store.commit_region_aggregate(time_regression, 1).get("ok", true), "Region aggregate rejects simulation-time regression")
	var unknown_domain: Dictionary = aggregate_base.duplicate(true)
	unknown_domain["domain_namespace"] = "p9.unknown"
	unknown_domain["integrity_hash"] = ""
	_check(not P2RegionAggregateStore.validate_aggregate(P2RegionAggregateStore.seal_aggregate(unknown_domain), "fixture-world").get("ok", true), "Unknown region domain fails closed")
	var producer_aggregate_base: Dictionary = aggregate_base.duplicate(true)
	producer_aggregate_base["revision"] = 2
	producer_aggregate_base["last_simulation_time_usec"] = 200
	producer_aggregate_base["payload"] = {"population_band": "producer-committed"}
	var producer_aggregate: Dictionary = P2RegionAggregateStore.seal_aggregate(producer_aggregate_base)
	var region_event: Dictionary = event_record.duplicate(true)
	region_event["event_id"] = "region_transition_event"
	region_event["event_type_namespace"] = "p3.zombie_ecology"
	region_event["consumer_id"] = "p3.region.adapter"
	region_event["due_at_sim_usec"] = 200
	var producer_revision: int = store.snapshot_revision
	_check(store.commit_region_aggregate_and_event(producer_aggregate, 1, region_event).get("ok", false), "Region aggregate mutation and event outbox publish as one transaction")
	_check(store.snapshot_revision == producer_revision + 1, "Aggregate-plus-outbox transaction advances one world revision")
	var failed_outbox_revision: int = store.snapshot_revision
	var failed_outbox_candidate_base: Dictionary = producer_aggregate_base.duplicate(true)
	failed_outbox_candidate_base["revision"] = 3
	failed_outbox_candidate_base["last_simulation_time_usec"] = 300
	var failed_outbox_candidate: Dictionary = P2RegionAggregateStore.seal_aggregate(failed_outbox_candidate_base)
	_check(not store.commit_region_aggregate_and_event(failed_outbox_candidate, 2, region_event).get("ok", true), "Duplicate outbox event aborts staged aggregate mutation")
	_check(store.snapshot_revision == failed_outbox_revision and store.get_region_aggregate("p3.zombie_ecology", "region_north").get("revision", -1) == 2, "Failed producer transaction leaves aggregate and world revision unchanged")
	_check(store.mark_event_dispatched("region_transition_event").get("ok", false), "Region event enters dispatch state")
	var consumer_aggregate_base: Dictionary = producer_aggregate_base.duplicate(true)
	consumer_aggregate_base["revision"] = 3
	consumer_aggregate_base["last_simulation_time_usec"] = 300
	consumer_aggregate_base["payload"] = {"population_band": "consumer-committed"}
	var consumer_aggregate: Dictionary = P2RegionAggregateStore.seal_aggregate(consumer_aggregate_base)
	var consumer_revision: int = store.snapshot_revision
	_check(not store.commit_region_aggregate_and_receipt(consumer_aggregate, 2, "wrong.consumer", "region_transition_event", "invalid_resolution").get("ok", true), "Invalid inbox consumer aborts staged aggregate mutation")
	_check(store.snapshot_revision == consumer_revision and store.get_region_aggregate("p3.zombie_ecology", "region_north").get("revision", -1) == 2, "Failed consumer transaction preserves the prior aggregate revision")
	var consumer_commit: Dictionary = store.commit_region_aggregate_and_receipt(consumer_aggregate, 2, "p3.region.adapter", "region_transition_event", "region_resolution_1")
	_check(consumer_commit.get("ok", false) and consumer_commit["event"]["status"] == "resolved", "Region aggregate effect and inbox receipt commit together before event resolution")
	_check(store.snapshot_revision == consumer_revision + 1, "Aggregate-plus-inbox transaction advances one world revision")
	var distant_store := P2WorldPersistence.new("fixture-world", macro)
	var distant_event_a: Dictionary = event_record.duplicate(true)
	distant_event_a["event_id"] = "distant_event_a"
	distant_event_a["event_type_namespace"] = "p3.zombie_ecology"
	distant_event_a["consumer_id"] = "p3.region.adapter"
	distant_event_a["due_at_sim_usec"] = 100
	var distant_event_b: Dictionary = distant_event_a.duplicate(true)
	distant_event_b["event_id"] = "distant_event_b"
	distant_event_b["event_type_namespace"] = "p4.community"
	distant_event_b["consumer_id"] = "p4.region.adapter"
	distant_event_b["due_at_sim_usec"] = 200
	distant_store.schedule_event(distant_event_a)
	distant_store.schedule_event(distant_event_b)
	var distant_coordinator := P2DistantSimulationCoordinator.new(distant_store)
	var distant_handler := func(event: Dictionary) -> Dictionary:
		var aggregate_candidate := {
			"world_id": "fixture-world",
			"domain_namespace": "p3.zombie_ecology",
			"region_id": "region_distant",
			"aggregate_schema_version": 1,
			"revision": 1,
			"last_simulation_time_usec": int(event["due_at_sim_usec"]),
			"payload": {"last_event_id": str(event["event_id"])}
		}
		return {
			"ok": true,
			"aggregate": P2RegionAggregateStore.seal_aggregate(aggregate_candidate),
			"expected_revision": 0,
			"resolution_id": "resolution_" + str(event["event_id"])
		}
	_check(distant_coordinator.register_adapter("p3.region.adapter", distant_handler), "Distant coordinator registers an explicit domain adapter")
	var distant_pass_one: Dictionary = distant_coordinator.process_due_events(500, 1)
	_check(distant_pass_one.get("processed", []).has("distant_event_a") and distant_pass_one.get("deferred", []) == ["distant_event_b"], "Distant event processing respects explicit deterministic work budget")
	var distant_pass_two: Dictionary = distant_coordinator.process_due_events(500, 1)
	_check(distant_pass_two.get("quarantined", []).has("distant_event_b") and str(distant_store.event_queue.events["distant_event_b"]["status"]) == "quarantined", "Unknown required distant adapter is quarantined without discarding its event")
	_check(str(distant_store.event_queue.events["distant_event_a"]["status"]) == "resolved" and distant_store.get_region_aggregate("p3.zombie_ecology", "region_distant").get("revision", -1) == 1, "Distant event commits its aggregate and inbox receipt as one resolution")
	var stale_adapter_event: Dictionary = distant_event_a.duplicate(true)
	stale_adapter_event["event_id"] = "distant_event_stale_adapter"
	distant_store.schedule_event(stale_adapter_event)
	distant_coordinator.adapters["p3.region.adapter"] = Callable()
	var stale_adapter_pass: Dictionary = distant_coordinator.process_due_events(500, 1)
	_check(stale_adapter_pass.get("errors", []).size() == 1 and stale_adapter_pass["errors"][0].get("error_code", "") == "INVALID_DOMAIN_ADAPTER", "Invalidated adapter is reported before event dispatch")
	_check(str(distant_store.event_queue.events["distant_event_stale_adapter"]["status"]) == "scheduled" and int(distant_store.event_queue.events["distant_event_stale_adapter"]["attempt_count"]) == 0, "Invalidated adapter does not consume dispatch attempt or strand event in redelivery")

	var default_budget_store := P2WorldPersistence.new("fixture-world", macro)
	for event_index in range(P2DistantSimulationPolicy.MAX_EVENTS_PER_PASS + 1):
		var budget_event: Dictionary = event_record.duplicate(true)
		budget_event["event_id"] = "default_budget_event_%02d" % event_index
		budget_event["consumer_id"] = "unknown.default.consumer"
		budget_event["due_at_sim_usec"] = event_index
		default_budget_store.schedule_event(budget_event)
	var default_budget_coordinator := P2DistantSimulationCoordinator.new(default_budget_store)
	var default_event_pass: Dictionary = default_budget_coordinator.process_due_events_default(100)
	_check(default_event_pass.get("quarantined", []).size() == P2DistantSimulationPolicy.MAX_EVENTS_PER_PASS and default_event_pass.get("deferred", []).size() == 1, "P2-E default event processing is bounded to eight events per pass")
	var default_catchup_store := P2WorldPersistence.new("fixture-world", macro)
	var default_catchup_initial := P2RegionAggregateStore.seal_aggregate({
		"world_id": "fixture-world", "domain_namespace": "p3.zombie_ecology",
		"region_id": "region_default_catchup", "aggregate_schema_version": 1,
		"revision": 1, "last_simulation_time_usec": 0, "payload": {"ticks": 0}
	})
	default_catchup_store.commit_region_aggregate(default_catchup_initial, 0)
	var default_catchup_coordinator := P2DistantSimulationCoordinator.new(default_catchup_store)
	var default_catchup_handler: Callable = func(current: Dictionary, target_usec: int, budget: int) -> Dictionary:
		var steps: int = mini(budget, floori(float(target_usec - int(current["last_simulation_time_usec"])) / 100.0))
		var next_time: int = int(current["last_simulation_time_usec"]) + steps * 100
		var catchup_candidate := P2RegionAggregateStore.seal_aggregate({
			"world_id": "fixture-world", "domain_namespace": "p3.zombie_ecology",
			"region_id": "region_default_catchup", "aggregate_schema_version": 1,
			"revision": int(current["revision"]) + 1, "last_simulation_time_usec": next_time,
			"payload": {"ticks": int(current["payload"]["ticks"]) + steps}
		})
		return {"ok": true, "aggregate": catchup_candidate, "steps_processed": steps, "next_time_usec": next_time}
	default_catchup_coordinator.register_catch_up_adapter("p3.zombie_ecology", default_catchup_handler)
	var default_catchup_result: Dictionary = default_catchup_coordinator.reconcile_region_default("p3.zombie_ecology", "region_default_catchup", 1000)
	_check(default_catchup_result.get("ok", false) and int(default_catchup_result.get("steps_processed", 0)) == P2DistantSimulationPolicy.MAX_CATCH_UP_STEPS_PER_PASS and default_catchup_result.get("deferred", false), "P2-E default catch-up budget is four domain-owned steps per pass")

	var parity_active_store := P2WorldPersistence.new("fixture-world", macro)
	var parity_distant_store := P2WorldPersistence.new("fixture-world", macro)
	var parity_initial := P2RegionAggregateStore.seal_aggregate({
		"world_id": "fixture-world", "domain_namespace": "p3.zombie_ecology",
		"region_id": "region_parity_fixture", "aggregate_schema_version": 1,
		"revision": 1, "last_simulation_time_usec": 0, "payload": {"counter": 10}
	})
	parity_active_store.commit_region_aggregate(parity_initial, 0)
	parity_distant_store.commit_region_aggregate(parity_initial, 0)
	var parity_reducer: Callable = func(payload: Dictionary, reducer_delta: int) -> Dictionary:
		var result: Dictionary = payload.duplicate(true)
		result["counter"] = int(result.get("counter", 0)) + reducer_delta
		return result
	var parity_active_candidate := P2RegionAggregateStore.seal_aggregate({
		"world_id": "fixture-world", "domain_namespace": "p3.zombie_ecology",
		"region_id": "region_parity_fixture", "aggregate_schema_version": 1,
		"revision": 2, "last_simulation_time_usec": 100,
		"payload": parity_reducer.call(parity_initial["payload"], 3)
	})
	parity_active_store.commit_region_aggregate(parity_active_candidate, 1)
	var parity_event: Dictionary = event_record.duplicate(true)
	parity_event["event_id"] = "active_distant_parity_event"
	parity_event["event_type_namespace"] = "p3.zombie_ecology"
	parity_event["consumer_id"] = "p3.parity.fixture"
	parity_event["due_at_sim_usec"] = 100
	parity_event["payload"] = {"delta": 3}
	parity_distant_store.schedule_event(parity_event)
	var parity_coordinator := P2DistantSimulationCoordinator.new(parity_distant_store)
	var parity_handler: Callable = func(event: Dictionary) -> Dictionary:
		var current: Dictionary = parity_distant_store.get_region_aggregate("p3.zombie_ecology", "region_parity_fixture")
		var catchup_candidate := P2RegionAggregateStore.seal_aggregate({
			"world_id": "fixture-world", "domain_namespace": "p3.zombie_ecology",
			"region_id": "region_parity_fixture", "aggregate_schema_version": 1,
			"revision": int(current["revision"]) + 1,
			"last_simulation_time_usec": int(event["due_at_sim_usec"]),
			"payload": parity_reducer.call(current["payload"], int(event["payload"]["delta"]))
		})
		return {"ok": true, "aggregate": catchup_candidate, "expected_revision": int(current["revision"]), "resolution_id": "parity_resolution_1"}
	parity_coordinator.register_adapter("p3.parity.fixture", parity_handler)
	var parity_dispatch: Dictionary = parity_coordinator.process_due_events(100, 1)
	var active_parity_result: Dictionary = parity_active_store.get_region_aggregate("p3.zombie_ecology", "region_parity_fixture")
	var distant_parity_result: Dictionary = parity_distant_store.get_region_aggregate("p3.zombie_ecology", "region_parity_fixture")
	_check(parity_dispatch.get("processed", []).has("active_distant_parity_event") and P2MacroWorld._canonical_json(active_parity_result) == P2MacroWorld._canonical_json(distant_parity_result), "P2-E fixture reducer produces identical canonical outcomes in active and distant paths")
	var parity_snapshot: String = parity_distant_store.snapshot()
	var parity_restored: Dictionary = P2WorldPersistence.restore_snapshot(parity_snapshot)
	_check(parity_restored.get("ok", false) and parity_restored["store"].get_region_aggregate("p3.zombie_ecology", "region_parity_fixture").get("payload", {}).get("counter", -1) == 13 and str(parity_restored["store"].event_queue.events["active_distant_parity_event"]["status"]) == "resolved", "P2-E active/distant parity result and receipt survive the atomic v5 snapshot")

	var world_snapshot: String = store.snapshot()
	var restored_result: Dictionary = P2WorldPersistence.restore_snapshot(world_snapshot, "fixture-world", str(macro["canonical_model_hash"]))
	_check(restored_result.get("ok", false), "World persistence snapshot restores with matching world and macro identity")
	var restored_store: P2WorldPersistence = restored_result["store"]
	_check(restored_store.snapshot() == world_snapshot, "World snapshot round-trip preserves canonical bytes")
	_check(restored_store.event_queue.events.has("event_world_checkpoint"), "World snapshot preserves scheduled event state and replay identity")
	_check(restored_store.get_region_aggregate("p3.zombie_ecology", "region_north").get("revision", -1) == 3, "World snapshot preserves opaque region aggregate state")

	var manifest_store := P2WorldPersistence.new("fixture-world", macro)
	manifest_store.optional_records = {"future_record": {"schema_version": 7, "payload": {"value": "stable"}}}
	var manifest_snapshot: String = manifest_store.snapshot()
	var manifest_envelope: Dictionary = JSON.parse_string(manifest_snapshot)
	_check(manifest_envelope.get("record_manifest", {}).get("header", {}).get("record_count", 0) > 8, "World snapshot v5 contains a complete per-record manifest inventory")
	var manifest_restore: Dictionary = P2WorldPersistence.restore_snapshot(manifest_snapshot)
	_check(manifest_restore.get("ok", false) and manifest_restore["store"].optional_records == manifest_store.optional_records, "Unknown optional records survive snapshot restore unchanged")
	var tampered_manifest_snapshot: Dictionary = JSON.parse_string(manifest_snapshot)
	tampered_manifest_snapshot["optional_records"]["future_record"]["payload"]["value"] = "tampered"
	tampered_manifest_snapshot.erase("integrity_hash")
	tampered_manifest_snapshot["integrity_hash"] = P2WorldPersistence._sha256_hex(P2WorldPersistence._canonical_json(tampered_manifest_snapshot).to_utf8_buffer())
	var tampered_manifest_restore: Dictionary = P2WorldPersistence.restore_snapshot(P2WorldPersistence._canonical_json(tampered_manifest_snapshot))
	_check(not tampered_manifest_restore.get("ok", true) and tampered_manifest_restore.get("error", "") == "WORLD_RECORD_MANIFEST_MISMATCH", "Per-record manifest detects mutation even after outer envelope rehash")

	var missing_manifest_snapshot: Dictionary = JSON.parse_string(manifest_snapshot)
	var manifest_records: Array = missing_manifest_snapshot["record_manifest"]["records"]
	var retained_manifest_records: Array = []
	for record in manifest_records:
		if str(record["record_type"]) != "event_queue":
			retained_manifest_records.append(record)
	missing_manifest_snapshot["record_manifest"]["records"] = retained_manifest_records
	missing_manifest_snapshot["record_manifest"]["header"]["record_count"] = retained_manifest_records.size()
	var missing_root_payload := {"header": missing_manifest_snapshot["record_manifest"]["header"], "records": retained_manifest_records}
	missing_manifest_snapshot["record_manifest"]["manifest_root"] = P2WorldPersistence._sha256_hex(P2WorldPersistence._canonical_json(missing_root_payload).to_utf8_buffer())
	missing_manifest_snapshot.erase("integrity_hash")
	missing_manifest_snapshot["integrity_hash"] = P2WorldPersistence._sha256_hex(P2WorldPersistence._canonical_json(missing_manifest_snapshot).to_utf8_buffer())
	var missing_manifest_restore: Dictionary = P2WorldPersistence.restore_snapshot(P2WorldPersistence._canonical_json(missing_manifest_snapshot))
	_check(not missing_manifest_restore.get("ok", true) and missing_manifest_restore.get("error", "") == "WORLD_RECORD_MANIFEST_MISMATCH", "Record manifest rejects missing required inventory types even after root and envelope rehash")
	var manifest_order_left := P2WorldPersistence.new("fixture-world", macro)
	var manifest_order_right := P2WorldPersistence.new("fixture-world", macro)
	manifest_order_left.optional_records = {"future_z": {"schema_version": 9, "payload": {"z": 1}}, "future_a": {"schema_version": 3, "payload": {"a": 2}}}
	manifest_order_right.optional_records = {"future_a": {"schema_version": 3, "payload": {"a": 2}}, "future_z": {"schema_version": 9, "payload": {"z": 1}}}
	_check(manifest_order_left.snapshot() == manifest_order_right.snapshot(), "Record manifest order is canonical across dictionary insertion order")
	var invalid_optional_store := P2WorldPersistence.new("fixture-world", macro)
	invalid_optional_store.optional_records = {"future_record": {"schema_version": "seven", "payload": {}}}
	_check(invalid_optional_store.snapshot().is_empty(), "Optional records without an explicit integer schema version fail closed")

	var legacy_region_records: Array = []
	for district_index in range(macro["districts"].size()):
		var district_record: Dictionary = macro["districts"][district_index]
		var center_x: float = float(district_index) * 120.0
		legacy_region_records.append({
			"district_id": str(district_record["district_id"]),
			"family": str(district_record["family"]),
			"polygon": [[center_x - 56.0, -56.0], [center_x + 56.0, -56.0], [center_x + 56.0, 56.0], [center_x - 56.0, 56.0]]
		})
	var legacy_region_catalog: Dictionary = {
		"catalog_version": "district_regions_v1",
		"content_catalog_version": str(macro.get("content_catalog_version", "")),
		"frontage_spacing": 12.0, "road_half_width": 2.5, "setback": 2.0,
		"max_candidate_sites": 512, "regions": legacy_region_records
	}
	legacy_region_catalog["canonical_catalog_hash"] = P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(legacy_region_catalog).to_utf8_buffer())
	var legacy_region_store := P2WorldPersistence.new("fixture-world", macro, legacy_region_catalog)
	var legacy_region_restore: Dictionary = P2WorldPersistence.restore_snapshot(legacy_region_store.snapshot())
	var migrated_region_catalog: Dictionary = {}
	if legacy_region_restore.get("ok", false):
		migrated_region_catalog = legacy_region_restore["store"].district_region_catalog
	_check(legacy_region_restore.get("ok", false) and migrated_region_catalog.get("catalog_version", "") == "district_regions_v2" and int(migrated_region_catalog.get("max_candidate_sites", 0)) == 2048, "P2-A migrates verified district region v1 catalog to explicit v2 parcel/street policy")
	_check(migrated_region_catalog.get("regions", []).size() == legacy_region_records.size() and is_equal_approx(float(migrated_region_catalog.get("local_street_spacing", 0.0)), 36.0), "District region migration preserves authored polygons and adds deterministic v2 defaults")
	_check(not P2WorldPersistence.restore_snapshot(world_snapshot + "\n").get("ok", true), "Noncanonical world snapshot framing is rejected")
	var semantic_store := P2WorldPersistence.new("fixture-world", macro)
	semantic_store.load_chunk({"x": 0, "z": 0}, 4.0, 4.0)
	var semantic_snapshot: String = semantic_store.snapshot()
	var forged_snapshot: Dictionary = P2RawJson.restore_numeric_types(JSON.parse_string(semantic_snapshot), semantic_snapshot)
	var forged_snapshot_descriptor: Dictionary = forged_snapshot["chunk_descriptors"][0]
	forged_snapshot_descriptor["district_refs"].append("forged_district")
	forged_snapshot_descriptor.erase("descriptor_hash")
	forged_snapshot_descriptor["descriptor_hash"] = P2WorldPersistence._sha256_hex(P2WorldPersistence._canonical_json(forged_snapshot_descriptor).to_utf8_buffer())
	forged_snapshot.erase("integrity_hash")
	forged_snapshot["record_manifest"] = P2WorldPersistence._build_record_manifest(forged_snapshot)
	forged_snapshot["integrity_hash"] = P2WorldPersistence._sha256_hex(P2WorldPersistence._canonical_json(forged_snapshot).to_utf8_buffer())
	var forged_restore: Dictionary = P2WorldPersistence.restore_snapshot(P2WorldPersistence._canonical_json(forged_snapshot))
	_check(str(forged_restore.get("error", "")) == "STORED_CHUNK_DESCRIPTOR_MACRO_MISMATCH", "World restore rejects a rehashed descriptor that is not derived from its stored macro")
	var legacy_v2_world: Dictionary = P2RawJson.restore_numeric_types(JSON.parse_string(world_snapshot), world_snapshot)
	legacy_v2_world["snapshot_schema_version"] = 2
	legacy_v2_world.erase("region_aggregates")
	legacy_v2_world.erase("district_region_catalog")
	legacy_v2_world.erase("optional_records")
	legacy_v2_world.erase("record_manifest")
	legacy_v2_world.erase("integrity_hash")
	legacy_v2_world["integrity_hash"] = P2WorldPersistence._sha256_hex(P2WorldPersistence._canonical_json(legacy_v2_world).to_utf8_buffer())
	var migrated_v2_world: Dictionary = P2WorldPersistence.restore_snapshot(P2WorldPersistence._canonical_json(legacy_v2_world))
	_check(migrated_v2_world.get("ok", false) and migrated_v2_world["store"].event_queue.events.has("event_world_checkpoint"), "World snapshot v2 migration preserves its event queue")
	_check(migrated_v2_world.get("ok", false) and migrated_v2_world["store"].region_aggregate_store.aggregates.is_empty(), "World snapshot v2 migration initializes empty region aggregates")
	_check(migrated_v2_world.get("ok", false) and int(JSON.parse_string(migrated_v2_world["store"].snapshot())["snapshot_schema_version"]) == 5, "World snapshot v2 migrates to schema v5")

	var legacy_v3_world: Dictionary = P2RawJson.restore_numeric_types(JSON.parse_string(world_snapshot), world_snapshot)
	legacy_v3_world["snapshot_schema_version"] = 3
	legacy_v3_world.erase("district_region_catalog")
	legacy_v3_world.erase("optional_records")
	legacy_v3_world.erase("record_manifest")
	legacy_v3_world.erase("integrity_hash")
	legacy_v3_world["integrity_hash"] = P2WorldPersistence._sha256_hex(P2WorldPersistence._canonical_json(legacy_v3_world).to_utf8_buffer())
	var migrated_v3_world: Dictionary = P2WorldPersistence.restore_snapshot(P2WorldPersistence._canonical_json(legacy_v3_world))
	_check(migrated_v3_world.get("ok", false) and migrated_v3_world["store"].district_region_catalog.is_empty() and int(JSON.parse_string(migrated_v3_world["store"].snapshot())["snapshot_schema_version"]) == 5, "World snapshot v3 migrates to schema v5 with an empty optional region catalog")
	var legacy_world: Dictionary = P2RawJson.restore_numeric_types(JSON.parse_string(world_snapshot), world_snapshot)
	var legacy_macro_raw: String = str(legacy_world["macro_snapshot"])
	var legacy_macro_envelope: Dictionary = P2RawJson.restore_numeric_types(JSON.parse_string(legacy_macro_raw), legacy_macro_raw)
	var legacy_macro_model: Dictionary = legacy_macro_envelope["model"]
	legacy_macro_model["macro_schema_version"] = 1
	legacy_macro_model.erase("canonical_model_hash")
	legacy_macro_model["canonical_model_hash"] = P2MacroWorld._sha256_hex(P2MacroWorld._canonical_json(legacy_macro_model).to_utf8_buffer())
	legacy_macro_envelope["macro_schema_version"] = 1
	legacy_world["snapshot_schema_version"] = 1
	legacy_world.erase("event_queue")
	legacy_world.erase("region_aggregates")
	legacy_world.erase("district_region_catalog")
	legacy_world.erase("optional_records")
	legacy_world.erase("record_manifest")
	legacy_world["macro_snapshot"] = P2MacroWorld._canonical_json(legacy_macro_envelope)
	legacy_world["macro_model_hash"] = str(legacy_macro_model["canonical_model_hash"])
	for legacy_descriptor in legacy_world["chunk_descriptors"]:
		legacy_descriptor.erase("landmark_descriptors")
		legacy_descriptor.erase("descriptor_hash")
		legacy_descriptor["descriptor_hash"] = P2ChunkWorld._sha256_hex(P2ChunkWorld._canonical_json(legacy_descriptor).to_utf8_buffer())
	legacy_world.erase("integrity_hash")
	legacy_world["integrity_hash"] = P2WorldPersistence._sha256_hex(P2WorldPersistence._canonical_json(legacy_world).to_utf8_buffer())
	var legacy_snapshot_raw_diag: String = P2WorldPersistence._canonical_json(legacy_world)
	var legacy_descriptor_collection_raw_diag: String = P2RawJson.object_member(legacy_snapshot_raw_diag, "chunk_descriptors")
	var legacy_descriptor_items_raw_diag: Array = P2RawJson.array_items(legacy_descriptor_collection_raw_diag)
	print("CHUNK_V1_RAW_COLLECTION_DIAG=" + P2MacroWorld._canonical_json({"collection_found": not legacy_descriptor_collection_raw_diag.is_empty(), "items": legacy_descriptor_items_raw_diag.size(), "parsed_items": legacy_world["chunk_descriptors"].size()}))
	for legacy_descriptor_diag in legacy_world["chunk_descriptors"]:
		var legacy_stable_key_diag: String = P2WorldPersistence._canonical_json(legacy_descriptor_diag.get("chunk_key", {}))
		var legacy_raw_record_diag: String = P2WorldPersistence._raw_manifest_record_value("chunk_descriptors", legacy_stable_key_diag, legacy_world, legacy_snapshot_raw_diag)
		var legacy_hash_probe_diag: Dictionary = legacy_descriptor_diag.duplicate(true)
		var legacy_hash_ok_diag: bool = P2WorldPersistence._refresh_raw_hashed_record(legacy_hash_probe_diag, legacy_raw_record_diag, "descriptor_hash")
		print("CHUNK_V1_RAW_RECORD_DIAG=" + P2MacroWorld._canonical_json({"stable_key": legacy_stable_key_diag, "raw_found": not legacy_raw_record_diag.is_empty(), "raw_length": legacy_raw_record_diag.length(), "hash_refresh_ok": legacy_hash_ok_diag, "raw_key": P2RawJson.object_member(legacy_raw_record_diag, "chunk_key")}))
		print("CHUNK_V1_DESCRIPTOR_DIAG=" + P2MacroWorld._canonical_json(P2ChunkWorld.validate_chunk_descriptor(legacy_descriptor_diag)))
	var migrated_world: Dictionary = P2WorldPersistence.restore_snapshot(legacy_snapshot_raw_diag)
	print("CHUNK_V1_MIGRATION_DIAG=" + P2MacroWorld._canonical_json(migrated_world))
	_check(migrated_world.get("ok", false), "Legacy v1 world snapshot migrates with descriptor and integrity hashes rebuilt")
	_check(migrated_world.get("ok", false) and migrated_world["store"].event_queue.events.is_empty(), "Legacy world snapshot migrates with an explicit empty event queue")
	_check(migrated_world.get("ok", false) and migrated_world["store"].region_aggregate_store.aggregates.is_empty(), "Legacy world snapshot migrates with an empty domain aggregate registry")
	_check(migrated_world.get("ok", false) and int(JSON.parse_string(migrated_world["store"].snapshot())["snapshot_schema_version"]) == 5, "Migrated world snapshot upgrades to schema v5")
	_check(migrated_world.get("ok", false) and migrated_world["store"].snapshot().contains('"macro_schema_version":2'), "Migrated world reserializes as macro schema v2")
	_check(not P2WorldPersistence.restore_snapshot(world_snapshot, "another-world").get("ok", true), "World snapshot rejects a mismatched world identity")

	# Coordinator-owned world persistence is prepared without publishing, then committed
	# under the same restore barrier and recoverable by restoring the prior store reference.
	var invalid_macro: Dictionary = macro.duplicate(true)
	invalid_macro["world_id"] = "tampered-world"
	_check(not P2WorldSession.create_from_macro_model(invalid_macro).get("ok", true), "World session factory rejects a macro model with a broken canonical identity")
	var landmark_catalog: Dictionary = P2MacroWorld.sample_fixture_catalog()
	var session_landmark := {"landmark_id": "session_landmark", "district_id": "district_commercial", "archetype_id": "building.municipal_hall", "x": 8.0, "z": 1.5}
	var landmark_session_model: Dictionary = P2MacroWorld.generate("landmark-session-world", "00000000000000000000000000000001", "macro_ref_v1", "catalog_v1", str(landmark_catalog["catalog_version"]), landmark_catalog["anchors"], landmark_catalog["constraints"], "", [session_landmark])
	_check(not P2WorldSession.create_from_macro_model(landmark_session_model).get("ok", true), "World session factory refuses landmarks without an explicit content catalog")
	var bypass_session := P2WorldSession.new(landmark_session_model, P2WorldPersistence.new("landmark-session-world", landmark_session_model))
	_check(not bypass_session.is_valid(), "World session validity cannot bypass explicit landmark catalog resolution")
	_check(P2WorldSession.create_from_macro_model(landmark_session_model, "catalog_v1", ["building.municipal_hall"]).get("ok", false), "World session factory accepts landmarks only after archetype resolution")
	_check(not world_session_coordinator.create_and_attach_world_session(landmark_session_model).get("ok", true), "World coordinator refuses unresolved landmark archetypes")
	var resolved_landmark_session: Dictionary = world_session_coordinator.create_and_attach_world_session(landmark_session_model, "catalog_v1", ["building.municipal_hall"])
	_check(resolved_landmark_session.get("ok", false), "World coordinator forwards catalog resolution before publishing a landmark session")
	_check(world_session_coordinator.clear_active_world_session(), "Catalog-resolved test session can be detached cleanly")
	var startup_catalog: Dictionary = P2MacroWorld.sample_fixture_catalog()
	var retained_landmark: Dictionary = {"landmark_id": "landmark_retained_market", "district_id": "district_commercial", "archetype_id": "placeholder.commercial.v1", "x": 8.0, "z": 1.5}
	startup_catalog["landmarks"] = [retained_landmark]
	var startup_preview: Dictionary = P2MacroWorld.generate("catalog-startup-world", "00000000000000000000000000000001", "macro_ref_v1", "placeholder_content_v1", str(startup_catalog["catalog_version"]), startup_catalog["anchors"], startup_catalog["constraints"], "", startup_catalog["landmarks"])
	startup_catalog["canonical_catalog_hash"] = str(startup_preview["authored_catalog_hash"])
	var startup_content_catalog: Dictionary = P2PlaceholderContentCatalog.content_catalog()
	var startup_session_result: Dictionary = world_session_coordinator.create_and_attach_from_authored_catalog("catalog-startup-world", "00000000000000000000000000000001", "macro_ref_v1", startup_catalog, startup_content_catalog)
	_check(startup_session_result.get("ok", false) and startup_session_result["session"].is_valid(), "Authored catalog startup path resolves content and creates a coherent world session")
	var landmark_session_snapshot: String = startup_session_result["session"].snapshot()
	_check(P2WorldSession.restore_snapshot(landmark_session_snapshot).get("ok", false), "DB-19 restore resolves the exact retained content catalog version")
	_check(not P2WorldSession.restore_snapshot(landmark_session_snapshot, "wrong_catalog", ["placeholder.commercial.v1"]).get("ok", true), "DB-19 landmark restore rejects a catalog version mismatch")
	_check(P2WorldSession.restore_snapshot(landmark_session_snapshot, "placeholder_content_v1", P2PlaceholderContentCatalog.archetype_ids()).get("ok", false), "DB-19 landmark restore accepts only the exact retained archetype set")
	_check(not world_session_coordinator.create_and_attach_world_session(macro).get("ok", true), "Coordinator rejects a second active world session")
	_check(world_session_coordinator.clear_active_world_session(), "Authored-catalog startup test session can be detached")

	# Load after the project autoloads are initialized; preloading this scene adapter
	# compiles its autoload references too early in --script SceneTree fixtures.
	var startup_bootstrap_script: Script = load("res://scripts/p2_startup_bootstrap.gd") as Script
	_check(startup_bootstrap_script != null, "P2 startup bootstrap script loads after autoload initialization")
	var six_world_result: Dictionary = {"ok": false, "error": "STARTUP_BOOTSTRAP_SCRIPT_UNAVAILABLE"}
	if startup_bootstrap_script != null:
		var authored_bootstrap: Node = startup_bootstrap_script.new()
		six_world_result = authored_bootstrap.call("create_authored_sample_world")
	_check(six_world_result.get("ok", false), "P2-B explicit startup entry point creates the six-district authored world")
	if six_world_result.get("ok", false):
		var six_world_session: P2WorldSession = six_world_result["session"]
		var six_world_content: Dictionary = six_world_session.compose_district_content()
		_check(six_world_content.get("ok", false) and six_world_content["world_composition"].get("district_compositions", []).size() == 6, "P2-C world session derives all six districts from its persisted authored region catalog")
		var six_world_snapshot: String = six_world_session.snapshot()
		var six_world_restore: Dictionary = P2WorldSession.restore_snapshot(six_world_snapshot)
		_check(six_world_restore.get("ok", false), "P2-A schema v5 restores the exact authored district region catalog")
		if six_world_restore.get("ok", false):
			var restored_six_session: P2WorldSession = six_world_restore["session"]
			var restored_six_content: Dictionary = restored_six_session.compose_district_content()
			_check(restored_six_content.get("ok", false) and str(restored_six_content["world_composition"]["world_composition_hash"]) == str(six_world_content["world_composition"]["world_composition_hash"]), "P2-C district composition regenerates byte-identically after world restore")
			_check(str(restored_six_session.persistence.district_region_catalog.get("canonical_catalog_hash", "")) == str(six_world_session.persistence.district_region_catalog.get("canonical_catalog_hash", "")), "P2-A schema v5 preserves the exact region catalog version and hash")

			var first_local_street: Dictionary = six_world_content["site_generation"]["local_street_generation"]["local_streets"][0]
			var street_points: Array = first_local_street["points"]
			var street_midpoint := Vector2(
				(float(street_points[0][0]) + float(street_points[1][0])) * 0.5,
				(float(street_points[0][1]) + float(street_points[1][1])) * 0.5
			)
			var street_chunk_key: Dictionary = P2ChunkWorld.chunk_key_for_position(street_midpoint.x, street_midpoint.y, 40.0, 40.0)["key"]
			var retained_content_catalog: Dictionary = P2PlaceholderContentCatalog.content_catalog()
			var six_runtime := P2ChunkSceneRuntime.new(six_world_session.persistence, runtime_parent, 2.0, 0.2, retained_content_catalog["archetype_scenes"])
			var six_runtime_activation: Dictionary = six_runtime.activate_chunk(
				street_chunk_key, 40.0, 40.0, [], {}, six_world_content
			)
			_check(six_runtime_activation.get("ok", false), "P2-D runtime materializes persisted district placements and validated local streets")
			if six_runtime_activation.get("ok", false):
				var local_street_nodes: Array = []
				for child in six_runtime_activation["node"].get_children():
					if str(child.name).begins_with("LocalStreet_"):
						local_street_nodes.append(child)
				_check(not local_street_nodes.is_empty(), "P2-D chunk scene contains clipped secondary local-street meshes")
				var district_surface_nodes: Array = []
				for child in six_runtime_activation["node"].get_children():
					if str(child.name).begins_with("DistrictSurface_"):
						district_surface_nodes.append(child)
				_check(not district_surface_nodes.is_empty() and district_surface_nodes[0].mesh.get_surface_count() == 1, "P2-D materializes clipped district-family placeholder surface meshes")
				_check(six_runtime.release_chunk(street_chunk_key, int(six_runtime_activation["token"])).get("ok", false), "P2-D local-street chunk releases through the persistence lifecycle")

				six_runtime.set_district_content(six_world_content)
				var near_candidates: Array = P2ChunkScalePolicy.candidate_keys(Vector2(-120.0, 0.0))
				var near_stream: Dictionary = six_runtime.update_streaming(Vector2(-120.0, 0.0), Vector2.ZERO, near_candidates)
				_check(near_stream.get("ok", false) and near_stream.get("loaded", []).size() <= P2ChunkScalePolicy.MAX_LOADS_PER_PASS and not near_stream.get("loaded", []).is_empty(), "P2-D runtime activates chunks through the bounded hysteresis planner")
				_check(near_stream.get("plan", {}).get("load_deferred", []).size() > 0, "P2-D planner defers excess chunk loads instead of creating an unbounded activation burst")
				var far_candidates: Array = P2ChunkScalePolicy.candidate_keys(Vector2(1000.0, 1000.0))
				var far_stream: Dictionary = six_runtime.update_streaming(Vector2(1000.0, 1000.0), Vector2.ZERO, far_candidates)
				_check(far_stream.get("ok", false) and far_stream.get("unloaded", []).size() <= P2ChunkScalePolicy.MAX_UNLOADS_PER_PASS and far_stream.get("loaded", []).size() <= P2ChunkScalePolicy.MAX_LOADS_PER_PASS, "P2-D runtime bounds both unload and load work while moving across the world")

				var isolated_store := P2WorldPersistence.new(six_world_session.world_id, six_world_session.persistence.macro_model, six_world_session.persistence.district_region_catalog)
				var isolated_runtime := P2ChunkSceneRuntime.new(isolated_store, runtime_parent, 2.0, 0.2, retained_content_catalog["archetype_scenes"])
				var player_chunk_activation: Dictionary = isolated_runtime.activate_chunk({"x": 0, "z": 0}, 40.0, 40.0, [], {}, six_world_content)
				_check(player_chunk_activation.get("ok", false), "Failure-isolation fixture activates the player-owned chunk")
				if player_chunk_activation.get("ok", false):
					var isolated_identity: String = "1,0"
					isolated_store.chunk_deltas[isolated_identity] = {}
					var isolated_pass: Dictionary = isolated_runtime.update_streaming(Vector2.ZERO, Vector2.ZERO, [{"x": 0, "z": 0}, {"x": 1, "z": 0}])
					_check(isolated_pass.get("ready", false) and isolated_pass.get("ok", false), "A failed non-player chunk does not close readiness for the active player chunk")
					_check(isolated_pass.get("degraded", false) and isolated_pass.get("failures", []).size() == 1 and isolated_pass.get("critical_failures", []).is_empty(), "Non-critical chunk failure is reported separately from critical readiness")
					isolated_store.chunk_deltas.erase(isolated_identity)
					var retry_pass: Dictionary = isolated_runtime.update_streaming(Vector2.ZERO, Vector2.ZERO, [{"x": 0, "z": 0}, {"x": 1, "z": 0}])
					_check(retry_pass.get("ready", false) and retry_pass.get("loaded", []).size() == 1 and retry_pass.get("failures", []).is_empty(), "A failed chunk can be retried independently without disturbing the player chunk")
					var isolated_player_record: Dictionary = isolated_runtime.active_nodes.get("0,0", {})
					isolated_runtime.release_chunk({"x": 0, "z": 0}, int(isolated_player_record.get("token", 0)))
					var isolated_neighbor_record: Dictionary = isolated_runtime.active_nodes.get("1,0", {})
					isolated_runtime.release_chunk({"x": 1, "z": 0}, int(isolated_neighbor_record.get("token", 0)))

				var cap_runtime := P2ChunkSceneRuntime.new(six_world_session.persistence, runtime_parent, 2.0, 0.2, retained_content_catalog["archetype_scenes"])
				for x_offset in range(-2, 3):
					for z_offset in range(-2, 3):
						if x_offset == 0 and z_offset == 0:
							continue
						var fake_key := {"x": x_offset, "z": z_offset}
						cap_runtime.active_nodes["%d,%d" % [x_offset, z_offset]] = {"node": Node3D.new(), "token": 1, "chunk_key": fake_key}
				var cap_stream: Dictionary = cap_runtime.update_streaming(Vector2.ZERO, Vector2.ZERO, P2ChunkScalePolicy.candidate_keys(Vector2.ZERO))
				_check(cap_stream.get("active_chunk_count", -1) == P2ChunkScalePolicy.MAX_ACTIVE_CHUNKS and cap_stream.get("capacity_deferred", []).size() == 1, "P2-G active chunk cap prevents transient oversubscription and defers excess loads")
				for fake_record in cap_runtime.active_nodes.values():
					(fake_record["node"] as Node3D).free()
		_check(world_session_coordinator.clear_active_world_session(), "Six-district authored startup session detaches cleanly")
	var coordinator_catalog: Dictionary = P2MacroWorld.sample_fixture_catalog()
	var coordinator_macro: Dictionary = P2MacroWorld.generate(
		"fixture-world", "00000000000000000000000000000001", "macro_ref_v1",
		P2PlaceholderContentCatalog.catalog_version(), str(coordinator_catalog["catalog_version"]),
		coordinator_catalog["anchors"], coordinator_catalog["constraints"]
	)
	var prior_session_result: Dictionary = world_session_coordinator.create_and_attach_world_session(coordinator_macro)
	_check(prior_session_result.get("ok", false), "Coordinator creates and attaches a coherent session from a validated macro model")
	var prior_world_session: P2WorldSession = prior_session_result["session"]
	_check(world_session_coordinator.get_active_world_session() == prior_world_session, "Coordinator exposes the single active world-session owner")

	var catch_up_initial: Dictionary = P2RegionAggregateStore.seal_aggregate({
		"world_id": prior_world_session.world_id,
		"domain_namespace": "p3.zombie_ecology",
		"region_id": "region_catchup_fixture",
		"aggregate_schema_version": 1,
		"revision": 1,
		"last_simulation_time_usec": 0,
		"payload": {"ticks": 0}
	})
	_check(prior_world_session.persistence.commit_region_aggregate(catch_up_initial, 0).get("ok", false), "P2-E catch-up fixture registers an opaque domain aggregate")
	var catch_up_handler: Callable = func(current: Dictionary, target_usec: int, budget: int) -> Dictionary:
		var steps: int = mini(budget, floori(float(target_usec - int(current["last_simulation_time_usec"])) / 1000000.0))
		var next_time: int = int(current["last_simulation_time_usec"]) + steps * 1000000
		var aggregate_candidate: Dictionary = current.duplicate(true)
		aggregate_candidate["revision"] = int(aggregate_candidate["revision"]) + 1
		aggregate_candidate["last_simulation_time_usec"] = next_time
		aggregate_candidate["payload"]["ticks"] = int(aggregate_candidate["payload"]["ticks"]) + steps
		return {"ok": true, "aggregate": P2RegionAggregateStore.seal_aggregate(aggregate_candidate), "steps_processed": steps, "next_time_usec": next_time}
	_check(prior_world_session.register_distant_catch_up_adapter("p3.zombie_ecology", catch_up_handler), "P2-E registers a domain-owned bounded catch-up adapter")
	_check(str(world_session_coordinator.process_distant_world_events(0, 0).get("error", "")) == "DISTANT_SIMULATION_REQUIRES_FIXED_STEP", "Distant event dispatch rejects calls outside the authoritative SimulationClock step")
	_check(str(world_session_coordinator.reconcile_distant_world_region("p3.zombie_ecology", "region_catchup_fixture", 5000000, 1).get("error", "")) == "DISTANT_SIMULATION_REQUIRES_FIXED_STEP", "Distant region reconciliation rejects calls outside the authoritative SimulationClock step")
	_check(str(prior_world_session.process_distant_events(0, 0).get("error", "")) == "DISTANT_SIMULATION_REQUIRES_FIXED_STEP", "World-session event dispatch cannot bypass the coordinator fixed-step boundary")
	_check(str(prior_world_session.reconcile_distant_region("p3.zombie_ecology", "region_catchup_fixture", 0, 1).get("error", "")) == "DISTANT_SIMULATION_REQUIRES_FIXED_STEP", "World-session region reconciliation cannot bypass the coordinator fixed-step boundary")
	_check(str(prior_world_session.process_distant_events_default(0).get("error", "")) == "DISTANT_SIMULATION_REQUIRES_FIXED_STEP", "Default world-session event dispatch also requires a fixed step")
	_check(str(prior_world_session.reconcile_distant_region_default("p3.zombie_ecology", "region_catchup_fixture", 0).get("error", "")) == "DISTANT_SIMULATION_REQUIRES_FIXED_STEP", "Default world-session catch-up also requires a fixed step")
	var prior_clock_snapshot: Dictionary = simulation_clock.snapshot()
	var prior_world_runtime_ready: bool = world_session_coordinator.is_world_runtime_ready()
	_check(world_session_coordinator.set_world_runtime_ready(true), "Fixed-step fixture opens the world-runtime readiness gate")
	var fixed_step_clock_state: Dictionary = prior_clock_snapshot.duplicate(true)
	fixed_step_clock_state["simulation_step_remainder_usec"] = 0
	fixed_step_clock_state["simulation_enabled"] = true
	var fixed_step_results: Array[Dictionary] = []
	var fixed_step_probe: Callable = func(_step_usec: int) -> void:
		fixed_step_results.append(world_session_coordinator.process_distant_world_events(simulation_clock.simulation_time_usec, 0))
		fixed_step_results.append(prior_world_session.process_distant_events(simulation_clock.simulation_time_usec, 0))
		fixed_step_results.append(prior_world_session.reconcile_distant_region("p3.zombie_ecology", "region_catchup_fixture", 0, 1))
		fixed_step_results.append(prior_world_session.process_distant_events_default(simulation_clock.simulation_time_usec))
		fixed_step_results.append(prior_world_session.reconcile_distant_region_default("p3.zombie_ecology", "region_catchup_fixture", 0))
		fixed_step_results.append(world_session_coordinator.reconcile_distant_world_region("p3.zombie_ecology", "region_catchup_fixture", 5000000, 2))
		fixed_step_results.append(world_session_coordinator.reconcile_distant_world_region("p3.zombie_ecology", "region_catchup_fixture", 5000000, 5))
		fixed_step_results.append(world_session_coordinator.reconcile_distant_world_region("p3.zombie_ecology", "region_catchup_fixture", 5000000, 0))
	_check(simulation_clock.restore_snapshot(fixed_step_clock_state), "Fixed-step fixture prepares a valid isolated SimulationClock state")
	simulation_clock.step_advanced.connect(fixed_step_probe)
	simulation_clock._process(1.0 / 12.0)
	simulation_clock.step_advanced.disconnect(fixed_step_probe)
	_check(simulation_clock.restore_snapshot(prior_clock_snapshot), "Fixed-step fixture restores the exact prior SimulationClock state")
	_check(world_session_coordinator.set_world_runtime_ready(prior_world_runtime_ready), "Fixed-step fixture restores the prior world-runtime readiness gate")
	_check(fixed_step_results.size() == 8 and fixed_step_results[0].get("ok", false), "Distant event dispatch succeeds inside an authoritative fixed-step callback")
	_check(fixed_step_results[1].get("ok", false) and fixed_step_results[2].get("ok", false) and fixed_step_results[3].get("ok", false) and fixed_step_results[4].get("ok", false), "All direct and default world-session entrypoints succeed only inside a fixed-step callback")
	var catch_up_first: Dictionary = fixed_step_results[5]
	_check(catch_up_first.get("ok", false) and catch_up_first.get("deferred", false) and int(catch_up_first.get("next_time_usec", -1)) == 2000000, "P2-E catch-up commits bounded progress and preserves deferred simulation time")
	var catch_up_second: Dictionary = fixed_step_results[6]
	_check(catch_up_second.get("ok", false) and not catch_up_second.get("deferred", true) and int(catch_up_second.get("next_time_usec", -1)) == 5000000, "P2-E repeated bounded catch-up reaches the requested authoritative timestamp")
	if catch_up_second.has("aggregate"):
		_check(int(catch_up_second["aggregate"]["payload"]["ticks"]) == 5, "P2-E catch-up commits domain-owned aggregate state exactly once")
	else:
		_check(false, "P2-E catch-up returns the committed aggregate")
	_check(not fixed_step_results[7].get("ok", true), "P2-E rejects zero catch-up budget inside a fixed-step callback")
	_check(world_session_coordinator.begin_snapshot(), "Coordinator opens a quiescent boundary for P2 world capture")
	_check(str(world_session_coordinator.process_distant_world_events(0, 1).get("error", "")) == "DISTANT_SIMULATION_REQUIRES_ACTIVE_WORLD", "Snapshot quiescence freezes distant event dispatch")
	var captured_world: Dictionary = world_session_coordinator.capture_world_persistence_snapshot()
	_check(captured_world.get("ok", false) and str(captured_world.get("snapshot", "")) == prior_world_session.snapshot(), "Coordinator captures the registered world session only while quiesced")
	world_session_coordinator.end_snapshot()
	_check(str(world_session_coordinator.process_distant_world_events(0, 0).get("error", "")) == "DISTANT_SIMULATION_REQUIRES_FIXED_STEP", "Closing the snapshot barrier does not permit distant event dispatch outside a fixed step")
	var prior_clock_enabled: bool = simulation_clock.simulation_enabled
	var world_restore_generation: int = world_session_coordinator.begin_restore()
	_check(world_restore_generation > 0, "Coordinator opens a generation for world restore")
	world_session_coordinator.advance_restore(world_restore_generation, world_session_coordinator.Lifecycle.NORMALIZING)
	world_session_coordinator.advance_restore(world_restore_generation, world_session_coordinator.Lifecycle.VALIDATING)
	world_session_coordinator.advance_restore(world_restore_generation, world_session_coordinator.Lifecycle.PREPARING)
	var world_restore_plan: Dictionary = world_session_coordinator.prepare_world_persistence_restore(str(captured_world["snapshot"]))
	_check(world_restore_plan.get("ok", false) and world_session_coordinator.get_active_world_session() == prior_world_session, "World restore preparation leaves the active session untouched")
	_check(not world_session_coordinator.prepare_world_persistence_restore("").get("ok", true), "P1-only legacy restore cannot silently erase an active P2 world")
	var world_checkpoint: Dictionary = world_session_coordinator.capture_world_persistence_checkpoint()
	world_session_coordinator.advance_restore(world_restore_generation, world_session_coordinator.Lifecycle.COMMITTING)
	_check(world_session_coordinator.commit_world_persistence_restore(world_restore_plan), "Prepared P2 world session commits only inside COMMITTING")
	_check(world_session_coordinator.get_active_world_session() != prior_world_session, "Committed world snapshot publishes an isolated restored session")
	_check(world_session_coordinator.restore_world_persistence_checkpoint(world_checkpoint), "Coordinator can restore the retained prior world-session reference")
	_check(world_session_coordinator.complete_rollback(world_restore_generation, true, prior_clock_enabled), "World-session rollback completes the coordinator transaction")
	_check(world_session_coordinator.get_active_world_session() == prior_world_session, "Successful rollback reinstates the exact prior P2 world session")
	_check(world_session_coordinator.is_world_runtime_ready() == prior_world_runtime_ready, "Successful rollback restores the prior P2 runtime-readiness gate")
	_check(world_session_coordinator.clear_active_world_session(), "Coordinator can detach the test world session after rollback")
	var clock_time_before_runtime_gate: int = simulation_clock.simulation_time_usec
	_check(world_session_coordinator.set_world_runtime_ready(false), "Coordinator can close the runtime-readiness gate")
	simulation_clock._process(1.0)
	_check(simulation_clock.simulation_time_usec == clock_time_before_runtime_gate, "Authoritative clock does not advance while P2 runtime is unready")
	_check(world_session_coordinator.set_world_runtime_ready(true), "Coordinator can reopen the runtime-readiness gate")
	var tampered_snapshot: String = world_snapshot.replace('"snapshot_revision":%d' % store.snapshot_revision, '"snapshot_revision":%d' % (store.snapshot_revision + 1))
	_check(not P2WorldPersistence.restore_snapshot(tampered_snapshot).get("ok", true), "World snapshot integrity rejects payload tampering")

	var entity_record := {"world_id": "fixture-world", "entity_id": "persistent_zombie", "entity_type_id": "zombie", "entity_schema_version": 1, "state_revision": 0, "position": [-0.1, 0.0, 0.0]}
	_check(store.register_entity(entity_record, 10.0, 10.0).get("ok", false), "World-level persistent entity registers with derived spatial index")
	_check(store.move_entity("persistent_zombie", 0, [10.1, 0.0, 0.0], 10.0, 10.0).get("state_revision", -1) == 1, "Cross-chunk entity move commits a single canonical revision")
	var entity_snapshot: String = store.snapshot()
	var entity_restore_result: Dictionary = P2WorldPersistence.restore_snapshot(entity_snapshot, "fixture-world", str(macro["canonical_model_hash"]))
	var entity_restored: P2WorldPersistence = entity_restore_result["store"]
	_check(entity_restored.entity_spatial_index.is_empty(), "Derived spatial index is not persisted as canonical state")
	var rebuilt_index: Dictionary = entity_restored.rebuild_entity_index(10.0, 10.0)
	_check(rebuilt_index.has("10,0") or rebuilt_index.has("1,0"), "Spatial index rebuilds from canonical entity registry after restore")

	var entity_position_before_payload: Array = store.entity_registry["persistent_zombie"]["position"].duplicate(true)
	var entity_payload_result: Dictionary = store.update_entity_domain_payload(
		"persistent_zombie", 1,
		{"namespace": "p3.zombie_ecology", "schema_version": 1, "data": {"health": 75}},
		10.0, 10.0
	)
	_check(entity_payload_result.get("ok", false) and int(entity_payload_result.get("state_revision", -1)) == 2, "P2 entity payload update advances the canonical entity revision once")
	_check(store.entity_registry["persistent_zombie"]["position"] == entity_position_before_payload, "Entity payload update preserves canonical position")
	_check(str(store.entity_registry["persistent_zombie"]["entity_type_id"]) == "zombie", "Entity payload update preserves canonical entity type")
	var entity_payload_revision_before_stale: int = store.snapshot_revision
	_check(not store.update_entity_domain_payload(
		"persistent_zombie", 1,
		{"namespace": "p3.zombie_ecology", "schema_version": 1, "data": {"health": 10}},
		10.0, 10.0
	).get("ok", true), "Stale entity payload update fails closed")
	_check(store.snapshot_revision == entity_payload_revision_before_stale, "Rejected entity payload update leaves world revision unchanged")

	var optional_create: Dictionary = store.create_optional_record({
		"world_id": "fixture-world",
		"domain_namespace": "p3.zombie_ecology",
		"record_id": "cohort_fixture",
		"record_type_id": "zombie_cohort",
		"schema_version": 1,
		"payload": {"members": ["persistent_zombie"]}
	})
	_check(optional_create.get("ok", false) and int(optional_create.get("record", {}).get("revision", -1)) == 1, "P2 optional record create starts at revision one")
	var optional_update: Dictionary = store.update_optional_record(
		"p3.zombie_ecology", "cohort_fixture", 1, {"members": ["persistent_zombie"], "size": 1}
	)
	_check(optional_update.get("ok", false) and int(optional_update.get("record", {}).get("revision", -1)) == 2, "P2 optional record update uses expected-revision CAS")
	var optional_delete: Dictionary = store.delete_optional_record("p3.zombie_ecology", "cohort_fixture", 2)
	_check(optional_delete.get("ok", false) and bool(optional_delete.get("record", {}).get("is_deleted", false)) and int(optional_delete.get("record", {}).get("revision", -1)) == 3, "P2 optional record delete publishes a versioned tombstone")
	var optional_revision_after_delete: int = store.snapshot_revision
	_check(str(store.delete_optional_record("p3.zombie_ecology", "cohort_fixture", 2).get("error", "")) == "OPTIONAL_RECORD_REVISION_CONFLICT", "Stale optional record delete cannot replay over a tombstone")
	_check(str(store.update_optional_record("p3.zombie_ecology", "cohort_fixture", 3, {"members": []}).get("error", "")) == "OPTIONAL_RECORD_DELETED", "Deleted optional record cannot be updated")
	_check(str(store.create_optional_record({
		"world_id": "fixture-world", "domain_namespace": "p3.zombie_ecology",
		"record_id": "cohort_fixture", "record_type_id": "zombie_cohort",
		"schema_version": 1, "payload": {"members": []}
	}).get("error", "")) == "OPTIONAL_RECORD_ID_RESERVED", "Tombstoned optional record identity cannot be reused")
	_check(store.snapshot_revision == optional_revision_after_delete + 0, "Rejected tombstone operations do not mutate world revision")
	var tombstone_snapshot: String = store.snapshot()
	var tombstone_restore: Dictionary = P2WorldPersistence.restore_snapshot(tombstone_snapshot, "fixture-world", str(macro["canonical_model_hash"]))
	_check(tombstone_restore.get("ok", false), "Versioned optional-record tombstone survives schema-v5 snapshot restore")
	if tombstone_restore.get("ok", false):
		var restored_tombstone: Dictionary = tombstone_restore["store"].get_optional_record("p3.zombie_ecology", "cohort_fixture")
		_check(bool(restored_tombstone.get("is_deleted", false)) and int(restored_tombstone.get("revision", -1)) == 3, "Restored tombstone preserves deletion state and revision")


	var composite_aggregate: Dictionary = P2RegionAggregateStore.seal_aggregate({
		"world_id": "fixture-world",
		"domain_namespace": "p3.zombie_ecology",
		"region_id": "composite_region",
		"aggregate_schema_version": 1,
		"revision": 1,
		"last_simulation_time_usec": 0,
		"payload": {"population": 1}
	})
	var composite_event := {
		"event_id": "event_composite_fixture",
		"event_type_namespace": "p2.world",
		"event_type_id": "world.maintenance",
		"event_schema_version": 1,
		"envelope_schema_version": P2WorldEventQueue.ENVELOPE_SCHEMA_VERSION,
		"producer_id": "p2.transaction_fixture",
		"consumer_id": "p2.world.adapter",
		"created_at_sim_usec": 0,
		"due_at_sim_usec": 200,
		"scope": {"kind": "world", "world_id": "fixture-world"},
		"payload": {"operation": "composite_checkpoint"},
		"status": "scheduled",
		"attempt_count": 0
	}
	var composite_request := {
		"world_id": "fixture-world",
		"transaction_id": "tx_composite_fixture",
		"expected_snapshot_revision": store.snapshot_revision,
		"chunk_width": 10.0,
		"chunk_depth": 10.0,
		"entity_updates": [{
			"entity_id": "persistent_zombie",
			"expected_revision": 2,
			"payload_envelope": {"namespace": "p3.zombie_ecology", "schema_version": 1, "data": {"health": 70}}
		}],
		"optional_record_operations": [{
			"operation": "create",
			"record": {
				"world_id": "fixture-world", "domain_namespace": "p3.zombie_ecology",
				"record_id": "composite_optional_fixture", "record_type_id": "zombie_cohort",
				"schema_version": 1, "payload": {"population": 1}
			}
		}],
		"aggregate_updates": [{"record": composite_aggregate, "expected_revision": 0}],
		"outbox_events": [composite_event],
		"inbox_resolutions": []
	}
	var composite_revision_before: int = store.snapshot_revision
	var composite_result: Dictionary = store.commit_composite_transaction(composite_request)
	_check(composite_result.get("ok", false) and not composite_result.get("replayed", true), "Composite transaction publishes entity, optional record, aggregate and outbox together")
	_check(store.snapshot_revision == composite_revision_before + 1, "Composite transaction advances world snapshot revision exactly once")
	_check(int(store.entity_registry["persistent_zombie"]["state_revision"]) == 3, "Composite entity update advances its revision once")
	_check(int(store.get_optional_record("p3.zombie_ecology", "composite_optional_fixture").get("revision", -1)) == 1, "Composite optional-record create is published")
	_check(int(store.get_region_aggregate("p3.zombie_ecology", "composite_region").get("revision", -1)) == 1, "Composite aggregate update is published")
	_check(str(store.event_queue.events.get("event_composite_fixture", {}).get("status", "")) == "scheduled", "Composite outbox event is published")
	var composite_revision_after: int = store.snapshot_revision
	var composite_replay: Dictionary = store.commit_composite_transaction(composite_request)
	_check(composite_replay.get("ok", false) and composite_replay.get("replayed", false) and composite_replay.get("receipt", {}) == composite_result.get("receipt", {}), "Exact composite transaction replay returns its original deterministic receipt")
	_check(store.snapshot_revision == composite_revision_after, "Exact composite transaction replay does not mutate world revision")
	var conflicting_composite_request: Dictionary = composite_request.duplicate(true)
	conflicting_composite_request["entity_updates"][0]["payload_envelope"]["data"]["health"] = 69
	_check(str(store.commit_composite_transaction(conflicting_composite_request).get("error", "")) == "TRANSACTION_ID_CONTENT_CONFLICT", "Reusing a transaction ID with changed content fails closed")
	_check(store.snapshot_revision == composite_revision_after, "Conflicting transaction replay leaves world revision unchanged")
	var failed_composite_request: Dictionary = {
		"world_id": "fixture-world",
		"transaction_id": "tx_composite_failure_fixture",
		"expected_snapshot_revision": store.snapshot_revision,
		"chunk_width": 10.0,
		"chunk_depth": 10.0,
		"entity_updates": [{
			"entity_id": "persistent_zombie",
			"expected_revision": 3,
			"payload_envelope": {"namespace": "p3.zombie_ecology", "schema_version": 1, "data": {"health": 1}}
		}],
		"optional_record_operations": [{
			"operation": "create",
			"record": {
				"world_id": "fixture-world", "domain_namespace": "p3.zombie_ecology",
				"record_id": "must_not_publish", "record_type_id": "zombie_cohort",
				"schema_version": 1, "payload": {"population": 99}
			}
		}],
		"aggregate_updates": [],
		"outbox_events": [{"event_id": "invalid_composite_event"}],
		"inbox_resolutions": []
	}
	var failed_composite_revision: int = store.snapshot_revision
	_check(not store.commit_composite_transaction(failed_composite_request).get("ok", true), "Invalid outbox participant aborts a staged composite transaction")
	_check(store.snapshot_revision == failed_composite_revision and int(store.entity_registry["persistent_zombie"]["state_revision"]) == 3, "Failed composite transaction leaves entity and world revisions unchanged")
	_check(store.get_optional_record("p3.zombie_ecology", "must_not_publish").is_empty(), "Failed composite transaction does not publish an earlier optional-record candidate")

	var stale_aggregate_candidate: Dictionary = P2RegionAggregateStore.seal_aggregate({
		"world_id": "fixture-world", "domain_namespace": "p3.zombie_ecology",
		"region_id": "composite_region", "aggregate_schema_version": 1,
		"revision": 2, "last_simulation_time_usec": 0, "payload": {"population": 2}
	})
	var failed_aggregate_request: Dictionary = {
		"world_id": "fixture-world", "transaction_id": "tx_aggregate_failure_fixture",
		"expected_snapshot_revision": store.snapshot_revision, "chunk_width": 10.0, "chunk_depth": 10.0,
		"entity_updates": [{"entity_id": "persistent_zombie", "expected_revision": 3, "payload_envelope": {"namespace": "p3.zombie_ecology", "schema_version": 1, "data": {"health": 2}}}],
		"optional_record_operations": [{"operation": "update", "domain_namespace": "p3.zombie_ecology", "record_id": "composite_optional_fixture", "expected_revision": 1, "payload": {"population": 2}}],
		"aggregate_updates": [{"record": stale_aggregate_candidate, "expected_revision": 0}],
		"outbox_events": [], "inbox_resolutions": []
	}
	var failed_aggregate_revision: int = store.snapshot_revision
	_check(not store.commit_composite_transaction(failed_aggregate_request).get("ok", true), "Aggregate revision conflict aborts a staged multi-participant transaction")
	_check(store.snapshot_revision == failed_aggregate_revision and int(store.entity_registry["persistent_zombie"]["state_revision"]) == 3, "Aggregate-stage failure leaves earlier entity candidate unpublished")
	_check(int(store.get_optional_record("p3.zombie_ecology", "composite_optional_fixture").get("revision", -1)) == 1, "Aggregate-stage failure leaves earlier optional-record candidate unpublished")
	_check(store.mark_event_dispatched("event_composite_fixture").get("ok", false), "Composite outbox event can enter dispatched state before inbox resolution")
	var inbox_composite_request := {
		"world_id": "fixture-world",
		"transaction_id": "tx_inbox_composite_fixture",
		"expected_snapshot_revision": store.snapshot_revision,
		"chunk_width": 10.0,
		"chunk_depth": 10.0,
		"entity_updates": [{
			"entity_id": "persistent_zombie",
			"expected_revision": 3,
			"payload_envelope": {"namespace": "p3.zombie_ecology", "schema_version": 1, "data": {"health": 65}}
		}],
		"optional_record_operations": [{"operation": "update", "domain_namespace": "p3.zombie_ecology", "record_id": "composite_optional_fixture", "expected_revision": 1, "payload": {"population": 2}}],
		"aggregate_updates": [],
		"outbox_events": [],
		"inbox_resolutions": [{
			"consumer_id": "p2.world.adapter",
			"event_id": "event_composite_fixture",
			"resolution_id": "resolution_composite_fixture",
			"result_hash": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
		}]
	}

	var failed_inbox_request: Dictionary = {
		"world_id": "fixture-world", "transaction_id": "tx_inbox_failure_fixture",
		"expected_snapshot_revision": store.snapshot_revision, "chunk_width": 10.0, "chunk_depth": 10.0,
		"entity_updates": [{"entity_id": "persistent_zombie", "expected_revision": 3, "payload_envelope": {"namespace": "p3.zombie_ecology", "schema_version": 1, "data": {"health": 3}}}],
		"optional_record_operations": [{"operation": "update", "domain_namespace": "p3.zombie_ecology", "record_id": "composite_optional_fixture", "expected_revision": 1, "payload": {"population": 3}}],
		"aggregate_updates": [], "outbox_events": [],
		"inbox_resolutions": [{"consumer_id": "p2.world.adapter", "event_id": "missing_event", "resolution_id": "missing_resolution", "result_hash": "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"}]
	}
	var failed_inbox_revision: int = store.snapshot_revision
	_check(not store.commit_composite_transaction(failed_inbox_request).get("ok", true), "Inbox receipt validation failure aborts a staged entity and optional-record update")
	_check(store.snapshot_revision == failed_inbox_revision and int(store.entity_registry["persistent_zombie"]["state_revision"]) == 3, "Inbox-stage failure leaves earlier entity candidate unpublished")
	_check(int(store.get_optional_record("p3.zombie_ecology", "composite_optional_fixture").get("revision", -1)) == 1, "Inbox-stage failure leaves earlier optional-record candidate unpublished")

	var inbox_composite_result: Dictionary = store.commit_composite_transaction(inbox_composite_request)
	_check(inbox_composite_result.get("ok", false), "Composite entity mutation and inbox receipt plus event resolution commit together")
	_check(int(store.get_optional_record("p3.zombie_ecology", "composite_optional_fixture").get("revision", -1)) == 2, "Composite optional-record update advances its revision exactly once")
	_check(str(store.event_queue.events["event_composite_fixture"].get("status", "")) == "resolved", "Composite inbox transaction resolves the dispatched event")
	_check(store.event_queue.inbox_receipts.has(P2WorldEventQueue._receipt_key("p2.world.adapter", "event_composite_fixture")), "Composite inbox transaction persists its receipt")
	var composite_round_trip: Dictionary = P2WorldPersistence.restore_snapshot(store.snapshot(), "fixture-world", str(macro["canonical_model_hash"]))
	_check(composite_round_trip.get("ok", false), "Composite transaction state round-trips through the unchanged world snapshot schema")
	if composite_round_trip.get("ok", false):
		var restored_transaction_receipt: Dictionary = composite_round_trip["store"].get_optional_record(P2WorldPersistence.TRANSACTION_RECEIPT_NAMESPACE, "tx_composite_fixture")
		_check(str(restored_transaction_receipt.get("payload", {}).get("request_hash", "")) == str(composite_result.get("receipt", {}).get("request_hash", "")), "Idempotency receipt survives snapshot restore")
		var restored_replay: Dictionary = composite_round_trip["store"].commit_composite_transaction(composite_request)
		_check(restored_replay.get("ok", false) and restored_replay.get("replayed", false), "Restored world preserves transaction idempotency replay behavior")
	_finish()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if checks % 10 == 0:
		print("P2_CHUNK_PROGRESS: checks=%d last=%s" % [checks, label])
	if not condition:
		failures += 1
		push_error("FAIL: " + label)


func _finish() -> void:
	print("P2 chunk GDScript checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures > 0 else 0)
