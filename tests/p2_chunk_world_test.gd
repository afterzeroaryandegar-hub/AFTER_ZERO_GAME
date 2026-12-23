extends SceneTree
## GDScript fixtures for chunk identity, descriptor/delta integrity and entity index transactions.

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check(P2ChunkWorld.chunk_key_for_position(-0.1, 0.0, 10.0, 10.0)["key"] == {"x": -1, "z": 0}, "Negative fractional coordinates use mathematical floor")
	_check(P2ChunkWorld.chunk_key_for_position(-10.0, 10.0, 10.0, 10.0)["key"] == {"x": -1, "z": 1}, "Exact negative boundary maps to negative-side cell")
	_check(not P2ChunkWorld.chunk_key_for_position(0.0, 0.0, 0.0, 10.0).get("ok", true), "Invalid chunk dimensions fail closed")
	_check(P2ChunkWorld.chunk_bounds({"x": -1, "z": 2}, 10.0, 5.0)["bounds"] == [-10.0, 10.0, 0.0, 15.0], "Chunk bounds use the global origin")

	var macro: Dictionary = P2MacroWorld.generate_fixture_world("fixture-world", "00000000000000000000000000000001")
	var key := {"x": 0, "z": 0}
	var descriptor: Dictionary = P2ChunkWorld.generate_chunk_descriptor(macro, key, 4.0, 4.0)
	var descriptor_again: Dictionary = P2ChunkWorld.generate_chunk_descriptor(macro, key, 4.0, 4.0)
	_check(descriptor.get("descriptor_hash", "") == descriptor_again.get("descriptor_hash", ""), "Chunk descriptor is deterministic")
	_check(P2ChunkWorld.validate_chunk_descriptor(descriptor).get("ok", false), "Chunk descriptor validates against its canonical hash")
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
	_check(lifecycle.transition(key, token, "UNLOADED"), "Chunk reaches UNLOADED only after save stage")

	var cancel_token: int = lifecycle.request_load({"x": 1, "z": 0})
	_check(lifecycle.cancel_load({"x": 1, "z": 0}, cancel_token), "Pre-activation load may be cancelled")
	_check(not lifecycle.transition({"x": 1, "z": 0}, cancel_token, "GENERATING_DATA"), "Stale generation token cannot publish after cancellation")

	_finish()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)


func _finish() -> void:
	print("P2 chunk GDScript checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures > 0 else 0)
